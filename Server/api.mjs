import http from 'node:http';
import {createHash,createHmac,timingSafeEqual,randomBytes,scrypt} from 'node:crypto';
import {promisify} from 'node:util';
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
const derive=promisify(scrypt);

async function identity(request, roles) {
  const match = /^Bearer (\S+)$/.exec(request.headers.authorization ?? '');
  const tokenHash = match && match[1].length >= 32 && match[1].length <= 128 && digest(match[1]);
  const staff = tokenHash && identities[tokenHash];
  if (staff?.id && roles.includes(staff.role)) return staff;
  if (tokenHash && roles.includes('customer')) {
    const [session]=await result(
      'SELECT customer_id::text AS id FROM customer_sessions WHERE token_hash=$1 AND expires_at>now()',
      [tokenHash]);
    if(session) return {...session,role:'customer',tokenHash};
  }
  problem(401, 'Sign-in required');
}

async function authLimit(value, max) {
  const [row]=await result(
    `INSERT INTO auth_rate(key,bucket,attempts) VALUES($1,date_bin('15 minutes',now(),'2000-01-01'::timestamptz),1)
       ON CONFLICT(key,bucket) DO UPDATE SET attempts=auth_rate.attempts+1 RETURNING attempts`,[digest(value)]);
  if(row.attempts>max) problem(429,'Too many attempts. Try again later.');
}

