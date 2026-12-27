// Función independiente del runtime, comprobable con Node y desplegable en Deno.
const MAX=1920044, UUID=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
const buckets=Object.freeze({institucional:'lectovia-audio-institucional',profesional:'lectovia-audio-profesional'});
export function validarWav(b,expected){
 if(!(b instanceof Uint8Array)||b.length!==expected||b.length<46||b.length>MAX||b.length%2)return false;
 const v=new DataView(b.buffer,b.byteOffset,b.byteLength);
 const tag=(o,s)=>[...s].every((c,i)=>b[o+i]===c.charCodeAt(0));
 return tag(0,'RIFF')&&v.getUint32(4,true)===b.length-8&&tag(8,'WAVEfmt ')&&v.getUint32(16,true)===16&&
 v.getUint16(20,true)===1&&v.getUint16(22,true)===1&&v.getUint32(24,true)===16000&&v.getUint32(28,true)===32000&&
 v.getUint16(32,true)===2&&v.getUint16(34,true)===16&&tag(36,'data')&&v.getUint32(40,true)===b.length-44;
}
function parseClaims(token){
 const p=token.split('.');
 if(p.length!==3||!p.every(x=>/^[A-Za-z0-9_-]+$/.test(x)))throw Error('JWT inválido');
 const s=p[1].replace(/-/g,'+').replace(/_/g,'/');
 return JSON.parse(atob(s+'='.repeat((4-s.length%4)%4)));
}
// Limitar tamaño incluso si Storage anuncia Content-Length incorrecto.
async function bounded(response,max){
 const reader=response.body?.getReader();
 if(!reader)throw Error('Cuerpo ausente');
 let n=0;const chunks=[];
 try{while(true){const {done,value}=await reader.read();if(done)break;n+=value.byteLength;if(n>max){await reader.cancel();throw Error('Tamaño excedido')}chunks.push(value)}}
 finally{reader.releaseLock()}
 const out=new Uint8Array(n);let i=0;for(const x of chunks){out.set(x,i);i+=x.byteLength}return out;
}
export function createHandler({verifyUser,lookup,download,confirm}){
 return async function handler(req){
  const headers={'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff',
   'Access-Control-Allow-Origin':'*','Access-Control-Allow-Methods':'POST, OPTIONS','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info'};
  const reply=(status,body)=>new Response(JSON.stringify(body),{status,headers});
  if(req.method==='OPTIONS')return new Response(null,{status:204,headers});
  if(req.method!=='POST')return reply(405,{codigo:'METODO'});
  try{
   const token=req.headers.get('authorization')?.match(/^Bearer ([A-Za-z0-9_.-]+)$/i)?.[1];
   if(!token||token.length>16384)return reply(401,{codigo:'SESION'});
   let c;try{c=parseClaims(token)}catch{return reply(401,{codigo:'SESION'})}
   if(c.role!=='authenticated'||!['aal1','aal2'].includes(c.aal)||!UUID.test(c.sub??'')||!UUID.test(c.session_id??'')||!Number.isFinite(c.exp)||c.exp<=Date.now()/1000)return reply(401,{codigo:'SESION'});
   // No confiar en claims hasta que Auth valide el JWT completo.
   const user=await verifyUser(token);
   if(!user||user.id!==c.sub||user.is_anonymous===true)return reply(401,{codigo:'SESION'});
   let body;try{body=JSON.parse(new TextDecoder().decode(await bounded(req,4096)))}catch{return reply(400,{codigo:'SOLICITUD'})}
   if(!body||!Object.hasOwn(buckets,body.ambito)||typeof body.id!=='string'||!UUID.test(body.id)||typeof body.sha256!=='string'||!/^([0-9a-f]{64})$/.test(body.sha256))return reply(400,{codigo:'SOLICITUD'});
   const id=body.id.toLowerCase(), params={p_ambito:body.ambito,p_id:id,p_actor:c.sub,p_sesion:c.session_id,p_aal:c.aal,p_bytes:null};
   const row=await lookup(params);
   if(!row)return reply(403,{codigo:'SIN_ACCESO'});
   const path=typeof row.ruta==='string'?row.ruta.split('/'):[];
   if(row.id!==id||!UUID.test(row.evaluacion_id??'')||path.length!==3||!UUID.test(path[0])||path[1]!==row.evaluacion_id||path[2]!==id+'.wav'||
      !['pendiente','confirmado'].includes(row.estado)||!Number.isInteger(row.bytes)||row.bytes<46||row.bytes>MAX||row.bytes%2)return reply(409,{codigo:'RESERVA_INVALIDA'});
   const response=await download(buckets[body.ambito],row.ruta);
   if(!response?.ok)return reply(409,{codigo:'ARCHIVO_NO_DISPONIBLE'});
   let bytes;try{bytes=await bounded(response,row.bytes)}catch{return reply(422,{codigo:'WAV_INVALIDO'})}
   if(!validarWav(bytes,row.bytes))return reply(422,{codigo:'WAV_INVALIDO'});
   const sha256=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
   if(sha256!==body.sha256)return reply(409,{codigo:'CONTENIDO_DIFERENTE'});
   // El puente vuelve a comprobar sesión, dueño, reserva, consentimiento y catálogo bajo bloqueo.
   const done=await confirm({...params,p_bytes:bytes.byteLength});
   if(!done||done.id!==id||done.evaluacion_id!==row.evaluacion_id||done.estado!=='confirmado'||done.bytes!==bytes.byteLength)
    return reply(409,{codigo:'NO_CONFIRMADO'});
   return reply(200,{id,evaluacion_id:done.evaluacion_id,estado:'confirmado',bytes:done.bytes,sha256});
  }catch{return reply(503,{codigo:'NO_CONFIRMADO'})}
 };
}
