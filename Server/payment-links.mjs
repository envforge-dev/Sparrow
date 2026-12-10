const paymentLinks = 'https://api.razorpay.com/v1/payment_links';

export class PaymentLinkError extends Error {
  constructor(message = 'Payment service could not create a checkout link') {
    super(message);
    this.status = 502;
  }
}

function checkoutLink(link, order) {
  const expiry = Math.floor(new Date(order.expires_at).getTime()/1000);
  if (!link || !/^plink_[A-Za-z0-9]+$/.test(link.id ?? '') ||
      link.reference_id !== order.id || link.amount !== Number(order.total_paise) ||
      link.currency !== 'INR' || link.status !== 'created' ||
      link.expire_by !== expiry || link.accept_partial !== false) {
    throw new PaymentLinkError('Payment service returned a mismatched checkout link');
  }
  let url;
  try { url = new URL(link.short_url); }
  catch { throw new PaymentLinkError('Payment service returned an invalid checkout URL'); }
  if (url.protocol !== 'https:' || url.username || url.password || url.port ||
      !['rzp.io','razorpay.com'].some(domain =>
        url.hostname===domain || url.hostname.endsWith('.'+domain))) {
    throw new PaymentLinkError('Payment service returned an invalid checkout URL');
  }
  return {id:link.id,url:url.href};
}

export async function findOrCreatePaymentLink(order, credentials, fetcher = fetch) {
  const headers = {
    Authorization:'Basic '+Buffer.from(credentials.id+':'+credentials.secret).toString('base64'),
    'Content-Type':'application/json'
  };
  const request = (url, options = {}) => fetcher(url,{
    ...options,headers,signal:AbortSignal.timeout(3500),redirect:'error'
  });
  const byReference = new URL(paymentLinks+'/');
  byReference.searchParams.set('reference_id',order.id);

  async function lookup() {
    const response=await request(byReference);
    if(!response.ok) throw new PaymentLinkError();
    const data=await response.json();
    if(!Array.isArray(data.payment_links)) throw new PaymentLinkError();
    const matches=data.payment_links.filter(link=>link.reference_id===order.id);
    if(matches.length>1) throw new PaymentLinkError('Payment reference requires staff review');
    return matches[0] ? checkoutLink(matches[0],order) : null;
  }

  try {
    const existing=await lookup();
    if(existing) return existing;
    try {
      const response=await request(paymentLinks,{
        method:'POST',
        body:JSON.stringify({
          amount:Number(order.total_paise),currency:'INR',accept_partial:false,
          reference_id:order.id,description:'Sparrowspoon gym pickup',
          expire_by:Math.floor(new Date(order.expires_at).getTime()/1000)
        })
      });
      if(response.ok) return checkoutLink(await response.json(),order);
    } catch(error) {
      if(error instanceof PaymentLinkError) throw error;
      // The provider may have created the link before its response was lost.
    }
    const recovered=await lookup();
    if(recovered) return recovered;
    throw new PaymentLinkError();
  } catch(error) {
    if(error instanceof PaymentLinkError) throw error;
    throw new PaymentLinkError();
  }
}
