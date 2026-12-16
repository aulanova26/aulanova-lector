// N: HTTP -> rol autenticado del fixture -> RPC privado -> vista vigente real PostgreSQL.
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {abrirLaboratorio} from './servidor-laboratorio-n.mjs';
import {crearPersistencia,prepararEnvio,prepararRectificacion} from './persistencia-evaluacion.mjs';
const container=process.argv[2];
const lab=await abrirLaboratorio(container);
try{
 const page=await fetch(lab.address);assert.equal(page.status,200);assert.match(await page.text(),/Piloto de persistencia/);
 const {personas,fixtures}=await (await fetch(lab.address+'/api/piloto')).json();
 const a=personas.find(x=>x.n===3).token,b=personas.find(x=>x.n===2).token;
 const auth=(token)=>({Authorization:'Bearer '+token});
 const ctx=await(await fetch(lab.address+'/api/contexto',{headers:auth(a)})).json();
 assert.equal(ctx.contextos.profesional,true);assert.equal(ctx.instrumento.id,fixtures.instrumento);assert.equal(ctx.instrumento.texto,'uno dos tres cuatro');
 const client=crearPersistencia({base:lab.address,token:a}),foreign=crearPersistencia({base:lab.address,token:b});
 const data={instrumento:ctx.instrumento.id,fecha:fixtures.fecha,ultima:4,marcas:[3,2],segundos:60,calidad:'Fluida',prosodia:{ritmo:2},observaciones:"Prueba ficticia: O'Riley"};
 let first=true;
 const lost=crearPersistencia({base:lab.address,token:a,fetcher:async(...p)=>{const r=await fetch(...p);if(first){first=false;await r.text();throw Error('respuesta interrumpida')}return r}});
 const saved={};
 for(const ambito of ['institucional','profesional']){
  const op=prepararEnvio(ambito,{...fixtures[ambito],...data});
  if(ambito==='institucional')await assert.rejects(()=>lost.guardar(op),e=>e.codigo==='RED');
  const r=await client.guardar(op);
  assert.equal(r.id,op.solicitud.id);assert.equal(r.pcpm,2);assert.equal(r.precision_lectora,50);assert.equal(r.medicion.observaciones,data.observaciones);
  assert.equal(r.medicion.prosodia.ritmo,2);
  assert.deepEqual((await client.consultar(ambito,r.id)).medicion.marcas,[2,3]);
  assert.equal((await client.guardar(op)).id,r.id);
  const altered=prepararEnvio(ambito,{...fixtures[ambito],...data,id:r.id,marcas:[2]});
  await assert.rejects(()=>client.guardar(altered),e=>e.codigo==='VALIDACION');
  await assert.rejects(()=>foreign.consultar(ambito,r.id),e=>e.codigo==='NO_VISIBLE');
  await assert.rejects(()=>foreign.guardar(prepararEnvio(ambito,{...fixtures[ambito],...data})),e=>e.codigo==='PERMISO');
  const injected=await fetch(lab.address+'/api/evaluaciones/'+ambito,{method:'POST',headers:{...auth(a),'Content-Type':'application/json'},body:JSON.stringify({...op.solicitud,pcpm:999})});assert.equal(injected.status,422);
  saved[ambito]=r.id;
  const f=fixtures[ambito],before=await client.historial(ambito,f.estudiante,f.colegio);
  assert.equal(before.evaluaciones.find(x=>x.id===r.id).pcpm,2);
  assert.equal((await client.revisiones(ambito,r.id)).rectificable,true);
  const change=prepararRectificacion(ambito,r.id,{...data,revision:0,motivo:'Corrección ficticia de marcas',marcas:[2]});
  if(ambito==='institucional'){
   const lostRect=crearPersistencia({base:lab.address,token:a,fetcher:async(...p)=>{const response=await fetch(...p);await response.text();throw Error('respuesta perdida')}});
   await assert.rejects(()=>lostRect.rectificar(change),e=>e.codigo==='RED');
   await assert.rejects(()=>client.rectificar(change),e=>e.codigo==='CONFLICTO');
  }else assert.equal((await client.rectificar(change)).revision,1);
  const after=await client.revisiones(ambito,r.id);
  assert.equal(after.revision,1);assert.equal(after.original.pcpm,2);assert.equal(after.vigente.pcpm,3);assert.equal(after.revisiones.length,1);assert.equal(after.revisiones[0].motivo,change.solicitud.motivo);
  assert.equal(after.revisiones[0].anterior.pcpm,2);assert.equal(after.revisiones[0].nuevo.precision,75);
  const report=await client.informe(ambito,f.estudiante,f.colegio);assert.equal(report.total,before.total);assert.equal(report.evaluaciones.find(x=>x.id===r.id).pcpm,3);
  const change2=prepararRectificacion(ambito,r.id,{...data,revision:1,motivo:'Corrección ficticia no lector',ultima:0,marcas:[],calidad:'No lector',prosodia:null});
  const noLector=await client.rectificar(change2);assert.equal(noLector.pcpm,0);assert.equal(noLector.precision_lectora,null);assert.equal(noLector.revision,2);
  const report2=await client.informe(ambito,f.estudiante,f.colegio);assert.equal(report2.evaluaciones.find(x=>x.id===r.id).pcpm,0);assert.equal(report2.evaluaciones.find(x=>x.id===r.id).precision_lectora,null);
  const revs=await client.revisiones(ambito,r.id);assert.equal(revs.original.pcpm,2);assert.equal(revs.revisiones.length,2);
  await assert.rejects(()=>foreign.historial(ambito,f.estudiante,f.colegio),e=>e.codigo==='PERMISO');
  await assert.rejects(()=>foreign.informe(ambito,f.estudiante,f.colegio),e=>e.codigo==='PERMISO');
  await assert.rejects(()=>foreign.revisiones(ambito,r.id),e=>e.codigo==='PERMISO');
  await assert.rejects(()=>foreign.rectificar(change2),e=>e.codigo==='PERMISO');
  if(ambito==='institucional'){
   const admin=crearPersistencia({base:lab.address,token:personas.find(x=>x.n===1).token});
   assert.equal((await admin.revisiones(ambito,r.id)).rectificable,false);
   assert.equal((await admin.informe(ambito,f.estudiante,f.colegio)).informe,true);
   await assert.rejects(()=>admin.rectificar(change2),e=>e.codigo==='PERMISO');
  }
 }
 // Verificar diferencia entre permiso de ver ficha y permiso de generar informe PIE.
 const pie=(sql)=>{const r=spawnSync('docker',['exec',container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-c',sql],{encoding:'utf8',timeout:10000});assert.equal(r.status,0,r.stderr)};
 pie("UPDATE public.usuarios_establecimientos SET rol='evaluador',informes_autorizados=false WHERE usuario_id='10000000-0000-0000-0000-000000000003' AND establecimiento_id='00000000-0000-0000-0000-000000000001'; INSERT INTO public.asignaciones_pie(usuario_id,establecimiento_id,matricula_id) SELECT '10000000-0000-0000-0000-000000000003',establecimiento_id,id FROM public.matriculas WHERE estudiante_id='30000000-0000-0000-0000-000000000001';");
 const fi=fixtures.institucional;
 assert.equal((await client.historial('institucional',fi.estudiante,fi.colegio)).evaluaciones.some(x=>x.id===saved.institucional),true);
 await assert.rejects(()=>client.informe('institucional',fi.estudiante,fi.colegio),e=>e.codigo==='PERMISO');
 pie("UPDATE public.usuarios_establecimientos SET informes_autorizados=true WHERE usuario_id='10000000-0000-0000-0000-000000000003' AND establecimiento_id='00000000-0000-0000-0000-000000000001'");
 assert.equal((await client.informe('institucional',fi.estudiante,fi.colegio)).informe,true);
 console.log('O: historial, rectificación sin pérdida del original, conflicto de versión, informe actualizado y permisos PIE comprobados');
 const after=prepararEnvio('profesional',{...fixtures.profesional,...data});
 const revoked=spawnSync('docker',['exec',container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-c',"DELETE FROM auth.sessions WHERE id='d9000000-0000-0000-0000-000000000003'"],{encoding:'utf8',timeout:5000});
 assert.equal(revoked.status,0);
 await assert.rejects(()=>client.guardar(after),e=>e.codigo==='PERMISO');
 assert.equal((await fetch(lab.address+'/api/contexto',{headers:auth(a)})).status,403);
 await assert.rejects(()=>client.historial('institucional',fi.estudiante,fi.colegio),e=>e.codigo==='PERMISO');
 await assert.rejects(()=>client.informe('profesional',fixtures.profesional.estudiante),e=>e.codigo==='PERMISO');
 console.log('N: ambos guardados HTTP, lecturas persistidas, reintentos, métricas servidor, aislamiento y sesión revocada comprobados');
}finally{await lab.close()}
