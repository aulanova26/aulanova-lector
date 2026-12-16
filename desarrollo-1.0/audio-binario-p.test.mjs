import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {createServer} from 'node:http';
import {crearAudioP,muestraWavP} from './audio-cliente-p.mjs';
import {crearStorageP,validarWavP} from './audio-laboratorio-p.mjs';

const wav=async opts=>Buffer.from(await muestraWavP(opts).arrayBuffer());
test('Límites de duración y tamaño PCM',async()=>{
 for(const segundos of [1/16000,.35,60])assert.ok(validarWavP(await wav({segundos})));
 for(const segundos of [0,.000001,60.1])assert.throws(()=>muestraWavP({segundos}));
});
test('Cabecera exacta y archivo completo',async()=>{
 const b=await wav();
 for(const pos of [0,8,12,36]){
  const c=Buffer.from(b);c[pos]^=128;
  assert.equal(validarWavP(c),false);
 }
 assert.equal(validarWavP(b.subarray(0,-1)),false);
});
for(const ambito of ['institucional','profesional'])test('Ciclo HTTP con catálogo simulado '+ambito,async t=>{
 const ev=randomUUID(),id=randomUUID();
 let estado='pendiente',meta=null;
 const storage=crearStorageP({
  fail:(codigo,message,status)=>Object.assign(Error(message),{codigo,status}),
  reply:(res,status,data)=>res.writeHead(status,{'Content-Type':'application/json'}).end(JSON.stringify(data)),
  query:(_,sql,v)=>{
   if(sql.includes('reservar_audio'))return {id,estado,ruta:id};
   if(sql.includes('INSERT INTO storage')){meta={id,evaluacion_id:ev,hash:v.hash,bytes:Number(v.bytes)};return}
   if(sql.includes('JOIN storage'))return meta;
   if(sql.includes('solicitar_borrado')){estado='eliminacion_pendiente';return}
   if(sql.includes('preparar_audio'))return {evaluacion_id:ev,audio:meta&&{id,estado}};
   throw Error(sql);
  },
  worker:sql=>{
   if(sql.includes('coalesce'))return null;
   if(sql.includes('confirmar_audio')){estado='confirmado';return}
   if(sql.includes('DELETE FROM')){estado='eliminado';meta=null;return}
   if(sql.includes('to_jsonb(a)'))return {id,ruta:id};
   throw Error(sql);
  }
 });
 const server=createServer(async(req,res)=>{
  try{if(!await storage.handle(req,res,'fixture',req.url))res.writeHead(404).end()}
  catch(e){res.writeHead(e.status||500).end(JSON.stringify({codigo:e.codigo}))}
 });
 t.after(()=>{server.close();storage.cerrar()});
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 const client=crearAudioP({token:'fixture',base:'http://127.0.0.1:'+server.address().port});
 const b=muestraWavP();
 const m=await client.subir(ambito,ev,b);
 assert.equal(m.id,id);
 assert.equal((await client.subir(ambito,ev,b)).id,id);
 await assert.rejects(client.subir(ambito,ev,muestraWavP({frecuencia:660})),{codigo:'CONFLICTO'});
 assert.ok((await client.estado(ambito,ev)).audio.archivo_disponible);
 assert.deepEqual(await (await client.recuperar(ambito,ev)).arrayBuffer(),await b.arrayBuffer());
 await client.borrar(ambito,id);
 assert.equal(storage.existe(ambito,id),false);
 assert.equal((await client.estado(ambito,ev)).audio,null);
});
