// Ensayo reproducible de persistencia remota. Solo lectovia-pruebas, datos ficticios.
// Las dos contraseñas de prueba se leen de stdin; jamás se escriben ni imprimen.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import {calcularMetricas} from '../evaluacion.mjs';

export const URL_PRUEBAS='https://yurntnvnlibykkqkzyfy.supabase.co';
const A='docente.a@lectovia.invalid',B='docente.b@lectovia.invalid';
const COLEGIO_A='62baee87-b43a-49ef-90fb-cd2f2b1320ac';
// ID de ensayo estable: reejecutar no duplica la evaluación ni cambia su solicitud.
export const ID_ENSAYO='aaf9b9fa-68ea-4dd3-9e4b-d1117daf6342';
const ID_DENEGADO='aaf9b9fa-68ea-4dd3-9e4b-d1117daf6343';
const uuid=x=>typeof x==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(x);
const denied=s=>s===401||s===403;
const logoutOk=s=>s===200||s===204;
const metric=calcularMetricas({palabras:20,errores:2,segundos:60});
function validConfig(url,key,accounts){
 if(url!==URL_PRUEBAS||!/^sb_publishable_[\w-]+$/.test(key??''))throw Error('Configuración no autorizada');
 if(!Array.isArray(accounts)||accounts.length!==2||![A,B].every(email=>accounts.filter(x=>x?.email===email&&typeof x.pass==='string'&&x.pass.length>=8).length===1))throw Error('Se requieren solo las dos cuentas de laboratorio.');
}
export async function ensayo({url,key,accounts,fetcher=globalThis.fetch}){
 validConfig(url,key,accounts);
 const trace={ok:false},sessions=new Set();let stage='inicio';
 const headers=token=>({apikey:key,...(token?{Authorization:'Bearer '+token}:{})});
 async function request(path,{token,body,method=body===undefined?'GET':'POST'}={}){
  const response=await fetcher(url+path,{method,headers:{...headers(token),...(body!==undefined?{'Content-Type':'application/json'}:{})},...(body!==undefined?{body:JSON.stringify(body)}:{}),cache:'no-store',signal:AbortSignal.timeout(20000)});
  const data=await response.json().catch(()=>null);return {status:response.status,data};
 }
 const rpc=(token,name,body)=>request('/rest/v1/rpc/'+name,{token,body});
 async function login(email){
  const a=accounts.find(x=>x.email===email);
  const r=await request('/auth/v1/token?grant_type=password',{body:{email:a.email,password:a.pass}});
  assert.equal(r.status,200);assert.equal(r.data?.user?.email,email);assert.ok(uuid(r.data?.user?.id));assert.ok(typeof r.data?.access_token==='string'&&r.data.access_token.length>0);
  const token=r.data.access_token;sessions.add(token);
  const user=await request('/auth/v1/user',{token});assert.equal(user.status,200);assert.equal(user.data?.id,r.data.user.id);assert.equal(user.data?.email,email);
  return {token,id:r.data.user.id};
 }
 async function logout(token){return (await request('/auth/v1/logout?scope=local',{token,method:'POST'})).status}
 async function one(token,table,filters){
  const q=new URLSearchParams(filters),r=await request('/rest/v1/'+table+'?'+q,{token});
  assert.equal(r.status,200);assert.ok(Array.isArray(r.data)&&r.data.length===1&&uuid(r.data[0].id));return r.data[0];
 }
 function record(r,p){
  assert.equal(r.status,200);assert.equal(r.data?.id,p.p_id);assert.equal(r.data?.establecimiento_id,p.p_est);assert.equal(r.data?.estudiante_id,p.p_estudiante);assert.equal(r.data?.curso_id,p.p_curso);assert.equal(r.data?.instrumento_id,p.p_instrumento);assert.equal(r.data?.evaluador_id,p.actor);
  assert.equal(r.data?.pcpm,metric.pcpm);assert.equal(r.data?.precision_lectora,metric.precision);assert.equal(r.data?.calidad_lectora,p.p_calidad);assert.equal(r.data?.revision,0);assert.ok(r.data?.medicion&&typeof r.data.medicion==='object');
 }
 try{
  stage='autenticacion';const a=await login(A),b=await login(B);assert.notEqual(a.id,b.id);trace.autenticacion_doble=true;
  stage='perfiles';const [ca,cb]=await Promise.all([rpc(a.token,'lectovia_contextos_v',{}),rpc(b.token,'lectovia_contextos_v',{})]);
  assert.equal(ca.status,200);assert.equal(cb.status,200);assert.equal(ca.data?.usuario_id,a.id);assert.equal(cb.data?.usuario_id,b.id);
  assert.ok(ca.data.instituciones.length===1&&ca.data.instituciones[0].establecimiento_id===COLEGIO_A&&ca.data.instituciones[0].rol==='docente'&&!ca.data.instituciones[0].requiere_mfa);
  assert.ok(cb.data.instituciones.length===1&&uuid(cb.data.instituciones[0].establecimiento_id)&&cb.data.instituciones[0].establecimiento_id!==COLEGIO_A&&cb.data.instituciones[0].rol==='docente'&&!cb.data.instituciones[0].requiere_mfa);
  trace.colegios_distintos=true;
  stage='datos_ficticios';const [curso,estudiante,periodo,instrumento]=await Promise.all([
   one(a.token,'cursos',{select:'id,nombre',establecimiento_id:'eq.'+COLEGIO_A,nombre:'eq.4° A ficticio',anio:'eq.2027'}),
   one(a.token,'estudiantes',{select:'id,nombre',establecimiento_id:'eq.'+COLEGIO_A,nombre:'eq.Estudiante ficticio A-01'}),
   one(a.token,'periodos_evaluacion',{select:'id,nombre',establecimiento_id:'eq.'+COLEGIO_A,nombre:'eq.Marzo de laboratorio',anio:'eq.2027'}),
   one(a.token,'instrumentos_lectores',{select:'id,codigo',codigo:'eq.LAB-Y-4',publicado:'eq.true',version:'eq.1'})
  ]);
  const p={p_id:ID_ENSAYO,p_est:COLEGIO_A,p_curso:curso.id,p_estudiante:estudiante.id,p_periodo:periodo.id,p_instrumento:instrumento.id,p_fecha:'2027-03-11',p_ultima:20,p_marcas:[3,8],p_segundos:60,p_calidad:'Unidades cortas',p_prosodia:{entonacion:2,pausas:2,ritmo:2,enfasis:2,expresividad:2},p_notas:'ENSAYO AA - datos ficticios'};
  stage='guardado';const r=await rpc(a.token,'lectovia_guardar_i_y',p);record(r,{...p,actor:a.id});trace.guardar_http=r.status;
  stage='reintento';const same=await rpc(a.token,'lectovia_guardar_i_y',p);record(same,{...p,actor:a.id});trace.reintento_http=same.status;
  stage='historial';const params={p_est:COLEGIO_A,p_estudiante:estudiante.id};const hist=await rpc(a.token,'lectovia_historial_i_y',params);
  assert.equal(hist.status,200);assert.equal(hist.data?.estudiante_id,estudiante.id);assert.equal(hist.data.evaluaciones.filter(e=>e.id===ID_ENSAYO).length,1);trace.historial_un_registro=true;
  stage='aislamiento';const deniedRead=await rpc(b.token,'lectovia_historial_i_y',params);assert.ok(denied(deniedRead.status));trace.historial_b=deniedRead.status;
  const row=await request('/rest/v1/evaluaciones_institucionales_vigentes?select=id&id=eq.'+ID_ENSAYO,{token:b.token});assert.ok(denied(row.status)||(row.status===200&&Array.isArray(row.data)&&row.data.length===0));trace.lectura_cruzada_denegada=true;
  const write=await rpc(b.token,'lectovia_guardar_i_y',{...p,p_id:ID_DENEGADO});assert.ok(denied(write.status));trace.guardado_b=write.status;
  stage='anonimo';const anon=await rpc(null,'lectovia_historial_i_y',params);assert.ok(denied(anon.status));trace.anonimo=anon.status;
  stage='revocacion';const closed=await logout(a.token);assert.ok(logoutOk(closed));sessions.delete(a.token);
  const revoked=await rpc(a.token,'lectovia_historial_i_y',params);assert.ok(denied(revoked.status));trace.historial_revocado=revoked.status;
  trace.pcpm=metric.pcpm;trace.precision=metric.precision;trace.ok=true;
 }catch{trace.etapa_fallida=stage}
 finally{
  trace.cierres=[];for(const token of sessions){try{const status=await logout(token);trace.cierres.push(status);if(!logoutOk(status)){trace.ok=false;trace.etapa_fallida??='cierre'}}catch{trace.cierres.push('red');trace.ok=false;trace.etapa_fallida??='cierre'}}
 }
 return trace;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 try{
  const accounts=JSON.parse(readFileSync(0,'utf8'));
  const result=await ensayo({url:process.env.LECTOVIA_PRUEBAS_URL,key:process.env.LECTOVIA_PRUEBAS_CLAVE,accounts});
  console.log(JSON.stringify(result,null,2));if(!result.ok)process.exitCode=1;
 }catch{console.log(JSON.stringify({ok:false,etapa_fallida:'configuracion_o_entrada_privada'}));process.exitCode=1}
}