async function customerSession(id) {
  const token=randomBytes(32).toString('hex');
  await result(`INSERT INTO customer_sessions(token_hash,customer_id,expires_at)
    VALUES($1,$2,now()+interval '7 days')`,[digest(token),id]);
  return {token};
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
    if (request.method==='POST' && ['/v1/account/register','/v1/account/sign-in'].includes(pathname)) {
      const payload=json(await rawBody(request));
      const email=typeof payload.email==='string'?payload.email.trim().toLowerCase():'';
      const password=payload.password;
      if(email.length>254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
         typeof password!=='string' || password.length<12 || Buffer.byteLength(password)>256) {
        problem(400,'Enter an email and a password of at least 12 characters');
      }
      await authLimit('ip:'+request.socket.remoteAddress,150);
      await authLimit('email:'+email,8);
      if(pathname==='/v1/account/register') {
        const salt=randomBytes(16).toString('hex');
        const hash=(await derive(password,salt,64)).toString('hex');
        const [account]=await result(
          'INSERT INTO customers(email,password_hash) VALUES($1,$2) ON CONFLICT(email) DO NOTHING RETURNING id',
          [email,salt+':'+hash]);
        if(!account) problem(409,'Account could not be created. Try signing in.');
        return send(response,201,await customerSession(account.id));
      }
      const [account]=await result('SELECT id,password_hash FROM customers WHERE email=$1',[email]);
      const [salt,stored]=account?.password_hash.split(':')??['0'.repeat(32),'0'.repeat(128)];
      const candidate=await derive(password,salt,64);
      if(!timingSafeEqual(candidate,Buffer.from(stored,'hex')) || !account) problem(401,'Invalid email or password');
      return send(response,200,await customerSession(account.id));
    }
    if(request.method==='POST' && pathname==='/v1/account/sign-out') {
      const match=/^Bearer ([a-f0-9]{64})$/.exec(request.headers.authorization??'');
      if(match) await result('DELETE FROM customer_sessions WHERE token_hash=$1',[digest(match[1])]);
      return send(response,200,{status:'signed_out'});
    }
    if (request.method==='GET' && pathname==='/v1/gyms') {
      return send(response, 200, await result('SELECT * FROM gyms ORDER BY name'));
    }
    const slots=/^\/v1\/gyms\/([a-z0-9-]{1,64})\/pickup-slots$/.exec(pathname);
    if(request.method==='GET' && slots) {
      return send(response,200,await result('SELECT * FROM gym_pickup_slots($1)',[slots[1]]));
    }
    const schedule=/^\/v1\/ops\/gyms\/([a-z0-9-]{1,64})\/pickup-hours$/.exec(pathname);
    if(schedule && request.method==='GET') {
      await identity(request,['admin','kitchen']);
      return send(response,200,await result(
        'SELECT weekday,open_minute,close_minute FROM gym_pickup_hours WHERE gym_id=$1 ORDER BY weekday',[schedule[1]]));
    }
    if(schedule && request.method==='POST') {
      await identity(request,['admin']);
      const {weekday,openMinute,closeMinute}=json(await rawBody(request));
      if(!Number.isInteger(weekday) || (openMinute!==null && !Number.isInteger(openMinute)) ||
         (closeMinute!==null && !Number.isInteger(closeMinute))) problem(400,'Invalid weekly pickup hours');
      await result('SELECT set_pickup_hours($1,$2,$3,$4)',[schedule[1],weekday,openMinute,closeMinute]);
      return send(response,200,{status:'saved'});
    }
    const menu = /^\/v1\/gyms\/([a-z0-9-]+)\/menu$/.exec(pathname);
    if (request.method==='GET' && menu) {
      return send(response, 200, await result(
        `SELECT r.id,r.name,r.collection,r.diet,r.portion_grams,r.price_paise,r.ingredients,r.allergens,r.storage_instructions,r.nutrition,
          COALESCE(SUM(s.on_hand-s.held+COALESCE(e.quantity,0)),0)::int AS available
          FROM recipes r CROSS JOIN gyms g
          LEFT JOIN stock s ON s.recipe_id=r.id AND s.gym_id=g.id AND NOT g.paused
            AND NOT s.quarantined AND s.use_by > now() + interval '15 minutes'
          LEFT JOIN LATERAL (
            SELECT sum(a.quantity) AS quantity FROM order_allocations a JOIN orders o ON o.id=a.order_id
             WHERE a.stock_id=s.id AND o.status='pending' AND o.expires_at <= now()
          ) e ON true
          WHERE g.id=$1 AND r.approved GROUP BY r.id ORDER BY r.name`, [menu[1]]));
    }
    if(request.method==='GET' && pathname==='/v1/ops/recipes') {
      await identity(request,['admin','kitchen']);
      return send(response,200,await result(
        'SELECT * FROM recipes ORDER BY name,version DESC'));
    }
    if(request.method==='POST' && pathname==='/v1/ops/recipes') {
      await identity(request,['admin','kitchen']);
      const draft=json(await rawBody(request));
      const textFields=['name','collection','diet','ingredients','allergens','storageInstructions','nutritionSource'];
      const nutrients=['calories','protein','carbs','total_sugar','added_sugar','fat','fibre','sodium'];
      if(typeof draft.family!=='string' || draft.family.length>48 || !slug.test(draft.family) ||
        textFields.some(field=>typeof draft[field]!=='string' || draft[field].length>3000) ||
        !draft.name.trim() || !draft.collection.trim() || !['Veg','Non-Veg','Egg'].includes(draft.diet) ||
        !Number.isInteger(draft.portionGrams) || draft.portionGrams<1 || draft.portionGrams>20000 ||
        !Number.isInteger(draft.pricePaise) || draft.pricePaise<1 || draft.pricePaise>1000000 ||
        !draft.nutrition || typeof draft.nutrition!=='object' || Array.isArray(draft.nutrition) ||
        Object.entries(draft.nutrition).some(([field,value])=>!nutrients.includes(field) ||
          typeof value!=='number' || !Number.isFinite(value) || value<0 || value>100000)) {
        problem(400,'Check recipe name, portion, price and nutrition values');
      }
      const db=await pool.connect();
      try {
        await db.query('BEGIN');
        await db.query("SELECT pg_advisory_xact_lock(hashtextextended('recipes:' || $1::text,0))",[draft.family]);
        const {rows:[row]}=await db.query(
          'SELECT COALESCE(max(version),0)+1 AS version FROM recipes WHERE family_id=$1',[draft.family]);
        const id=draft.family+'-v'+row.version;
        const {rows:[recipe]}=await db.query(
          `INSERT INTO recipes(id,family_id,version,name,collection,diet,portion_grams,price_paise,
             ingredients,allergens,storage_instructions,nutrition_source,nutrition,pilot)
           VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) RETURNING *`,
          [id,draft.family,row.version,draft.name.trim(),draft.collection.trim(),draft.diet,
           draft.portionGrams,draft.pricePaise,draft.ingredients,draft.allergens,draft.storageInstructions,
           draft.nutritionSource,JSON.stringify(draft.nutrition),draft.pilot===true]);
        await db.query('COMMIT');
        return send(response,201,recipe);
      } catch(error) {
        await db.query('ROLLBACK');
        throw error;
      } finally {db.release();}
    }
    const approve=/^\/v1\/ops\/recipes\/([a-z0-9-]{1,64})\/approve$/.exec(pathname);
    if(request.method==='POST' && approve) {
      const user=await identity(request,['admin']);
      const [recipe]=await result('SELECT * FROM approve_recipe($1,$2)',[approve[1],user.id]);
      return send(response,200,recipe);
    }
    if (request.method==='GET' && pathname==='/v1/ops/stock') {
      await identity(request,['admin','kitchen']);
      return send(response,200,await result(
        `SELECT s.id,g.name AS gym,r.name AS meal,s.lot,s.on_hand,s.held,s.use_by,s.quarantined
          FROM stock s JOIN gyms g ON g.id=s.gym_id JOIN recipes r ON r.id=s.recipe_id
          ORDER BY g.name,s.use_by`));
    }
    if (request.method==='POST' && pathname==='/v1/ops/stock') {
      const user=await identity(request,['admin','kitchen']);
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
    const controls=/^\/v1\/ops\/stock\/([1-9][0-9]{0,17})\/(recall|waste|affected-orders)$/.exec(pathname);
    if(controls) {
      const [,stockID,action]=controls;
      if(request.method==='GET' && action==='affected-orders') {
        await identity(request,['admin','kitchen']);
        return send(response,200,await result(
          'SELECT o.id,o.status,a.quantity,o.pickup_at FROM order_allocations a JOIN orders o ON o.id=a.order_id WHERE a.stock_id=$1 ORDER BY o.pickup_at DESC',[stockID]));
      }
      if(request.method==='POST' && ['recall','waste'].includes(action)) {
        const user=await identity(request,['admin','kitchen']);
        const payload=json(await rawBody(request));
        if(typeof payload.reason!=='string' || !payload.reason.trim() || payload.reason.length>200 ||
          (action==='waste' && (!Number.isInteger(payload.quantity) || payload.quantity<1 || payload.quantity>10000))) {
          problem(400,'Enter a reason and valid quantity');
        }
        const [batch]=await result('SELECT id,on_hand,held,quarantined FROM control_stock($1,$2,$3,$4,$5)',
          [stockID,user.id,action,action==='recall'?0:payload.quantity,payload.reason]);
        return send(response,200,batch);
      }
    }
    if (request.method==='GET' && pathname==='/v1/orders') {
      const user=await identity(request,['customer']);
      return send(response,200,await result(
        `SELECT o.id,o.gym_id,o.quantity,o.total_paise::integer,o.pickup_at,o.pickup_code,o.refund_status,
          CASE WHEN o.status='pending' AND o.expires_at>now() THEN o.checkout_url END AS checkout_url,
          CASE WHEN o.status='pending' AND o.expires_at <= now() THEN 'expired' ELSE o.status END AS status,
          COALESCE((SELECT jsonb_agg(jsonb_build_object('id',a.stock_id::text,'name',r.name,
              'quantity',a.quantity,'unit_price_paise',a.unit_price_paise) ORDER BY a.stock_id)
            FROM order_allocations a JOIN stock s ON s.id=a.stock_id JOIN recipes r ON r.id=s.recipe_id
            WHERE a.order_id=o.id),'[]'::jsonb) AS lines
          FROM orders o WHERE o.customer=$1 ORDER BY o.pickup_at DESC`,[user.id]));
    }
    if (request.method==='POST' && pathname==='/v1/reservations') {
      const user=await identity(request,['customer']);
      const {gym,recipe,quantity,pickupAt,key,items}=json(await rawBody(request));
      const basket=items===undefined && typeof recipe==='string' ? {[recipe]:quantity} : items;
      if (typeof gym!=='string' || !slug.test(gym) || typeof key!=='string' || !uuid.test(key) ||
          typeof pickupAt!=='string' || !Number.isFinite(Date.parse(pickupAt)) ||
          !basket || typeof basket!=='object' || Array.isArray(basket)) problem(400,'Invalid reservation');
      const lines=Object.entries(basket);
      if(!lines.length || lines.length>20 || lines.some(([id,count])=>!slug.test(id) ||
         !Number.isInteger(count) || count<1 || count>20) ||
         lines.reduce((sum,[,count])=>sum+count,0)>20) problem(400,'Select between 1 and 20 packs');
      const {RAZORPAY_KEY_ID: id,RAZORPAY_KEY_SECRET: secret}=process.env;
      if (!id?.startsWith('rzp_test_') || !secret || !process.env.RAZORPAY_WEBHOOK_SECRET) {
        problem(503,'Sandbox checkout is not configured');
      }
      const db=await pool.connect();
      try {
        const reservation=await db.query('SELECT * FROM reserve_scheduled_cart($1,$2,$3,$4,$5)',
          [user.id,gym,JSON.stringify(basket),pickupAt,key]);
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
    if (request.method==='GET' && pathname==='/v1/staff/gyms') {
      const user=await identity(request,['staff']);
      return send(response,200,await result(
        'SELECT id,name,paused FROM gyms WHERE id=ANY($1::text[]) ORDER BY name',[user.gyms ?? []]));
    }
    if (request.method==='POST' && ['/v1/staff/walk-in','/v1/staff/fridge'].includes(pathname)) {
      const user=await identity(request,['staff']);
      const payload=json(await rawBody(request));
      if (typeof payload.gym!=='string' || !user.gyms?.includes(payload.gym)) problem(403,'Gym access denied');
      if (pathname==='/v1/staff/fridge') {
        const reason=typeof payload.reason==='string'?payload.reason.trim():'';
        if (typeof payload.paused!=='boolean' || !reason || reason.length>200) problem(400,'Enter a pause or resume reason');
        const [gym]=await result('SELECT id,name,paused FROM set_gym_pause($1,$2,$3,$4)',
          [payload.gym,user.id,payload.paused,reason]);
        return send(response,200,gym);
      }
      const receipt=typeof payload.receipt==='string'?payload.receipt.trim():'';
      if (typeof payload.recipe!=='string' || !slug.test(payload.recipe) ||
          typeof payload.key!=='string' || !uuid.test(payload.key) || !Number.isInteger(payload.quantity) ||
          payload.quantity<1 || payload.quantity>20 || !receipt || receipt.length>100) problem(400,'Invalid walk-in sale');
      try {
        const [sale]=await result('SELECT id,quantity,total_paise FROM record_walk_in($1,$2,$3,$4,$5,$6)',
          [payload.gym,payload.recipe,user.id,payload.quantity,receipt,payload.key]);
        return send(response,201,sale);
      } catch(error) {
        if (error.code==='23505') problem(409,'Receipt is already recorded at this gym');
        throw error;
      }
    }
    if (request.method==='POST' && pathname==='/v1/staff/redeem') {
      const user=await identity(request,['staff']);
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
