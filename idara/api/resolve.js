// Expand only known Google Maps short codes. Never forward the admin token to Google.
const base='https://ntsofsyskrftlmqruyrh.supabase.co';
const apikey='sb_publishable_NvNUob26LPwTxX6yRzg4wg_DAb4F7t8';
module.exports=async function resolve(req,res){
  res.setHeader('Cache-Control','private, no-store');
  const fail=status=>res.status(status).json({url:null});
  if(req.method!=='GET')return fail(405);
  const authorization=req.headers.authorization;
  if(!/^Bearer [a-zA-Z0-9_.-]+$/.test(authorization||''))return fail(401);
  const raw=req.query.u;
  if(typeof raw!=='string'||raw.length>500)return fail(400);
  const match=raw.match(/^https:\/\/(maps\.app\.goo\.gl|goo\.gl\/maps)\/([a-zA-Z0-9_-]{4,100})\/?(?:[?#].*)?$/);
  if(!match)return fail(400);
  try{
    const auth=async path=>fetch(base+path,{headers:{authorization,apikey},redirect:'error',signal:AbortSignal.timeout(4500)});
    const user=await auth('/auth/v1/user');
    if(!user.ok)return fail(401);
    const {id}=await user.json();
    if(!id)return fail(401);
    const profile=await auth('/rest/v1/profiles?select=is_admin&id=eq.'+encodeURIComponent(id));
    if(!profile.ok||(await profile.json())[0]?.is_admin!==true)return fail(403);
    const r=await fetch('https://'+match[1]+'/'+match[2],{redirect:'manual',signal:AbortSignal.timeout(4500)});
    const url=r.headers.get('location');
    await r.body?.cancel();
    if(!url||!/^https:\/\/(?:(?:www|maps)\.)?google\.com\/maps(?:[/?]|$)/.test(url))return fail(422);
    return res.status(200).json({url});
  }catch{return fail(502)}
};
