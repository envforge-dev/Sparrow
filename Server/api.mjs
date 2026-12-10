import http from 'node:http';
import {createHash,createHmac,timingSafeEqual} from 'node:crypto';
import pg from 'pg';

if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const pool = new pg.Pool({connectionString: process.env.DATABASE_URL});
const identities = JSON.parse(process.env.ACCESS_TOKENS_JSON ?? '{}');
const staffPage = await import('node:fs/promises').then(fs =>
  fs.readFile(new URL('staff.html', import.meta.url), 'utf8'));
const digest = value => createHash('sha256').update(value).digest('hex');
const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
const slug = /^[a-z0-9-]{1,64}$/;
const result = async (sql, args = []) => (await pool.query(sql, args)).rows;

function problem(status, message) {
  throw Object.assign(new Error(message), {status});
}
function identity(request, roles) {
  const match = /^Bearer (\S+)$/.exec(request.headers.authorization ?? '');
  const user = match && match[1].length >= 32 && identities[digest(match[1])];
  if (!user?.id || !roles.includes(user.role)) problem(401, 'Sign-in required');
  return user;
}
async function rawBody(request) {
  const chunks = [];
  let size=0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size>65536) problem(413, 'Request too large');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

function json(data) {
  try {
    const parsed = JSON.parse(data);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error();
    return parsed;
  } catch { problem(400, 'Invalid JSON'); }
}
function send(response, code, payload) {
  response.writeHead(code, {'Content-Type':'application/json', 'Cache-Control':'no-store',
    'X-Content-Type-Options':'nosniff'});
  response.end(JSON.stringify(payload));
}

