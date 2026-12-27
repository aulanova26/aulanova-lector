// Un único cliente SDK en memoria por inicio. El servidor decide roles y alcance.
import {createClient} from '@supabase/supabase-js';
import {sesionS} from '../etapa-s/supabase-s.mjs';
import {prepararEnvio} from '../persistencia-evaluacion.mjs';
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
 return Object.freeze({...base,opciones,guardar,historial,
  async factores(){await needMfa();const d=await unwrap(client.auth.mfa.listFactors());return (d.totp??[]).filter(x=>x.status==='verified').map(x=>({id:x.id,nombre:x.friendly_name??'Autenticador'}))},
  async enrolar(){await needMfa();if(factor)throw Error('Ya hay un enrolamiento temporal.');const d=await unwrap(client.auth.mfa.enroll({factorType:'totp',friendlyName:'Lectovía'}));factor=d.id;return {id:factor,secreto:d.totp.secret}},
  async verificarMfa(factorId,code){await needMfa();if(!id(factorId)||!/^\d{6}$/.test(code))throw Error('Código de seis dígitos requerido.');await unwrap(client.auth.mfa.challengeAndVerify({factorId,code}));factor=null;return base.accesos()},
  async cerrar(){closed=true;const provisional=factor;factor=null;if(provisional)try{await client.auth.mfa.unenroll({factorId:provisional})}catch{}return base.cerrar()}
 });
}
