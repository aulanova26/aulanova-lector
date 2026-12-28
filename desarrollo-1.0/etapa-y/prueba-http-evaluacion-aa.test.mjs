import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {ensayo,URL_PRUEBAS,ID_ENSAYO} from './prueba-http-evaluacion-aa.mjs';
const emailA='docente.a@lectovia.invalid',emailB='docente.b@lectovia.invalid';
const accounts=[{email:emailA,pass:'solo-fixture-a'},{email:emailB,pass:'solo-fixture-b'}];
const schoolA='62baee87-b43a-49ef-90fb-cd2f2b1320ac';
function mock({allowCross=false,allowRevoked=false,failClose=false}={}){
 const schoolB=randomUUID(),a=randomUUID(),b=randomUUID(),course=randomUUID(),student=randomUUID(),period=randomUUID(),instrument=randomUUID();
 const writes=new Map(),sessions=new Set(),closes=[];let saveCalls=0;
 const response=(data,status=200)=>new Response(status===204?null:JSON.stringify(data),{status,headers:{'Content-Type':'application/json'}});
 const fetcher=async(raw,opts)=>{
  const {pathname,searchParams}=new URL(raw),token=opts.headers.Authorization?.slice(7),who=token==='A'?a:token==='B'?b:null,p=opts.body?JSON.parse(opts.body):null;
  assert.equal(new URL(raw).origin,URL_PRUEBAS);assert.equal(opts.headers.apikey,'sb_publishable_fixture');assert.equal(opts.cache,'no-store');
  if(pathname==='/auth/v1/token'){const t=p.email===emailA?'A':'B';sessions.add(t);return response({access_token:t,user:{id:t==='A'?a:b,email:p.email}})}
  if(pathname==='/auth/v1/user')return response({id:who,email:token==='A'?emailA:emailB});
  if(pathname==='/auth/v1/logout'){assert.equal(searchParams.get('scope'),'local');closes.push(token);sessions.delete(token);return response(null,failClose&&token==='B'?503:204)}
  if(pathname.endsWith('/lectovia_contextos_v'))return response({usuario_id:who,instituciones:[{establecimiento_id:token==='A'?schoolA:schoolB,rol:'docente',requiere_mfa:false}]});
  const rows={'/rest/v1/cursos':course,'/rest/v1/estudiantes':student,'/rest/v1/periodos_evaluacion':period,'/rest/v1/instrumentos_lectores':instrument};
  if(rows[pathname]){assert.equal(token,'A');return response([{id:rows[pathname]}])}
  if(pathname.endsWith('/lectovia_guardar_i_y')){
   if(token!=='A')return response({},allowCross?200:403);
   saveCalls++;assert.equal(p.p_id,ID_ENSAYO);assert.equal(p.p_est,schoolA);assert.equal(p.p_estudiante,student);assert.equal(p.p_curso,course);assert.equal(p.p_periodo,period);assert.equal(p.p_instrumento,instrument);
   assert.deepEqual(p.p_marcas,[3,8]);assert.equal(p.p_segundos,60);
   const r={id:p.p_id,establecimiento_id:schoolA,estudiante_id:student,evaluador_id:a,curso_id:course,instrumento_id:instrument,pcpm:18,precision_lectora:90,revision:0,medicion:{},calidad_lectora:'Unidades cortas'};writes.set(r.id,r);return response(r);
  }
  if(pathname.endsWith('/lectovia_historial_i_y')){
   if(!sessions.has(token)&&!(allowRevoked&&token==='A'))return response({},token?403:401);
   if(token==='B')return response({},allowCross?200:403);
   return response({estudiante_id:student,evaluaciones:[...writes.values()]});
  }
  if(pathname==='/rest/v1/evaluaciones_institucionales_vigentes'){assert.equal(token,'B');return response([])}
  throw Error('Ruta inesperada');
 };
 return {fetcher,writes,closes,get saveCalls(){return saveCalls}};
}
const run=m=>ensayo({url:URL_PRUEBAS,key:'sb_publishable_fixture',accounts,fetcher:m.fetcher});
test('Ensayo HTTP simulado: guardado único, aislamiento, revocación, cierre de ambas sesiones',async()=>{const m=mock(),r=await run(m);assert.equal(r.ok,true,JSON.stringify(r));assert.equal(r.pcpm,18);assert.equal(r.precision,90);assert.equal(m.saveCalls,2);assert.equal(m.writes.size,1);assert.deepEqual(m.closes.sort(),['A','B']);assert.ok(!JSON.stringify(r).includes('solo-fixture'))});
test('Rechaza acceso cruzado inesperado y cierra las dos sesiones',async()=>{const m=mock({allowCross:true}),r=await run(m);assert.equal(r.ok,false);assert.equal(r.etapa_fallida,'aislamiento');assert.deepEqual(m.closes.sort(),['A','B'])});
test('Falla si un JWT revocado aún devuelve historial',async()=>{const m=mock({allowRevoked:true}),r=await run(m);assert.equal(r.ok,false);assert.equal(r.etapa_fallida,'revocacion')});
test('No certifica si el cierre remoto falla',async()=>{const m=mock({failClose:true}),r=await run(m);assert.equal(r.ok,false);assert.equal(r.etapa_fallida,'cierre')});
test('Bloquea proyecto distinto y cuentas no ficticias antes de tocar red',async()=>{const m=mock();await assert.rejects(ensayo({url:'https://ipjqtofzyvhccjkglsuc.supabase.co',key:'sb_publishable_fixture',accounts,fetcher:m.fetcher}));await assert.rejects(ensayo({url:URL_PRUEBAS,key:'sb_publishable_fixture',accounts:[...accounts.slice(0,1),{email:'otro@example.org',pass:'12345678'}],fetcher:m.fetcher}));assert.equal(m.saveCalls,0)});
