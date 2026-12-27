// Solo para ambiente de laboratorio y cuentas ficticias. No almacenar credenciales.
// Entrada estándar: arreglo JSON de exactamente ocho objetos {email,pass}.
// Variables LECTOVIA_PRUEBAS_REF, LECTOVIA_PRUEBAS_URL, LECTOVIA_PRUEBAS_CLAVE.
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const {LECTOVIA_PRUEBAS_REF:ref,LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_CLAVE:clavePublicable}=process.env;
const cfg={url,clavePublicable};
const names=['admin.a','coordinador.a','docente.a','evaluador.a','docente.b','profesional','central','sinperfil'];
if(!/^[a-z0-9]{20}$/.test(ref??'')||url!==`https://${ref}.supabase.co`||!/^sb_publishable_[\w-]+$/.test(clavePublicable??''))throw Error('Destino de laboratorio inválido');
const accounts=JSON.parse(readFileSync(0,'utf8'));
if(!Array.isArray(accounts)||accounts.length!==8||new Set(accounts.map(a=>a.email)).size!==8||!accounts.every(a=>names.includes(a.email.split('@')[0])&&a.email.endsWith('@lectovia.invalid')&&typeof a.pass==='string'&&a.pass.length>=12))throw Error('Se requieren las ocho cuentas ficticias');
import {createHmac} from 'node:crypto';
import {createClient} from '../etapa-s/node_modules/@supabase/supabase-js/dist/index.mjs';
function totp(secret){
 const chars='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';let b=0,v=0,bytes=[];
 for(const c of secret.toUpperCase().replace(/=+$/,'')){const n=chars.indexOf(c);if(n<0)throw Error();v=(v<<5)|n;b+=5;if(b>=8){b-=8;bytes.push((v>>b)&255)}}
 const payload=Buffer.alloc(8);payload.writeBigUInt64BE(BigInt(Math.floor(Date.now()/30000)));
 const k=Buffer.from(bytes),sig=createHmac('sha1',k).update(payload).digest(),o=sig[19]&15;
 k.fill(0);return String((sig.readUInt32BE(o)&0x7fffffff)%1000000).padStart(6,'0');
}
const results=[];
for(const a of accounts.filter(x=>['admin.a','central'].includes(x.email.split('@')[0]))){
 const who=a.email.split('@')[0];let step='inicio',factor,verified=false,clean=false,ok=false,code;
 const s=createClient(cfg.url,cfg.clavePublicable,{auth:{persistSession:false,detectSessionInUrl:false,autoRefreshToken:false},global:{fetch:(input,init)=>fetch(input,{...init,signal:AbortSignal.timeout(12000)})}});
 const check=async(p)=>{const r=await p;if(r.error){code=r.error.code||r.error.status||'error';throw Error('Operación fallida')}return r.data};
 try{
  await check(s.auth.signInWithPassword({email:a.email,password:a.pass}));
  step='AAL1';const pre=await check(s.rpc('lectovia_contextos_v',{}));
  if(who==='admin.a'){assert.equal(pre.instituciones.length,1);assert.equal(pre.instituciones[0].rol,'administrador');assert.equal(pre.instituciones[0].requiere_mfa,true)}
  else {assert.equal(pre.central,null);assert.equal(pre.central_requiere_mfa,true)}
  step='inscripción TOTP';const e=await check(s.auth.mfa.enroll({factorType:'totp',friendlyName:'Lectovia prueba temporal'}));factor=e.id;
  step='verificación TOTP';if(Date.now()%30000>25000)await new Promise(r=>setTimeout(r,6000));
  await check(s.auth.mfa.challengeAndVerify({factorId:factor,code:totp(e.totp.secret)}));verified=true;
  step='AAL2';const assurance=await check(s.auth.mfa.getAuthenticatorAssuranceLevel());assert.equal(assurance.currentLevel,'aal2');
  const post=await check(s.rpc('lectovia_contextos_v',{}));
  if(who==='admin.a'){assert.equal(post.instituciones.length,1);assert.equal(post.instituciones[0].establecimiento_id,pre.instituciones[0].establecimiento_id);assert.equal(post.instituciones[0].rol,'administrador');assert.equal(post.instituciones[0].requiere_mfa,false)}
  else {assert.equal(post.central,'administrador');assert.equal(post.central_requiere_mfa,false)}
  ok=true;
 }catch{console.log(JSON.stringify({cuenta:who,etapa:step,aprobado:false,codigo:code??'assert'}))}
 finally{
   if(factor){try{await check(s.auth.mfa.unenroll({factorId:factor}));clean=true}catch{console.log(JSON.stringify({cuenta:who,limpieza:false,codigo:code??'error'}))}}
   try{await check(s.auth.signOut({scope:'local'}))}catch{ok=false;console.log(JSON.stringify({cuenta:who,cierre:false}))}
 }
 results.push(ok&&clean);console.log(JSON.stringify({cuenta:who,aal2:verified,acceso_verificado:ok,factor_temporal_eliminado:clean}));
}
console.log('MFA remoto: '+results.filter(Boolean).length+'/'+results.length);if(!results.every(Boolean))process.exitCode=1;
