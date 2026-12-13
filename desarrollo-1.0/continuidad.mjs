// Cola temporal en memoria. Transporte simulado; no guarda datos en disco.
export function crearCola(){return {items:[]}}
export function encolar(q,d){
 if(!d||typeof d.id!=='string'||!d.id||typeof d.actor!=='string'||!d.actor||typeof d.colegio!=='string'||!d.colegio)throw Error('Identificador de operación inválido');
 if(q.items.some(x=>x.id===d.id))throw Error('Operación ya registrada');
 if(d.audio&&(!Number.isSafeInteger(d.audio.size)||d.audio.size<=0||d.audio.size>20*1024*1024))throw Error('Audio inválido');
 const item={id:d.id,actor:d.actor,colegio:d.colegio,audio:d.audio||null,estado:'pendiente',confirmada:false,audioConfirmado:false,error:null};
 q.items.push(item);return item;
}
export function pendientes(q,actor,colegio){return q.items.filter(x=>x.actor===actor&&x.colegio===colegio&&x.estado!=='confirmada')}
export async function sincronizar(item,{actor,colegio,online,autorizar,guardar,subir}){
 if(item.actor!==actor||item.colegio!==colegio)throw Error('Operación de otra sesión');
 if(item.estado==='confirmada'||item.estado==='enviando')return item.estado;
 if(!online){item.estado='pendiente';item.error='Sin conexión';return item.estado}
 item.estado='enviando';item.error=null;
 try{
  if(!await autorizar(item)){item.estado='bloqueada';item.error='Acceso o autorización no vigente';return item.estado}
  if(!item.confirmada){await guardar(item.id);item.confirmada=true}
  if(item.audio&&!item.audioConfirmado){if(!await autorizar(item)){item.estado='bloqueada';item.error='Autorización no vigente';return item.estado}await subir(item.id,item.audio);item.audioConfirmado=true}
  item.audio=null;item.estado='confirmada';return item.estado
 }catch(e){item.estado=item.confirmada?'audio_pendiente':'pendiente';item.error='Interrupción; reintentar con el mismo ID';return item.estado}
}
export function crearTransportePrueba(){const evaluaciones=new Set(),audios=new Set();return {evaluaciones,audios,guardar:async id=>{evaluaciones.add(id)},subir:async id=>{if(!evaluaciones.has(id))throw Error('Evaluación no confirmada');audios.add(id)}}}
