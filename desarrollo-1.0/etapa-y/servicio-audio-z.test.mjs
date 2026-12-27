import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createHandler,validarWav} from './servicio-audio-z/handler.mjs';
import {muestraWavP} from '../audio-cliente-p.mjs';
import {laboratorio,read} from './base-laboratorio.mjs';
const id=randomUUID(),actorId=randomUUID(),sessionId=randomUUID(),ev=randomUUID(),school=randomUUID();
const wav=new Uint8Array(await muestraWavP().arrayBuffer());
const fakeToken=(over={})=>['e30',Buffer.from(JSON.stringify({sub:actorId,session_id:sessionId,role:'authenticated',aal:'aal1',exp:Date.now()/1000+300,...over})).toString('base64url'),'signature'].join('.');
const sha256=Buffer.from(await crypto.subtle.digest('SHA-256',wav)).toString('hex');
const row={id,evaluacion_id:ev,ruta:school+'/'+ev+'/'+id+'.wav',estado:'pendiente',bytes:wav.length};
const req=(payload={ambito:'institucional',id,sha256},token=fakeToken())=>new Request('http://localhost/fn',{method:'POST',headers:{Authorization:'Bearer '+token},body:JSON.stringify(payload)});
const fixture=(over={})=>{const calls=[];const h=createHandler({
 verifyUser:async()=>{calls.push('auth');return {id:actorId}},
 lookup:async(p)=>{calls.push('lookup');assert.equal(p.p_actor,actorId);assert.equal(p.p_sesion,sessionId);assert.equal(p.p_bytes,null);return row},
 download:async(b,p)=>{calls.push('download');assert.equal(b,'lectovia-audio-institucional');assert.equal(p,row.ruta);return new Response(wav)},
 confirm:async(p)=>{calls.push('confirm');assert.equal(p.p_bytes,wav.length);return {...row,estado:'confirmado'}},...over
 });return {h,calls}};
