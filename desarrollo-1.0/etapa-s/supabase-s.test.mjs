import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {sesionS} from './supabase-s.mjs';
import {muestraWavP} from '../audio-cliente-p.mjs';
const id=randomUUID(),ev=randomUUID(),org=randomUUID(),voice=muestraWavP();
function fixture(ambito='profesional'){
 const key=randomUUID(),ruta=[ambito==='profesional'?id:org,ev,key].join('/')+'.wav';
 const r={id:key,ambito,ruta,propietario_id:id,establecimiento_id:org,evaluacion_id:ev,estado:'pendiente',bytes:voice.size,formato:voice.type};
 const calls=[];
 const options={url:'https://abcdefghijklmnopqrst.supabase.co',clavePublicable:'sb_publishable_fixture',
 async fetch(url,init){
  const path=new URL(url).pathname;
  if(path==='/rest/v1/rpc/lectovia_contextos_v'){
   assert.deepEqual(JSON.parse(init.body),{});
   return Response.json(options.perfiles);
  }
  if(path==='/auth/v1/token')return Response.json({user:{id},access_token:'fake',refresh_token:'fixture',expires_in:3600,token_type:'bearer'});
  if(path==='/auth/v1/user')return Response.json({id:options.revoked?org:id});
  if(path==='/auth/v1/logout')return new Response(null,{status:204});
  if(path==='/rest/v1/rpc/lectovia_reservar_audio_t'){
   if(new Headers(init.headers).get('authorization')!=='Bearer fake')return Response.json({},{status:403});
   assert.deepEqual(JSON.parse(init.body),{p_ambito:ambito,p_evaluacion:ev,p_bytes:voice.size});
   return Response.json(options.bad?{...r,evaluacion_id:org}:r);
  }
  calls.push(path);
  assert.equal(new Headers(init.headers).get('authorization'),'Bearer fake');
  if(options.deny)return Response.json({message:'Denied'},{status:403});
  if(init.method==='POST'){
   assert.equal(path,'/storage/v1/object/lectovia-audio-'+ambito+'/'+ruta);
   assert.equal(new Headers(init.headers).get('x-upsert'),'false');
   return Response.json({Key:ruta});
  }
  assert.equal(path,'/storage/v1/object/lectovia-audio-'+ambito+'/'+ruta);
  return new Response(voice);
 }};
 return {client:sesionS(options),options,r,calls};
}
for(const a of ['profesional','institucional'])test(a,async()=>{
 const {client,r,calls}=fixture(a);
 await assert.rejects(client.subir(r,voice));
 assert.equal(await client.entrar('fixture@example.invalid','fixture'),id);
 const reserva=await client.reservar(a,ev,voice);
 assert.deepEqual(reserva,r);
 assert.equal((await client.subir(reserva,voice)).requiereConfirmacion,true);
 await assert.rejects(client.descargar(r));
 const b=await client.descargar({...r,estado:'confirmado'});
 assert.deepEqual(await b.arrayBuffer(),await voice.arrayBuffer());
 await client.cerrar();
 await assert.rejects(client.subir(r,voice));
 assert.equal(calls.length,2);
});
test('Cambio de identidad y ruta ajena',async()=>{
 const {client,r,calls,options}=fixture();
 await client.entrar('fixture@example.invalid','fixture');
 await assert.rejects(client.subir({...r,ruta:'otro.wav'},voice));
 await assert.rejects(client.subir({...r,propietario_id:org,ruta:r.ruta.replace(id,org)},voice));
 options.revoked=true;
 await assert.rejects(client.subir(r,voice));
 assert.equal(calls.length,0);
});
test('Denegación de Storage',async()=>{
 const {client,r,options}=fixture();
 await client.entrar('fixture@example.invalid','fixture');
 options.deny=true;
 await assert.rejects(client.subir(r,voice),/no confirmada/);
});
test('Reserva recibida para otra evaluación bloqueada antes de subir',async()=>{
 const {client,options,calls}=fixture();
 await client.entrar('fixture@example.invalid','fixture');
 options.bad=true;
 await assert.rejects(client.reservar('profesional',ev,voice),/Reserva no confirmada/);
 assert.equal(calls.length,0);
 await client.cerrar();
});
test('Perfiles devueltos por el servidor, sin acceso administrativo antes de MFA',async()=>{
 const {client,options}=fixture();
 await assert.rejects(client.accesos());
 await client.entrar('fixture@example.invalid','fixture');
 options.perfiles={usuario_id:id,instituciones:[{establecimiento_id:org,rol:'administrador',requiere_mfa:true}],profesional:true,central:null,central_requiere_mfa:true};
 const p=await client.accesos();
 assert.deepEqual(p.disponibles,[{tipo:'profesional'}]);
 assert.equal(p.pendientes.length,2);
 options.perfiles.instituciones[0]={establecimiento_id:org,rol:'docente',requiere_mfa:false};
 assert.equal((await client.accesos()).disponibles[0].rol,'docente');
 options.perfiles.usuario_id=org;
 await assert.rejects(client.accesos(),/verificables/);
 await client.cerrar();
 await assert.rejects(client.accesos());
});
test('Sin asignación activa no hay panel y un rol desconocido falla',async()=>{
 const {client,options}=fixture();
 await client.entrar('fixture@example.invalid','fixture');
 options.perfiles={usuario_id:id,instituciones:[],profesional:false,central:null,central_requiere_mfa:false};
 assert.deepEqual((await client.accesos()).disponibles,[]);
 options.perfiles.instituciones.push({establecimiento_id:org,rol:'desconocido',requiere_mfa:false});
 await assert.rejects(client.accesos(),/Perfil/);
 await client.cerrar();
});
