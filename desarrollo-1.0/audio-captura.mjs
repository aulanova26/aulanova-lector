// Captura de voz de prueba. No realiza subida ni persistencia.
export function crearCaptura({mediaDevices,Recorder,BlobType=Blob}){
 let stream=null,rec=null,parts=[],generation=0,finish=null,failed=null;
 const tracks=()=>{if(stream){stream.getTracks().forEach(t=>t.stop());stream=null}};
 function cancelar(){generation++;if(finish)finish(null);finish=null;try{if(rec&&rec.state!=='inactive')rec.stop()}catch{}tracks();rec=null;parts=[];failed=null}
 async function iniciar(){
  if(rec||stream)throw Error('Grabación ya iniciada');
  if(!mediaDevices?.getUserMedia||!Recorder)throw Error('Micrófono no disponible en este navegador');
  const g=++generation;
  const st=await mediaDevices.getUserMedia({audio:true});
  if(g!==generation){st.getTracks().forEach(t=>t.stop());throw Error('Captura cancelada')}
  stream=st;parts=[];failed=null;
  try{rec=new Recorder(st);const r=rec;r.ondataavailable=e=>{if(g===generation&&e.data?.size)parts.push(e.data)};
   r.onerror=()=>{if(g===generation){failed=Error('Fallo de grabación');tracks();if(finish)finish(null)}};
   r.start()
  }catch(e){cancelar();throw e}
 }
 async function detener(){
  if(failed){const e=failed;cancelar();throw e}
  if(!rec||rec.state==='inactive'){cancelar();throw Error('No hay grabación activa')}
  const g=generation,r=rec;let blob;
  try{blob=await new Promise((resolve,reject)=>{
    let timeout=setTimeout(()=>reject(Error('No se pudo finalizar el audio')),5000);
    finish=value=>{clearTimeout(timeout);resolve(value)};
    r.onstop=()=>{if(g!==generation){finish?.(null);return}const b=new BlobType(parts,{type:r.mimeType||parts[0]?.type||'application/octet-stream'});finish?.(b)};
    try{r.stop()}catch(e){clearTimeout(timeout);reject(e)}
  });if(g!==generation||!blob||failed||!blob.size||blob.size>20*1024*1024||!/^audio\//.test(blob.type))throw Error('Audio no válido o interrumpido');return blob
  }finally{if(g===generation){finish=null;tracks();rec=null;parts=[];failed=null}}
 }
 return {iniciar,detener,cancelar}
}
