// Un único cliente SDK en memoria por inicio. El servidor decide roles y alcance.
import {createClient} from '@supabase/supabase-js';
import {sesionS} from '../etapa-s/supabase-s.mjs';
import {prepararEnvio} from '../persistencia-evaluacion.mjs';
import {validarWav} from './servicio-audio-z/handler.mjs';
const same=(a,b)=>!!a&&!!b&&a.tipo===b.tipo&&(a.tipo==='institucional'?a.colegio===b.colegio&&a.rol===b.rol:a.tipo==='central'?a.rol===b.rol:true);
const id=x=>typeof x==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(x);
export function sesionY(config, sdk=createClient){
 let client,closed=false, factor=null;
 const base=sesionS({...config,crearCliente:(...a)=>(client=sdk(...a))});
 async function unwrap(p){const {data,error}=await p;if(closed||error)throw Error('La operación no fue confirmada por el servidor.');return data}
 async function authContext(ctx){const p=await base.accesos();if(closed||!p.disponibles.some(x=>same(x,ctx)))throw Error('Perfil no autorizado.');return ctx}
 async function needMfa(){const p=await base.accesos();if(closed||!p.pendientes.length)throw Error('No hay segundo factor pendiente.')}
 async function rows(q){const data=await unwrap(q.limit(200));if(!Array.isArray(data))throw Error('Datos no verificables');return data}
 async function opciones(ctx){
  await authContext(ctx);
  if(ctx.tipo==='central')return {central:true};
  const instrumentos=await rows(client.from('instrumentos_lectores').select('id,nivel,titulo,texto,version').eq('publicado',true).order('titulo'));
  if(ctx.tipo==='profesional')return {instrumentos,estudiantes:await rows(client.from('estudiantes_profesionales').select('id,nombre,nivel_escolar').eq('activo',true).order('nombre'))};
  const [colegios,cursos,estudiantes,matriculas,periodos]=await Promise.all([
   rows(client.from('identidad_establecimientos').select('nombre_visible').eq('establecimiento_id',ctx.colegio)),
   rows(client.from('cursos').select('id,nombre,nivel,anio').eq('establecimiento_id',ctx.colegio).order('nombre')),
   rows(client.from('estudiantes').select('id,nombre').eq('establecimiento_id',ctx.colegio).eq('activo',true).order('nombre')),
   rows(client.from('matriculas').select('curso_id,estudiante_id').eq('establecimiento_id',ctx.colegio).eq('activo',true).is('fecha_retiro',null)),
   rows(client.from('periodos_evaluacion').select('id,nombre,inicio,fin,anio').eq('establecimiento_id',ctx.colegio).order('inicio'))
  ]);
  return {instrumentos,colegio:colegios[0]?.nombre_visible??'Establecimiento autorizado',cursos,estudiantes,matriculas,periodos}
 }
 async function guardar(ctx,op){
  await authContext(ctx);
  if(ctx.tipo==='central'||op.ambito!==ctx.tipo||ctx.tipo==='institucional'&&op.solicitud.colegio!==ctx.colegio)throw Error('Contexto incompatible');
  const {solicitud:s}=prepararEnvio(op.ambito,op.solicitud);
  const p={p_id:s.id,p_estudiante:s.estudiante,p_instrumento:s.instrumento,p_fecha:s.fecha,p_ultima:s.ultima,p_marcas:s.marcas,p_segundos:s.segundos,p_calidad:s.calidad,p_prosodia:s.prosodia,p_notas:s.observaciones};
  if(ctx.tipo==='institucional')Object.assign(p,{p_est:s.colegio,p_curso:s.curso,p_periodo:s.periodo});
  const res=await unwrap(client.rpc(ctx.tipo==='institucional'?'lectovia_guardar_i_y':'lectovia_guardar_p_y',p));
  if(res?.id!==s.id||res.estudiante_id!==s.estudiante||!Number.isFinite(res.pcpm)||!res.medicion||ctx.tipo==='institucional'&&res.establecimiento_id!==ctx.colegio)throw Error('Guardado no verificable; reintente el mismo registro.');
  return res;
 }
 async function historial(ctx,estudiante){
  await authContext(ctx);if(ctx.tipo==='central'||!id(estudiante))throw Error('Ficha no autorizada');
  const p={p_estudiante:estudiante};if(ctx.tipo==='institucional')p.p_est=ctx.colegio;
  const r=await unwrap(client.rpc(ctx.tipo==='institucional'?'lectovia_historial_i_y':'lectovia_historial_p_y',p));
  if(r?.estudiante_id!==estudiante||!Array.isArray(r.evaluaciones))throw Error('Historial no verificable');
  return r;
 }
 const bucket={institucional:'lectovia-audio-institucional',profesional:'lectovia-audio-profesional'};
 function comprobarWav(wav){if(!(wav instanceof Blob)||wav.type!=='audio/wav'||wav.size<46||wav.size>1920044||wav.size%2)throw Error('Muestra WAV inválida.')}
 function comprobarReserva(ctx,r,wav){
  comprobarWav(wav);if(!r||r.ambito!==ctx.tipo||!id(r.id)||!id(r.evaluacion_id)||!Object.hasOwn(bucket,ctx.tipo)||
   !['pendiente','confirmado'].includes(r.estado)||r.formato!=='audio/wav'||r.bytes!==wav.size)throw Error('Reserva no verificable.');
  const owner=ctx.tipo==='institucional'?r.establecimiento_id:r.propietario_id;
  if(!id(owner)||ctx.tipo==='institucional'&&owner!==ctx.colegio||r.ruta!==[owner,r.evaluacion_id,r.id+'.wav'].join('/'))throw Error('Ruta de reserva inválida.');
 }
 async function reservar(ctx,evaluacion,wav){
  await authContext(ctx);comprobarWav(wav);if(!Object.hasOwn(bucket,ctx.tipo)||!id(evaluacion))throw Error('Contexto incompatible.');
  const r=await unwrap(client.rpc('lectovia_reservar_audio_t',{p_ambito:ctx.tipo,p_evaluacion:evaluacion,p_bytes:wav.size}));
  comprobarReserva(ctx,r,wav);if(r.evaluacion_id!==evaluacion)throw Error('Evaluación no verificable.');return r;
 }
 async function subir(ctx,r,wav){
  await authContext(ctx);comprobarReserva(ctx,r,wav);
  if(r.estado!=='pendiente')return;
  await unwrap(client.storage.from(bucket[ctx.tipo]).upload(r.ruta,wav,{contentType:'audio/wav',upsert:false,cacheControl:'0'}));
 }
 async function confirmar(ctx,r,wav){
  await authContext(ctx);comprobarReserva(ctx,r,wav);
  const sha256=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',await wav.arrayBuffer())),b=>b.toString(16).padStart(2,'0')).join('');
  const d=await unwrap(client.functions.invoke('lectovia-confirmar-audio-z',{body:{ambito:ctx.tipo,id:r.id,sha256}}));
  if(d?.id!==r.id||d.evaluacion_id!==r.evaluacion_id||d.estado!=='confirmado'||d.bytes!==wav.size||d.sha256!==sha256)throw Error('Confirmación no verificable.');
  return d;
 }
 // Metadatos solo por RLS y solo confirmados; no se generan enlaces firmados.
 async function metadatosAudio(ctx,evaluaciones){
  await authContext(ctx);
  if(!Object.hasOwn(bucket,ctx.tipo)||!Array.isArray(evaluaciones)||!evaluaciones.every(id))throw Error('Historial de audio inválido.');
  const uniq=[...new Set(evaluaciones)],institucional=ctx.tipo==='institucional',ownerKey=institucional?'establecimiento_id':'propietario_id',table=institucional?'audio_institucional_k':'audio_profesional_k',result=new Map();
  for(let i=0;i<uniq.length;i+=100){
   const batch=uniq.slice(i,i+100);
   let query=client.from(table).select('id,evaluacion_id,'+ownerKey+',ruta,bytes,formato,estado').eq('estado','confirmado').in('evaluacion_id',batch);
   if(institucional)query=query.eq(ownerKey,ctx.colegio);
   const list=await unwrap(query.limit(batch.length));
   if(!Array.isArray(list))throw Error('Metadatos no verificables.');
   for(const row of list){
    const owner=row[ownerKey];
    if(!id(row.id)||!batch.includes(row.evaluacion_id)||!id(owner)||institucional&&owner!==ctx.colegio||row.ruta!==[owner,row.evaluacion_id,row.id+'.wav'].join('/')||
     row.estado!=='confirmado'||row.formato!=='audio/wav'||!Number.isInteger(row.bytes)||row.bytes<46||row.bytes>1920044||row.bytes%2||result.has(row.evaluacion_id))throw Error('Metadatos no verificables.');
    result.set(row.evaluacion_id,{...row,ambito:ctx.tipo});
   }
  }
  return result;
 }
 async function audiosDisponibles(ctx,evaluaciones){return new Set((await metadatosAudio(ctx,evaluaciones)).keys())}
 async function recuperar(ctx,evaluacion){
  const r=(await metadatosAudio(ctx,[evaluacion])).get(evaluacion);
  if(!r)throw Error('Grabación no disponible o acceso revocado.');
  // Sesion S también exige propietario profesional y descarga con JWT, sin caché ni URL firmada.
  const blob=await base.descargar(r);
  if(!validarWav(new Uint8Array(await blob.arrayBuffer()),r.bytes))throw Error('Contenido WAV inválido.');
  // Revalidar después de la descarga: consentimiento o sesión pueden haber cambiado.
  const despues=(await metadatosAudio(ctx,[evaluacion])).get(evaluacion);
  if(closed||!despues||despues.id!==r.id||despues.ruta!==r.ruta||despues.bytes!==r.bytes)throw Error('Grabación no disponible o acceso revocado.');
  return blob;
 }
 return Object.freeze({...base,opciones,guardar,historial,reservar,subir,confirmar,audiosDisponibles,recuperar,
  async factores(){await needMfa();const d=await unwrap(client.auth.mfa.listFactors());return (d.totp??[]).filter(x=>x.status==='verified').map(x=>({id:x.id,nombre:x.friendly_name??'Autenticador'}))},
  async enrolar(){await needMfa();if(factor)throw Error('Ya hay un enrolamiento temporal.');const d=await unwrap(client.auth.mfa.enroll({factorType:'totp',friendlyName:'Lectovía'}));factor=d.id;return {id:factor,secreto:d.totp.secret}},
  async verificarMfa(factorId,code){await needMfa();if(!id(factorId)||!/^\d{6}$/.test(code))throw Error('Código de seis dígitos requerido.');await unwrap(client.auth.mfa.challengeAndVerify({factorId,code}));factor=null;return base.accesos()},
  async cerrar(){closed=true;const provisional=factor;factor=null;if(provisional)try{await client.auth.mfa.unenroll({factorId:provisional})}catch{}return base.cerrar()}
 });
}

