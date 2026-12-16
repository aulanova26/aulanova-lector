// P: cliente de archivo de audio y muestra sintética. No captura voces reales en el piloto.
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function ruta(ambito,id){if(!['institucional','profesional'].includes(ambito)||typeof id!=='string'||!uuid.test(id))throw Error('Evaluación inválida');return '/api/audio/'+ambito+'/'+id.toLowerCase()}
export function muestraWavP({frecuencia=440,segundos=.35}={}){
 if(!Number.isFinite(frecuencia)||frecuencia<100||frecuencia>2000||!Number.isFinite(segundos)||segundos<=0||segundos>60)throw Error('Muestra inválida');
 const n=Math.round(16000*segundos);if(n<1)throw Error("Muestra inválida");
 const buf=new ArrayBuffer(44+n*2),v=new DataView(buf);
 const ascii=(o,s)=>{for(let i=0;i<s.length;i++)v.setUint8(o+i,s.charCodeAt(i))};
 ascii(0,'RIFF');v.setUint32(4,buf.byteLength-8,true);ascii(8,'WAVEfmt ');v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,1,true);v.setUint32(24,16000,true);v.setUint32(28,32000,true);v.setUint16(32,2,true);v.setUint16(34,16,true);ascii(36,'data');v.setUint32(40,n*2,true);
 for(let i=0;i<n;i++)v.setInt16(44+2*i,Math.round(3200*Math.sin(2*Math.PI*frecuencia*i/16000)*Math.min(1,i/160,(n-1-i)/160)),true);
 return new Blob([buf],{type:'audio/wav'});
}
export function crearAudioP({base='',token,fetcher=globalThis.fetch}){
 if(typeof token!=='string'||!token)throw Error('Sesión requerida');
 async function call(path,method='GET',blob=null,asBlob=false){
  let r;try{r=await fetcher(base+path,{method,headers:{Authorization:'Bearer '+token,...(blob?{'Content-Type':'audio/wav'}:{})},...(blob?{body:blob}:{}),cache:'no-store'})}
  catch{throw Object.assign(Error('Audio no confirmado. Consulta el estado o reintenta con el mismo archivo.'),{codigo:'RED'})}
  if(!r.ok){let d;try{d=await r.json()}catch{}throw Object.assign(Error(d?.mensaje??'Grabación no disponible.'),{codigo:d?.codigo??'SERVIDOR'})}
  if(asBlob){const b=await r.blob();if(b.type!=='audio/wav'||b.size<46)throw Error('Audio no verificable');return b}
  return r.json();
 }
 return Object.freeze({
  estado:(a,id)=>call(ruta(a,id)+'/estado'),
  subir:async(a,id,b)=>{if(!(b instanceof Blob)||b.type!=='audio/wav'||b.size<46||b.size>1920044)throw Error('Archivo WAV inválido');const r=await call(ruta(a,id),'POST',b);if(r.evaluacion_id!==id.toLowerCase()||r.estado!=='confirmado'||r.bytes!==b.size)throw Error('Confirmación de audio no verificable');return r},
  recuperar:(a,id)=>call(ruta(a,id),'GET',null,true),
  borrar:async(a,id)=>{const r=await call(ruta(a,id)+'/borrar','DELETE');if(r.id!==id.toLowerCase()||r.estado!=='eliminado')throw Error('Borrado no confirmado');return r}
 });
}
