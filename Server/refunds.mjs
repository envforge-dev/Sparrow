import pg from 'pg';

const {DATABASE_URL,RAZORPAY_KEY_ID:key,RAZORPAY_KEY_SECRET:secret}=process.env;
if(!DATABASE_URL || !key?.startsWith('rzp_test_') || !secret) {
  throw new Error('Refund worker requires a PostgreSQL URL and Razorpay test credentials');
}
const pool=new pg.Pool({connectionString:DATABASE_URL,max:2});
const authorization='Basic '+Buffer.from(key+':'+secret).toString('base64');

async function queueRecalledOrder(db) {
  const {rows:[order]}=await db.query(
    `SELECT o.id,o.stock_id,o.quantity FROM orders o JOIN stock s ON s.id=o.stock_id
       WHERE o.status='paid' AND s.quarantined ORDER BY o.id LIMIT 1 FOR UPDATE OF o SKIP LOCKED`);
  if(!order) return false;
  await db.query('UPDATE stock SET held=held-$2 WHERE id=$1',[order.stock_id,order.quantity]);
  await db.query("UPDATE orders SET status='refund_required', pickup_code=NULL WHERE id=$1",[order.id]);
  await db.query(`INSERT INTO stock_events(stock_id,actor,action,quantity,reason)
    VALUES($1,'refund-worker','release_after_recall',$2,'Batch recalled before pickup')`,
    [order.stock_id,order.quantity]);
  return true;
}

async function claim() {
  const db=await pool.connect();
  try {
    await db.query('BEGIN');
    await queueRecalledOrder(db);
    const {rows:[order]}=await db.query(
      `WITH next AS (
         SELECT id FROM orders WHERE status='refund_required' AND provider_payment IS NOT NULL
         AND refund_status IS DISTINCT FROM 'processed' AND refund_status IS DISTINCT FROM 'failed'
         AND refund_next_at<=now() ORDER BY refund_next_at,id LIMIT 1 FOR UPDATE SKIP LOCKED
       )
       UPDATE orders o SET refund_attempts=refund_attempts+1,
         refund_next_at=now()+interval '2 minutes'
       FROM next WHERE o.id=next.id
       RETURNING o.id,o.total_paise,o.provider_payment,o.refund_id,o.refund_attempts`);
    await db.query('COMMIT');
    return order;
  } catch(error) {
    await db.query('ROLLBACK');
    throw error;
  } finally { db.release(); }
}

async function reconcile(order) {
  const payment=encodeURIComponent(order.provider_payment);
  const refund=order.refund_id && encodeURIComponent(order.refund_id);
  const path=refund?'/refunds/'+refund:'/payments/'+payment+'/refund';
  const response=await fetch('https://api.razorpay.com/v1'+path,{
    method:refund?'GET':'POST',
    headers:{Authorization:authorization,'Content-Type':'application/json',
      'X-Refund-Idempotency':order.id},
    body:refund?undefined:JSON.stringify({amount:Number(order.total_paise),speed:'normal'}),
    signal:AbortSignal.timeout(10000)
  });
  if(!response.ok) throw new Error('Razorpay refund HTTP '+response.status);
  const state=await response.json();
  if(!state.id || state.payment_id!==order.provider_payment || (state.currency && state.currency!=='INR') ||
    state.amount!==Number(order.total_paise) || !['pending','processed','failed'].includes(state.status)) {
    throw new Error('Invalid refund response');
  }
  await pool.query(`UPDATE orders SET refund_id=$2,refund_status=$3,
      refund_next_at=now()+interval '5 minutes' WHERE id=$1`,[order.id,state.id,state.status]);
}

try {
  for(let count=0;count<30;count++) {
    const order=await claim();
    if(!order) break;
    try { await reconcile(order); }
    catch(error) {
      console.error('Refund attempt failed:',error.message);
      const next=order.refund_attempts>=8 && !order.refund_id?'failed':null;
      await pool.query(`UPDATE orders SET refund_status=COALESCE($2,refund_status),
        refund_next_at=now()+interval '10 minutes' WHERE id=$1`,[order.id,next]);
      process.exitCode=1;
    }
  }
} finally { await pool.end(); }
