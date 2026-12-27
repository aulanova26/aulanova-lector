import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {sesionY} from './sesion-y.mjs';
import {muestraWavP} from '../audio-cliente-p.mjs';
import {prepararEnvio} from '../persistencia-evaluacion.mjs';
const uid=randomUUID(),school=randomUUID(),student=randomUUID(),course=randomUUID(),period=randomUUID(),instrument=randomUUID(),factor=randomUUID(),audioId=randomUUID();
function fixture(admin=false){
 let mfa=!admin,closed=false,payloads=[],malformed=false,audio=null,confirmBad=false,visible=false,corrupt=false,revokeOnDownload=false;
 const context=()=>({usuario_id:uid,instituciones:[{establecimiento_id:school,rol:admin?'administrador':'docente',requiere_mfa:!mfa}],profesional:false,central:null,central_requiere_mfa:false});
 const ok=data=>({data,error:null});
 const sdk=()=>({auth:{signInWithPassword:async()=>ok({session:{},user:{id:uid}}),getUser:async()=>ok({user:{id:uid}}),signOut:async()=>{closed=true;return ok({})},mfa:{listFactors:async()=>ok({totp:[]}),enroll:async()=>ok({id:factor,totp:{secret:'SYNTHETIC'}}),challengeAndVerify:async({factorId,code})=>{assert.equal(factorId,factor);assert.equal(code,'123456');mfa=true;return ok({})},unenroll:async()=>ok({})}},
 rpc:async(n,p)=>{payloads.push([n,p]);if(n==='lectovia_contextos_v')return ok(context());if(n==='lectovia_guardar_i_y')return ok({id:malformed?randomUUID():p.p_id,estudiante_id:p.p_estudiante,establecimiento_id:p.p_est,pcpm:18,medicion:{errores:1}});if(n==='lectovia_reservar_audio_t'){audio={id:audioId,ambito:p.p_ambito,evaluacion_id:p.p_evaluacion,establecimiento_id:school,ruta:school+'/'+p.p_evaluacion+'/'+audioId+'.wav',formato:'audio/wav',bytes:p.p_bytes,estado:'pendiente'};return ok(audio)}if(n==='lectovia_historial_i_y')return ok({estudiante_id:p.p_estudiante,evaluaciones:[],total:0});throw Error('LLamada inesperada')},
 storage:{from(bucket){assert.equal(bucket,'lectovia-audio-institucional');return {upload:async(path,wav,options)=>{assert.equal(path,audio.ruta);assert.equal(options.upsert,false);assert.equal(wav.size,audio.bytes);return ok({path})},download:async(path,options,fetchOptions)=>{assert.equal(path,audio.ruta);assert.equal(fetchOptions.cache,'no-store');if(revokeOnDownload)visible=false;return ok(corrupt?new Blob([new Uint8Array(audio.bytes)],{type:'audio/wav'}):muestraWavP())}}}},
 functions:{invoke:async(name,{body})=>{assert.equal(name,'lectovia-confirmar-audio-z');assert.equal(body.id,audio.id);assert.equal(body.ambito,audio.ambito);return ok({id:audio.id,evaluacion_id:audio.evaluacion_id,estado:confirmBad?'pendiente':'confirmado',bytes:audio.bytes,sha256:body.sha256})}},
 from(table){assert.equal(table,'audio_institucional_k');let ev=[];const q={select(){return q},eq(k,v){if(k==='estado')assert.equal(v,'confirmado');else if(k==='establecimiento_id')assert.equal(v,school);return q},in(k,v){assert.equal(k,'evaluacion_id');ev=v;return q},limit:async()=>ok(visible&&audio&&ev.includes(audio.evaluacion_id)?[{...audio,estado:'confirmado'}]:[])};return q}});
 const api=sesionY({url:'https://abcdefghijklmnopqrst.supabase.co',clavePublicable:'sb_publishable_fixture'},sdk);
 return {api,ctx:{tipo:'institucional',colegio:school,rol:admin?'administrador':'docente'},payloads,malform:()=>malformed=true,closed:()=>closed,badConfirm:()=>confirmBad=true,showAudio:()=>visible=true,hideAudio:()=>visible=false,corrupt:()=>corrupt=true,revokeOnDownload:()=>revokeOnDownload=true};
}
const op=()=>prepararEnvio('institucional',{colegio:school,estudiante:student,curso:course,periodo:period,instrumento:instrument,fecha:'2027-03-10',ultima:10,marcas:[2],segundos:30,calidad:'Fluida'});
test('Sesión Y requiere MFA real del SDK antes de contexto administrativo',async()=>{
 const f=fixture(true);await f.api.entrar('admin.a@lectovia.invalid','ficticia');assert.equal((await f.api.accesos()).pendientes.length,1);
 await assert.rejects(f.api.guardar(f.ctx,op()));assert.deepEqual(await f.api.factores(),[]);
 assert.equal((await f.api.enrolar()).id,factor);await assert.rejects(f.api.verificarMfa(factor,'12'));
 assert.equal((await f.api.verificarMfa(factor,'123456')).disponibles[0].rol,'administrador');await f.api.cerrar();assert.equal(f.closed(),true);
});
test('Guardar: valida contexto, no envía métricas del cliente y reusa ID',async()=>{
 const f=fixture();await f.api.entrar('docente.a@lectovia.invalid','ficticia');const o=op();
 await assert.rejects(f.api.guardar({...f.ctx,colegio:randomUUID()},o));
 const r=await f.api.guardar(f.ctx,o);assert.equal(r.id,o.solicitud.id);await f.api.guardar(f.ctx,o);
 const calls=f.payloads.filter(([n])=>n==='lectovia_guardar_i_y');assert.equal(calls.length,2);assert.deepEqual(calls[0][1],calls[1][1]);assert.ok(!('pcpm' in calls[0][1]));assert.ok(!('actor' in calls[0][1]));assert.deepEqual(calls[0][1].p_marcas,[2]);
 f.malform();await assert.rejects(f.api.guardar(f.ctx,o),/no verificable/);assert.equal((await f.api.historial(f.ctx,student)).total,0);
 await f.api.cerrar();await assert.rejects(f.api.historial(f.ctx,student));
});


