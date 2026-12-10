import {spawn} from 'node:child_process';
import {createHash,randomBytes} from 'node:crypto';
import assert from 'node:assert/strict';
import {setTimeout as delay} from 'node:timers/promises';
import {test} from 'node:test';

test('account and staff scopes through the HTTP API', async t => {
  const staff=randomBytes(32).toString('hex');
  const hash=createHash('sha256').update(staff).digest('hex');
  const port=18109;
  const service=spawn(process.execPath,['Server/api.mjs'],{
    env:{...process.env,PORT:String(port), ACCESS_TOKENS_JSON:JSON.stringify({
      [hash]:{id:'test-gym-staff',role:'staff',gyms:['indiranagar']}
    })},
    stdio:'inherit'
  });
  t.after(()=>service.kill());
  async function request(path, body, token) {
    const headers={};
    if(token) headers.Authorization='Bearer '+token;
    if(body!==undefined) headers['Content-Type']='application/json';
    const response=await fetch('http://127.0.0.1:'+port+path,{
      method:body===undefined?'GET':'POST',headers,
      body:body===undefined?undefined:JSON.stringify(body),
      signal:AbortSignal.timeout(2000)
    });
    return {status:response.status,data:await response.json()};
  }
  let ready=false;
  for(let i=0;i<25;i++) {
    try { ready=(await request('/v1/gyms')).status===200; }
    catch {}
    if(ready) break;
    await delay(200);
  }
  assert.ok(ready,'API started and database responded');
  const credentials={email:`test-${randomBytes(8).toString('hex')}@example.test`,
    password:randomBytes(20).toString('hex')};
  const registered=await request('/v1/account/register',credentials);
  assert.equal(registered.status,201);
  const customer=registered.data.token;
  assert.equal((await request('/v1/orders',undefined,customer)).status,200);
  assert.equal((await request('/v1/staff/gyms',undefined,customer)).status,401);
  const gyms=await request('/v1/staff/gyms',undefined,staff);
  assert.equal(gyms.status,200);
  assert.deepEqual(gyms.data.map(g=>g.id),['indiranagar']);
  assert.equal((await request('/v1/staff/fridge',{gym:'koramangala',paused:true,reason:'Test'},staff)).status,403);
  assert.equal((await request('/v1/account/sign-out',{},customer)).status,200);
  assert.equal((await request('/v1/orders',undefined,customer)).status,401);
  assert.equal((await request('/v1/account/sign-in',credentials)).status,200);
});