test('WAV canónico: cabecera, longitud, PCM, mono, 16 kHz, datos completos',()=>{
 assert.equal(validarWav(wav,wav.length),true);
 for(const offset of [0,4,8,12,16,20,22,24,28,32,34,36,40]){
  const bad=wav.slice();bad[offset]^=1;assert.equal(validarWav(bad,wav.length),false);
 }
 assert.equal(validarWav(wav,wav.length+2),false);assert.equal(validarWav(wav.subarray(0,44),44),false);
});
test('confirma solo tras Auth, reserva autorizada y descarga binaria',async()=>{
 const {h,calls}=fixture();const r=await h(req());assert.equal(r.status,200);assert.equal((await r.json()).estado,'confirmado');assert.deepEqual(calls,['auth','lookup','download','confirm']);
 const other=fixture();assert.equal((await other.h(req({ambito:'institucional',id,sha256:'0'.repeat(64)}))).status,409);assert.ok(!other.calls.includes('confirm'));
});
test('JWT inválido, vencido, no usuario; jamás toca Storage',async()=>{
 for(const token of ['sb_publishable_test',fakeToken({exp:1}),fakeToken({role:'service_role'}),fakeToken({session_id:null})]){
  const {h,calls}=fixture();assert.equal((await h(req(undefined,token))).status,401);assert.deepEqual(calls,[]);
 }
 const {h,calls}=fixture({verifyUser:async()=>null});assert.equal((await h(req())).status,401);assert.deepEqual(calls,[]);
});
test('reserva negada, campo de ruta no fiable, cuerpo inválido no acceden a Storage',async()=>{
 for(const lookup of [async()=>null,async()=>({...row,ruta:'otro/archivo.wav'})]){
  const {h,calls}=fixture({lookup});assert.ok([403,409].includes((await h(req())).status));assert.ok(!calls.includes('download'));assert.ok(!calls.includes('confirm'));
 }
 const {h,calls}=fixture();assert.equal((await h(req({ambito:'constructor',id}))).status,400);assert.deepEqual(calls,['auth']);
});
test('WAV falso, truncado, tamaño excedido, objeto ausente, revocación final; nunca falso confirmado',async()=>{
 for(const [response,code] of [[new Response(new Uint8Array(wav.length)),422],[new Response(wav.slice(0,-2)),422],[new Response(new Uint8Array(wav.length+2)),422],[new Response('',{status:404}),409]]){
  const {h,calls}=fixture({download:async()=>response});assert.equal((await h(req())).status,code);assert.ok(!calls.includes('confirm'));
 }
 const {h}=fixture({confirm:async()=>null});assert.equal((await h(req())).status,409);
});
test('puente SQL desechable: solo servicio, sesión, aislamiento, consentimiento, vencimiento e idempotencia',async()=>{
 const {db,actor,cuentas,anon}=await laboratorio();
 const one=async(q,p=[]) =>(await db.query(q,p)).rows[0];
 const reset=()=>db.exec('RESET ROLE');
 const service=async()=>{await reset();await db.exec('SET ROLE service_role')};
 const c=cuentas['docente.a'],b=cuentas['docente.b'];
 try{
  await db.exec(`CREATE ROLE service_role NOLOGIN; GRANT USAGE ON SCHEMA public TO service_role;
  CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,nullif(current_setting('lectovia.jwt',true),'')::jsonb,'{}'::jsonb)$$;
  CREATE SCHEMA storage; CREATE TABLE storage.buckets(id text PRIMARY KEY,name text NOT NULL,public boolean NOT NULL,file_size_limit bigint,allowed_mime_types text[]); CREATE TABLE storage.objects(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),bucket_id text NOT NULL REFERENCES storage.buckets(id),name text NOT NULL,metadata jsonb,UNIQUE(bucket_id,name)); ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY; GRANT USAGE ON SCHEMA storage TO authenticated,anon; GRANT SELECT,INSERT,UPDATE,DELETE ON storage.objects TO authenticated,anon;`);
  await db.exec(await read('audio-y.sql'));await db.exec(await read('semilla-audio-y.sql'));await db.exec(await read('servicio-audio-z/puente-z.sql'));
  const st=await one("SELECT e.id estudiante,e.establecimiento_id est,m.curso_id curso,p.id periodo FROM public.estudiantes e JOIN public.matriculas m ON m.estudiante_id=e.id JOIN public.periodos_evaluacion p ON p.establecimiento_id=e.establecimiento_id WHERE e.nombre='Estudiante ficticio A-01'");
  const ins=(await one('SELECT id FROM public.instrumentos_lectores')).id;
  const newev=randomUUID();
  await actor('docente.a');await one("SELECT public.lectovia_guardar_i_y($1,$2,$3,$4,$5,$6,'2027-03-10',10,ARRAY[2],30,'Fluida',NULL,'Prueba ficticia')",[newev,st.est,st.curso,st.estudiante,st.periodo,ins]);
  const a=(await one("SELECT public.lectovia_reservar_audio_t('institucional',$1,$2) r",[newev,wav.length])).r;
  await db.query("INSERT INTO storage.objects(bucket_id,name,metadata) VALUES('lectovia-audio-institucional',$1,$2)",[a.ruta,{mimetype:'audio/wav',size:wav.length}]);
  const call=(who=c,bytes=null,amb='institucional',aid=a.id)=>one('SELECT public.lectovia_audio_servicio_z($1,$2,$3,$4,$5,$6) r',[amb,aid,who.u,who.s,'aal1',bytes]);
  await assert.rejects(call(c,wav.length));await anon();await assert.rejects(call(c,wav.length));
  await service();await assert.rejects(call(b));await assert.rejects(call({...c,s:randomUUID()}));assert.equal((await call()).r.estado,'pendiente');
  await assert.rejects(call(c,wav.length+2));
  await reset();await db.query("UPDATE public.audio_institucional_k SET vence_en=now()-interval '1 second' WHERE id=$1",[a.id]);
  await service();await assert.rejects(call(c,wav.length));
  await reset();await db.query("UPDATE public.audio_institucional_k SET vence_en=now()+interval '20 min' WHERE id=$1",[a.id]);
  await service();assert.equal((await call(c,wav.length)).r.estado,'confirmado');assert.equal((await call(c,wav.length)).r.estado,'confirmado');
  await actor('docente.a');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,1);await actor('docente.b');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,0);
  await reset();await db.query("INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES($1,$2,'revocado',now(),$3)",[st.est,st.estudiante,cuentas['admin.a'].u]);
  await service();await assert.rejects(call(c,wav.length));await actor('docente.a');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,0);
  await reset();const prof=(await one('SELECT id FROM public.estudiantes_profesionales')).id,pe=randomUUID(),pc=cuentas['profesional'];
  await actor('profesional');await one("SELECT public.lectovia_guardar_p_y($1,$2,$3,'2027-03-10',10,ARRAY[2],30,'Fluida',NULL,'Prueba ficticia')",[pe,prof,ins]);
  const pa=(await one("SELECT public.lectovia_reservar_audio_t('profesional',$1,$2) r",[pe,wav.length])).r;
  await db.query("INSERT INTO storage.objects(bucket_id,name,metadata) VALUES('lectovia-audio-profesional',$1,$2)",[pa.ruta,{mimetype:'audio/wav',size:wav.length}]);
  await service();await assert.rejects(call(c,wav.length,'profesional',pa.id));assert.equal((await call(pc,wav.length,'profesional',pa.id)).r.estado,'confirmado');
  await actor('profesional');assert.equal((await one("SELECT count(*) n FROM storage.objects WHERE bucket_id='lectovia-audio-profesional'")).n,1);
  await reset();await db.query('DELETE FROM auth.sessions WHERE id=$1',[pc.s]);await service();await assert.rejects(call(pc,wav.length,'profesional',pa.id));

 }finally{await db.close()}
});
