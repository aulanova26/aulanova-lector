// N: HTTP -> rol autenticado del fixture -> RPC privado -> vista vigente real PostgreSQL.
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {abrirLaboratorio} from './servidor-laboratorio-n.mjs';
import {crearPersistencia,prepararEnvio} from './persistencia-evaluacion.mjs';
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
 }
 const after=prepararEnvio('profesional',{...fixtures.profesional,...data});
 const revoked=spawnSync('docker',['exec',container,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres','-c',"DELETE FROM auth.sessions WHERE id='d9000000-0000-0000-0000-000000000003'"],{encoding:'utf8',timeout:5000});
 assert.equal(revoked.status,0);
 await assert.rejects(()=>client.guardar(after),e=>e.codigo==='PERMISO');
 assert.equal((await fetch(lab.address+'/api/contexto',{headers:auth(a)})).status,403);
 console.log('N: ambos guardados HTTP, lecturas persistidas, reintentos, métricas servidor, aislamiento y sesión revocada comprobados');
}finally{await lab.close()}
