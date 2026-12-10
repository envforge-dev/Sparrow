import assert from 'node:assert/strict';
import {test} from 'node:test';
import {findOrCreatePaymentLink,PaymentLinkError} from '../Server/payment-links.mjs';

const order={id:'2fb3dd0a-051e-41cc-86ff-bd89c31de803',total_paise:'24900',
  expires_at:'2026-12-11T10:10:00Z'};
const keys={id:'rzp_test_example',secret:'test-placeholder'};
const link={id:'plink_test123',reference_id:order.id,amount:24900,currency:'INR',
  status:'created',expire_by:Math.floor(Date.parse(order.expires_at)/1000),
  accept_partial:false,short_url:'https://rzp.io/i/example'};
const response=(payload,ok=true)=>({ok,json:async()=>payload});

test('creates a matching test link when the order reference has none',async ()=>{
  const calls=[];
  const result=await findOrCreatePaymentLink(order,keys,async (url,options)=>{
    calls.push([String(url),options]);
    return options.method==='POST'?response(link):response({payment_links:[]});
  });
  assert.deepEqual(result,{id:link.id,url:link.short_url});
  assert.equal(new URL(calls[0][0]).searchParams.get('reference_id'),order.id);
  assert.equal(JSON.parse(calls[1][1].body).amount,24900);
  assert.equal(calls[1][1].redirect,'error');
});

test('reuses a matching link without creating another',async ()=>{
  let calls=0;
  const result=await findOrCreatePaymentLink(order,keys,async()=>{
    calls++;
    return response({payment_links:[link]});
  });
  assert.equal(calls,1);
  assert.equal(result.id,link.id);
});

test('recovers a link after the create response is lost',async ()=>{
  let created=false;
  const result=await findOrCreatePaymentLink(order,keys,async (_url,options)=>{
    if(options.method==='POST') { created=true; throw new Error('connection interrupted'); }
    return response({payment_links:created?[link]:[]});
  });
  assert.equal(result.id,link.id);
});

test('fails closed on a changed amount or untrusted checkout URL',async ()=>{
  for(const change of [{amount:1},{short_url:'https://rzp.io.invalid.example/pay'}]) {
    await assert.rejects(findOrCreatePaymentLink(order,keys,async()=>
      response({payment_links:[{...link,...change}]})),PaymentLinkError);
  }
});
