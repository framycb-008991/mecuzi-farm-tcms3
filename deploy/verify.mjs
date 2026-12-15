const portal='https://fernandocossa-bot.github.io'
const farm='https://qkcqjaihdrrmrkmgiejy.supabase.co/functions/v1/tcms-farm'
const context='https://yvrrfedbaugqfgrvnmar.supabase.co/functions/v1/tcms3-context'
async function check(name,url,status,options={},validate=()=>true){
 try{
  const r=await fetch(url,{...options,redirect:'manual',signal:AbortSignal.timeout(10000)})
  if(r.status!==status||!await validate(r))throw Error('unexpected response '+r.status)
  console.log('PASS',name)
 }catch(e){console.error('FAIL',name,e.message);process.exitCode=1}
}
await Promise.all([
 check('Portal rejects signed-out calls',context,401,{method:'POST'}),
 check('Gateway configuration',farm,200,{headers:{Origin:portal}},async r=>{
 const x=await r.json()
 return x.module==='TCMS3'&&x.version===1&&x.configured===true&&r.headers.get('access-control-allow-origin')===portal}),
 check('Gateway denies anonymous access',farm,401,{method:'POST',headers:{Origin:portal}}),
 check('Gateway denies foreign origin',farm,403,{headers:{Origin:'https://invalid.example'}}),
 check('Farm site available without a second login','https://mecuzi-digital-farm.hushedwasp32768.chatgpt.site/',200)
])
