// Laboratorio lectovia-pruebas, autenticación ordinaria. Ninguna credencial se guarda ni se imprime.
// Entrada estándar privada: JSON de dos cuentas ficticias [{email,pass}, {email,pass}].
// Config: LECTOVIA_PRUEBAS_URL=https://yurntnvnlibykkqkzyfy.supabase.co; LECTOVIA_PRUEBAS_CLAVE=sb_publishable_...
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {muestraWavP} from '../audio-cliente-p.mjs';
const url=process.env.LECTOVIA_PRUEBAS_URL, key=process.env.LECTOVIA_PRUEBAS_CLAVE;
if(url!=='https://yurntnvnlibykkqkzyfy.supabase.co'||!/^sb_publishable_[\w-]+$/.test(key??''))throw Error('Solo laboratorio y clave publicable.');
const accounts=JSON.parse(readFileSync(0,'utf8'));
if(!Array.isArray(accounts)||accounts.length!==2||!['docente.a@lectovia.invalid','docente.b@lectovia.invalid'].every(email=>accounts.some(a=>a?.email===email&&typeof a.pass==='string'&&a.pass.length>=8)))throw Error('Se requieren exclusivamente las cuentas ficticias A/B.');
const school='62baee87-b43a-49ef-90fb-cd2f2b1320ac',student='7a99ea76-287c-4ec2-9c1d-cf348c7da176',evaluation='662754c8-84f3-4ce2-a380-40ed51be7484';
const sessions=[],trace={};let stage='inicio';
const h=token=>({apikey:key,...(token?{Authorization:'Bearer '+token}:{})});
const call=async(path,opts={})=>fetch(url+path,{...opts,cache:'no-store',signal:AbortSignal.timeout(20000)});
async function post(path,body,token){const r=await call(path,{method:'POST',headers:{...h(token),'Content-Type':'application/json'},body:JSON.stringify(body)});return {status:r.status,data:await r.json().catch(()=>null)}}
const rpc=(token,name,body)=>post('/rest/v1/rpc/'+name,body,token);
async function login(name){
 const a=accounts.find(x=>x.email===name+'@lectovia.invalid');const r=await post('/auth/v1/token?grant_type=password',{email:a.email,password:a.pass});
 trace['login_'+name]=r.status;assert.equal(r.status,200);assert.equal(r.data.user.email,a.email);assert.equal(typeof r.data.access_token,'string');sessions.push(r.data.access_token);return r.data.access_token;
}
async function logout(token){return (await call('/auth/v1/logout?scope=local',{method:'POST',headers:h(token)})).status}
const hash=b=>createHash('sha256').update(b).digest('hex');
try{
 stage='acceso';const a=await login('docente.a'),b=await login('docente.b');
 stage='contextos';const ca=await rpc(a,'lectovia_contextos_v',{}),cb=await rpc(b,'lectovia_contextos_v',{});trace.contextos=[ca.status,cb.status];assert.equal(ca.status,200);assert.equal(cb.status,200);assert.ok(ca.data.instituciones.some(i=>i.establecimiento_id===school&&i.rol==='docente'));assert.ok(!cb.data.instituciones.some(i=>i.establecimiento_id===school));
 stage='historial';const hist=await rpc(a,'lectovia_historial_i_y',{p_est:school,p_estudiante:student});trace.historial=hist.status;assert.equal(hist.status,200);assert.ok(hist.data.evaluaciones.some(e=>e.id===evaluation));
 const wav=Buffer.from(await muestraWavP().arrayBuffer()),digest=hash(wav);
 stage='reserva';const reserve=await rpc(a,'lectovia_reservar_audio_t',{p_ambito:'institucional',p_evaluacion:evaluation,p_bytes:wav.length});trace.reserva=reserve.status;assert.equal(reserve.status,200);const row=reserve.data;assert.equal(row.evaluacion_id,evaluation);assert.equal(row.establecimiento_id,school);assert.equal(row.ruta,[school,evaluation,row.id+'.wav'].join('/'));assert.equal(row.bytes,wav.length);assert.ok(['pendiente','confirmado'].includes(row.estado));
 const path='/storage/v1/object/lectovia-audio-institucional/'+row.ruta,download='/storage/v1/object/authenticated/lectovia-audio-institucional/'+row.ruta;
 if(row.estado==='pendiente'){stage='carga';const uploaded=await call(path,{method:'POST',headers:{...h(a),'Content-Type':'audio/wav','x-upsert':'false','Cache-Control':'max-age=0'},body:wav});trace.carga=uploaded.status;if(!uploaded.ok)assert.ok([400,409].includes(uploaded.status),'carga sin éxito');stage='pendiente_no_visible';const pending=await call(download,{headers:h(a)});trace.pendiente_no_visible=pending.status;assert.ok([400,401,403,404].includes(pending.status))}
 stage='confirmacion';const c=await post('/functions/v1/lectovia-confirmar-audio-z',{ambito:'institucional',id:row.id,sha256:digest},a);trace.confirmacion=c.status;assert.equal(c.status,200);assert.equal(c.data.id,row.id);assert.equal(c.data.estado,'confirmado');assert.equal(c.data.sha256,digest);
 stage='descarga_a';const good=await call(download,{headers:h(a)});trace.descarga_a=good.status;assert.ok(good.ok);assert.equal(good.headers.get('content-type')?.split(';')[0],'audio/wav');assert.equal(hash(Buffer.from(await good.arrayBuffer())),digest);
 stage='aislamiento_b';const denied=await call(download,{headers:h(b)});trace.descarga_b=denied.status;assert.ok([400,401,403,404].includes(denied.status));const meta=await call('/rest/v1/audio_institucional_k?select=id&id=eq.'+row.id,{headers:h(b)});assert.equal(meta.status,200);assert.deepEqual(await meta.json(),[]);
 const other=await post('/functions/v1/lectovia-confirmar-audio-z',{ambito:'institucional',id:row.id,sha256:digest},b);trace.confirmacion_b=other.status;assert.ok([401,403].includes(other.status));
 stage='revocacion';trace.cierre_a=await logout(a);assert.ok([200,204].includes(trace.cierre_a));const revoked=await call(download,{headers:h(a)});trace.descarga_revocada=revoked.status;assert.ok([400,401,403,404].includes(revoked.status));
 trace.audio_confirmado=true;trace.bytes=wav.length;trace.hash_igual=true;
}catch{trace.etapa_fallida=stage;process.exitCode=1}finally{
 // Cierre solo de las sesiones creadas por el ensayo. Nunca scope global.
 trace.cierres=[];for(const token of sessions){try{trace.cierres.push(await logout(token))}catch{trace.cierres.push('red')}}
 console.log(JSON.stringify(trace,null,2));
}
