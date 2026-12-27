import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {laboratorio,read} from './base-laboratorio.mjs';
import {muestraWavP} from '../audio-cliente-p.mjs';
import {validarWavP} from '../audio-laboratorio-p.mjs';
test('Y: SQL real local: esquema W+Y, perfiles, evaluación, historial, aislamiento, audio',async t=>{
 const {db,actor,anon,cuentas}=await laboratorio();
 const one=async(q,p=[])=> (await db.query(q,p)).rows[0];
 const root=()=>db.exec('RESET ROLE');
 const byName=async(n)=>one('SELECT e.id estudiante,e.establecimiento_id est,m.curso_id curso,p.id periodo FROM public.estudiantes e JOIN public.matriculas m ON m.estudiante_id=e.id JOIN public.periodos_evaluacion p ON p.establecimiento_id=e.establecimiento_id WHERE e.nombre=$1',[n]);
 const a=await byName('Estudiante ficticio A-01'),a2=await byName('Estudiante ficticio A-02'),b=await byName('Estudiante ficticio B-01');
 const ins=(await one('SELECT id FROM public.instrumentos_lectores')).id, prof=(await one('SELECT id FROM public.estudiantes_profesionales')).id;
 const id=randomUUID(),id2=randomUUID(),pid=randomUUID();
 const save=(ev,st,marks=[2])=>one("SELECT public.lectovia_guardar_i_y($1,$2,$3,$4,$5,$6,'2027-03-10',10,$7::integer[],30,'Fluida',NULL,'Prueba ficticia') v",[ev,st.est,st.curso,st.estudiante,st.periodo,ins,marks]);
 const hist=(st)=>one('SELECT public.lectovia_historial_i_y($1,$2) v',[st.est,st.estudiante]);
 try {
 await t.test('MFA pendiente no abre colegio; AAL2 local lo habilita',async()=>{
  await actor('admin.a');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,0);
  await actor('admin.a','aal2');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,2);
 });
 await t.test('docente A: medición del servidor, idempotencia y no escritura directa',async()=>{
  await actor('docente.a');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,2);
  const r=(await save(id,a)).v;assert.equal(r.pcpm,18);assert.equal(r.precision_lectora,90);assert.equal(r.medicion.errores,1);
  assert.equal((await save(id,a)).v.id,id);assert.equal((await hist(a)).v.total,1);
  await assert.rejects(save(id,a,[1,2]));await assert.rejects(db.exec('DELETE FROM public.evaluaciones'));
  await assert.rejects(save(randomUUID(),b));await assert.rejects(hist(b));
 });
 await t.test('evaluador PIE limitado a una ficha; docente B no ve A',async()=>{
  await actor('evaluador.a');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,1);
  await assert.rejects(hist(a2));await assert.rejects(save(randomUUID(),a2));
  await actor('docente.b');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,1);
  await assert.rejects(hist(a));assert.equal((await save(id2,b)).v.pcpm,18);
 });
 await t.test('profesional separado y cálculo de resultado',async()=>{
  await actor('profesional');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,0);
  const r=(await one("SELECT public.lectovia_guardar_p_y($1,$2,$3,'2027-03-10',10,ARRAY[2],30,'Fluida',NULL,'Prueba ficticia') v",[pid,prof,ins])).v;
  assert.equal(r.pcpm,18);assert.equal((await one('SELECT public.lectovia_historial_p_y($1) v',[prof])).v.total,1);
  await actor('docente.a');await assert.rejects(one('SELECT public.lectovia_historial_p_y($1)',[prof]));
 });
 await t.test('central admin, sin perfil, anónimo y sesión falsa no leen datos',async()=>{
  for(const n of ['central','sinperfil']){await actor(n,n==='central'?'aal2':'aal1');assert.equal((await one('SELECT count(*) n FROM public.estudiantes')).n,0);await assert.rejects(hist(a))}
  await actor('docente.a','aal2',true);await assert.rejects(hist(a));await anon();await assert.rejects(hist(a));
 });
 await t.test('candidato audio: muestra WAV real validada; reserva y RLS de catálogo; no confirmación por cliente',async()=>{
  await root();await db.exec(`CREATE SCHEMA storage; CREATE TABLE storage.buckets(id text PRIMARY KEY,name text NOT NULL,public boolean NOT NULL,file_size_limit bigint,allowed_mime_types text[]); CREATE TABLE storage.objects(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),bucket_id text NOT NULL REFERENCES storage.buckets(id),name text NOT NULL,metadata jsonb,UNIQUE(bucket_id,name)); ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY; GRANT USAGE ON SCHEMA storage TO authenticated,anon; GRANT SELECT,INSERT,UPDATE,DELETE ON storage.objects TO authenticated,anon;`);
  await db.exec(await read('audio-y.sql'));await db.exec(await read('semilla-audio-y.sql'));
  const wav=muestraWavP(),bytes=Buffer.from(await wav.arrayBuffer());validarWavP(bytes);
  await actor('docente.a');const reserva=(await one("SELECT public.lectovia_reservar_audio_t('institucional',$1,$2) r",[id,wav.size])).r;
  assert.equal(reserva.estado,'pendiente');assert.equal(reserva.bytes,wav.size);
  await assert.rejects(one("SELECT privado.confirmar_audio_i_l($1,'audio/wav',$2)",[reserva.id,wav.size]));
  await assert.rejects(one("SELECT public.lectovia_reservar_audio_t('institucional',$1,$2)",[id2,wav.size]));
  const deniedId=randomUUID();await save(deniedId,a2);await assert.rejects(one("SELECT public.lectovia_reservar_audio_t('institucional',$1,$2)",[deniedId,wav.size]));
  // Es catálogo simulado local, no API ni archivo Storage remoto.
  await db.query("INSERT INTO storage.objects(bucket_id,name,metadata) VALUES('lectovia-audio-institucional',$1,$2)",[reserva.ruta,{mimetype:'audio/wav',size:wav.size}]);
  assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,0);
  await root();await one("SELECT privado.confirmar_audio_i_l($1,'audio/wav',$2)",[reserva.id,wav.size]);
  await actor('docente.a');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,1);
  await actor('docente.b');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,0);
  await actor('profesional');const reservaP=(await one("SELECT public.lectovia_reservar_audio_t('profesional',$1,$2) r",[pid,wav.size])).r;assert.equal(reservaP.estado,'pendiente');await db.query("INSERT INTO storage.objects(bucket_id,name,metadata) VALUES('lectovia-audio-profesional',$1,$2)",[reservaP.ruta,{mimetype:'audio/wav',size:wav.size}]);
  await root();await one("SELECT privado.confirmar_audio_p_l($1,'audio/wav',$2)",[reservaP.id,wav.size]);await actor('profesional');assert.equal((await one('SELECT count(*) n FROM storage.objects')).n,1);
  await root();await db.query("DELETE FROM auth.sessions WHERE id=$1",[cuentas['docente.a'].s]);await actor('docente.a');await assert.rejects(hist(a));
 });
 }finally{await db.close()}
});
