// N: transporte de evaluación reutilizable; sin credenciales, sin escritura local ni métricas inventadas.
import {calcularMetricas,validarProsodia} from './evaluacion.mjs';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const ambitos=['institucional','profesional'];
const cualidades=['No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida'];
function id(x){if(typeof x!=='string'||!uuid.test(x))throw Error('Identificador inválido');return x.toLowerCase()}
function fecha(x){if(typeof x!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(x)||!Number.isFinite(Date.parse(x+'T00:00:00Z'))||new Date(x+'T00:00:00Z').toISOString().slice(0,10)!==x)throw Error('Fecha inválida');return x}
export function prepararEnvio(ambito,d,crearId=()=>globalThis.crypto.randomUUID()){
 if(!ambitos.includes(ambito))throw Error('Ámbito inválido');
 if(!Array.isArray(d.marcas)||new Set(d.marcas).size!==d.marcas.length||d.marcas.some(m=>!Number.isSafeInteger(m)||m<1||m>d.ultima))throw Error('Marcas inválidas');
 calcularMetricas({palabras:d.ultima,errores:d.marcas.length,segundos:d.segundos});
 if(!cualidades.includes(d.calidad)||(d.ultima===0)!==(d.calidad==='No lector'))throw Error('Calidad incompatible');
 const notas=d.observaciones??'';if(typeof notas!=='string'||notas.length>1000)throw Error('Observaciones inválidas');
 const prosodia=validarProsodia(d.prosodia??null);
 const solicitud={id:id(d.id??crearId()),estudiante:id(d.estudiante),instrumento:id(d.instrumento),fecha:fecha(d.fecha),ultima:d.ultima,marcas:Object.freeze([...d.marcas].sort((a,b)=>a-b)),segundos:d.segundos,calidad:d.calidad,prosodia,observaciones:notas.trim()};
 if(ambito==='institucional')Object.assign(solicitud,{colegio:id(d.colegio),curso:id(d.curso),periodo:id(d.periodo)});
 return Object.freeze({ambito,solicitud:Object.freeze(solicitud)});
}
export class ErrorPersistencia extends Error{constructor(codigo,mensaje){super(mensaje);this.name='ErrorPersistencia';this.codigo=codigo}}
export function crearPersistencia({base='',token,fetcher=globalThis.fetch}){
 if(typeof token!=='string'||!token)throw Error('Sesión no disponible');
 async function enviar(path,method='GET',payload){
  let r;try{r=await fetcher(base+path,{method,headers:{Authorization:'Bearer '+token,Accept:'application/json',...(payload?{'Content-Type':'application/json'}:{})},...(payload?{body:JSON.stringify(payload)}:{}),cache:'no-store'})}
  catch{throw new ErrorPersistencia('RED','No se pudo confirmar. Reintenta la misma evaluación.')}
  let body;try{body=await r.json()}catch{throw new ErrorPersistencia('RESPUESTA','Respuesta no verificable. Reintenta la misma evaluación.')}
  if(!r.ok)throw new ErrorPersistencia(body?.codigo??'SERVIDOR',body?.mensaje??'No se pudo guardar.');
  return body;
 }
 return Object.freeze({
  async guardar(op){const {ambito,solicitud}=op;if(!ambitos.includes(ambito))throw Error('Ámbito inválido');const r=await enviar('/api/evaluaciones/'+ambito,'POST',solicitud);if(r?.id!==solicitud.id||!Number.isFinite(r.pcpm)||!r.medicion)throw new ErrorPersistencia('RESPUESTA','Guardado no verificable. Reintenta la misma evaluación.');return r},
  async consultar(ambito,identificador){if(!ambitos.includes(ambito))throw Error('Ámbito inválido');const r=await enviar('/api/evaluaciones/'+ambito+'/'+id(identificador));if(r?.id!==identificador.toLowerCase())throw new ErrorPersistencia('RESPUESTA','Evaluación no verificable.');return r}
 });
}