test('Cliente Y/Z: reserva, carga no sobrescribible y confirmación verificable por hash',async()=>{
 const f=fixture();await f.api.entrar('docente.a@lectovia.invalid','ficticia');
 const ev=randomUUID(),wav=muestraWavP(),r=await f.api.reservar(f.ctx,ev,wav);assert.equal(r.estado,'pendiente');assert.equal(r.evaluacion_id,ev);
 await assert.rejects(f.api.subir(f.ctx,{...r,ruta:'no-autorizada.wav'},wav));
 await f.api.subir(f.ctx,r,wav);assert.equal((await f.api.confirmar(f.ctx,r,wav)).estado,'confirmado');
 f.badConfirm();await assert.rejects(f.api.confirmar(f.ctx,r,wav));await f.api.cerrar();await assert.rejects(f.api.confirmar(f.ctx,r,wav));
});

test('Reproducción privada: solo confirmados, descarga por JWT y revalidación después de leer',async()=>{
 const f=fixture();await f.api.entrar('docente.a@lectovia.invalid','ficticia');
 const ev=randomUUID(),wav=muestraWavP();await f.api.reservar(f.ctx,ev,wav);
 assert.equal((await f.api.audiosDisponibles(f.ctx,[ev])).size,0);await assert.rejects(f.api.recuperar(f.ctx,ev));
 f.showAudio();assert.equal((await f.api.audiosDisponibles(f.ctx,[ev])).has(ev),true);
 assert.equal((await f.api.recuperar(f.ctx,ev)).size,wav.size);
 await assert.rejects(f.api.recuperar({...f.ctx,colegio:randomUUID()},ev));
 f.revokeOnDownload();await assert.rejects(f.api.recuperar(f.ctx,ev));
 f.showAudio();f.corrupt();await assert.rejects(f.api.recuperar(f.ctx,ev),/WAV inválido/);
 await f.api.cerrar();await assert.rejects(f.api.recuperar(f.ctx,ev));
});