http.createServer(async (request, response) => {
  const {pathname} = new URL(request.url, 'http://localhost');
  try {
    if (request.method==='GET' && pathname==='/staff') {
      response.writeHead(200, {'Content-Type':'text/html; charset=utf-8',
        'Cache-Control':'no-store', 'X-Frame-Options':'DENY'});
      return response.end(staffPage);
    }
    if (request.method==='GET' && pathname==='/v1/gyms') {
      return send(response, 200, await result('SELECT * FROM gyms ORDER BY name'));
    }
    const menu = /^\/v1\/gyms\/([a-z0-9-]+)\/menu$/.exec(pathname);
    if (request.method==='GET' && menu) {
      return send(response, 200, await result(
        `SELECT r.id,r.name,r.collection,r.diet,r.portion_grams,r.price_paise,
          COALESCE(SUM(s.on_hand-s.held+COALESCE(e.quantity,0)),0)::int AS available
          FROM recipes r CROSS JOIN gyms g
          LEFT JOIN stock s ON s.recipe_id=r.id AND s.gym_id=g.id AND NOT g.paused
            AND NOT s.quarantined AND s.use_by > now() + interval '15 minutes'
          LEFT JOIN LATERAL (
            SELECT sum(quantity) AS quantity FROM orders
             WHERE stock_id=s.id AND status='pending' AND expires_at <= now()
          ) e ON true
          WHERE g.id=$1 AND r.approved GROUP BY r.id ORDER BY r.name`, [menu[1]]));
    }
    if (request.method==='GET' && pathname==='/v1/ops/stock') {
      identity(request,['admin','kitchen']);
      return send(response,200,await result(
        `SELECT s.id,g.name AS gym,r.name AS meal,s.lot,s.on_hand,s.held,s.use_by
          FROM stock s JOIN gyms g ON g.id=s.gym_id JOIN recipes r ON r.id=s.recipe_id
          ORDER BY g.name,s.use_by`));
    }
    if (request.method==='POST' && pathname==='/v1/ops/stock') {
      const user=identity(request,['admin','kitchen']);
      const {gym,recipe,lot,useBy,quantity}=json(await rawBody(request));
      if (!slug.test(gym) || !slug.test(recipe) || typeof lot!=='string' ||
          !/^[A-Za-z0-9_-]{1,64}$/.test(lot) || !Number.isInteger(quantity) ||
          quantity<1 || quantity>10000 || !Number.isFinite(Date.parse(useBy))) {
        problem(400,'Invalid stock delivery');
      }
      const [created]=await result(
        `WITH received AS (
          INSERT INTO stock(gym_id,recipe_id,lot,use_by,on_hand)
          SELECT g.id,r.id,$3,$4::timestamptz,$5 FROM gyms g CROSS JOIN recipes r
          WHERE g.id=$1 AND r.id=$2 AND r.approved AND $4::timestamptz>now()
          ON CONFLICT (gym_id,recipe_id,lot) DO NOTHING RETURNING id
        ), audit AS (
          INSERT INTO stock_events(stock_id,actor,action,quantity)
          SELECT id,$6,'receive',$5 FROM received
        )
        SELECT id FROM received`,[gym,recipe,lot,useBy,quantity,user.id]);
      if (!created) problem(409,'Delivery already exists or meal, gym or expiry is invalid');
      return send(response,201,created);
    }
    if (request.method==='GET' && pathname==='/v1/orders') {
      const user=identity(request,['customer']);
      return send(response,200,await result(
        `SELECT id,gym_id,quantity,total_paise::integer,pickup_at,pickup_code,
          CASE WHEN status='pending' AND expires_at <= now() THEN 'expired' ELSE status END AS status
          FROM orders WHERE customer=$1 ORDER BY pickup_at DESC`,[user.id]));
    }
    if (request.method==='POST' && pathname==='/v1/reservations') {
      const user=identity(request,['customer']);
      const {gym,recipe,quantity,pickupAt,key}=json(await rawBody(request));
      if (!slug.test(gym)||!slug.test(recipe)||!uuid.test(key)||!Number.isInteger(quantity)
          || !Number.isFinite(Date.parse(pickupAt))) problem(400,'Invalid reservation');
      const {RAZORPAY_KEY_ID: id,RAZORPAY_KEY_SECRET: secret}=process.env;
      if (!id?.startsWith('rzp_test_') || !secret || !process.env.RAZORPAY_WEBHOOK_SECRET) {
        problem(503,'Sandbox checkout is not configured');
      }
      const db=await pool.connect();
      try {
        const reservation=await db.query('SELECT * FROM reserve_pack($1,$2,$3,$4,$5,$6)',
          [user.id,gym,recipe,quantity,pickupAt,key]);
        const orderID=reservation.rows[0].id;
        await db.query('BEGIN');
        await db.query("SET LOCAL lock_timeout='12s'");
        const {rows:[order]}=await db.query(
          'SELECT *, expires_at > now() AS hold_active FROM orders WHERE id=$1 FOR UPDATE',[orderID]);
        if (!order.hold_active || order.status!=='pending') problem(409,'Checkout is no longer open');
        if (!order.checkout_url) {
          const provider=await fetch('https://api.razorpay.com/v1/payment_links',{
            method:'POST',signal:AbortSignal.timeout(8000),
            headers:{Authorization:'Basic '+Buffer.from(id+':'+secret).toString('base64'),
              'Content-Type':'application/json'},
            body:JSON.stringify({amount:Number(order.total_paise),currency:'INR',
              accept_partial:false, reference_id:order.id,description:'Sparrowspoon gym pickup',
              expire_by:Math.floor(new Date(order.expires_at).getTime()/1000)})});
          if(!provider.ok) problem(502,'Payment service could not create a checkout link');
          const link=await provider.json();
          const url=new URL(link.short_url);
          if(url.protocol!=='https:' || !['rzp.io','razorpay.com'].some(domain =>
            url.hostname===domain || url.hostname.endsWith('.'+domain))) problem(502,'Invalid payment link');
          await db.query('UPDATE orders SET provider_link=$2,checkout_url=$3 WHERE id=$1',
            [order.id,link.id,url.href]);
          order.checkout_url=url.href;
        }
        await db.query('COMMIT');
        return send(response,200,{id:order.id, checkout_url:order.checkout_url});
      } catch(error) {
        await db.query('ROLLBACK');
        throw error;
      } finally { db.release(); }
    }
    if (request.method==='POST' && pathname==='/v1/razorpay/webhook') {
      const secret=process.env.RAZORPAY_WEBHOOK_SECRET;
      if(!secret) problem(503,'Webhook is not configured');
      const raw=await rawBody(request);
      const claimed=request.headers['x-razorpay-signature'];
      const expected=createHmac('sha256',secret).update(raw).digest();
      if(typeof claimed!=='string' || !/^[0-9a-f]{64}$/i.test(claimed) ||
         !timingSafeEqual(expected,Buffer.from(claimed,'hex'))) problem(401,'Invalid signature');
      const event=json(raw);
      if(event.event!=='payment_link.paid') return send(response,200,{status:'ignored'});
      const link=event.payload?.payment_link?.entity;
      const payment=event.payload?.payment?.entity;
      if(!uuid.test(link?.reference_id) || link.status!=='paid' || payment?.status!=='captured' ||
        link.currency!=='INR' || payment.currency!=='INR' || payment.amount!==link.amount ||
        link.amount_paid!==link.amount || !link.id || !payment.id) problem(422,'Invalid payment event');
      const [receipt]=await result('SELECT accept_payment($1,$2,$3,$4) AS status',
        [link.reference_id,link.id,payment.id,payment.amount]);
      return send(response,200,receipt);
    }
    if (request.method==='POST' && pathname==='/v1/staff/redeem') {
      const user=identity(request,['staff']);
      const {gym,code}=json(await rawBody(request));
      if (!user.gyms?.includes(gym)) problem(403,'Gym access denied');
      if (!uuid.test(code)) problem(400,'Invalid pickup code');
      const [order]=await result(
        'SELECT id,status FROM redeem_pack($1,$2,$3)',[code,gym,user.id]);
      return send(response,200,order);
    }
    problem(404,'Page not found');
  } catch(error) {
    const conflict=error.code==='P0001';
    const status=error.status ?? (conflict ? 409 : 500);
    if(status===500) console.error('API error:',error.code ?? 'unknown');
    send(response,status,{error:status===500?'Service temporarily unavailable':error.message});
  }
}).listen(Number(process.env.PORT ?? 8080),process.env.BIND_HOST ?? '127.0.0.1');
