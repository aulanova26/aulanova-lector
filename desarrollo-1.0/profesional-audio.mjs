// Audio exclusivamente temporal, asociado a una evaluación propia. Sin subida ni persistencia.
import {historialProfesional} from './profesional-dominio.mjs';
export function crearAudioProfesional({limite=50*1024*1024}={}){
 const clips=new Map();
 function clave(a,estudiante,id){if(!historialProfesional(a,estudiante).some(r=>r.id===id))throw Error('Audio no autorizado');return a.sesion+':'+id}
 function validar(blob,consentimiento){if(consentimiento!==true||!blob||!Number.isSafeInteger(blob.size)||blob.size<=0||blob.size>20*1024*1024||!/^audio\//.test(blob.type))throw Error('Grabación de prueba inválida');if([...clips.values()].reduce((s,x)=>s+x.size,0)+blob.size>limite)throw Error('Límite temporal de audio alcanzado')}
 return {validar,guardar(a,estudiante,id,blob,consentimiento){const k=clave(a,estudiante,id);if(clips.has(k))throw Error('Audio ya asociado');validar(blob,consentimiento);clips.set(k,blob)},obtener(a,estudiante,id){return clips.get(clave(a,estudiante,id))||null},eliminar(a,estudiante,id){return clips.delete(clave(a,estudiante,id))}};
}
