// La fuente se inyecta. El piloto solo usa un oscilador, nunca el micrófono físico.
import {crearCaptura} from './audio-captura.mjs';

export async function convertirWav(blob){
 const decoder=new OfflineAudioContext(1,1,16000);
 const audio=await decoder.decodeAudioData(await blob.arrayBuffer());
 const n=audio.length;
 if(!n||n>960000||audio.sampleRate!==16000)throw Error('Se requiere una grabación de hasta 60 segundos.');
 const buf=new ArrayBuffer(44+2*n),v=new DataView(buf);
 for(const [offset,s] of [[0,'RIFF'],[8,'WAVEfmt '],[36,'data']])
  for(let i=0;i<s.length;i++)v.setUint8(offset+i,s.charCodeAt(i));
 for(const [offset,value] of [[4,36+n*2],[16,16],[24,16000],[28,32000],[40,n*2]])v.setUint32(offset,value,true);
 for(const [offset,value] of [[20,1],[22,1],[32,2],[34,16]])v.setUint16(offset,value,true);
 const mono=new Float32Array(n);
 for(let c=0;c<audio.numberOfChannels;c++){
  const channel=audio.getChannelData(c);
  for(let i=0;i<n;i++)mono[i]+=channel[i]/audio.numberOfChannels;
 }
 for(let i=0;i<n;i++)v.setInt16(44+2*i,Math.round(Math.max(-1,Math.min(1,mono[i]))*32767),true);
 return new Blob([buf],{type:'audio/wav'});
}

export function grabadorWav(mediaDevices){
 const captura=crearCaptura({mediaDevices,Recorder:globalThis.MediaRecorder});
 return {...captura,detener:async()=>convertirWav(await captura.detener())};
}

export async function probarGrabador(signal){
 if(!globalThis.MediaRecorder||!globalThis.AudioContext||!globalThis.OfflineAudioContext)
  throw Error('Este navegador no admite la prueba de grabación.');
 const ctx=new AudioContext();
 const salida=ctx.createMediaStreamDestination(),tono=ctx.createOscillator(),gain=ctx.createGain();
 gain.gain.value=.08;
 tono.connect(gain).connect(salida);
 const rec=grabadorWav({getUserMedia:async()=>salida.stream});
 const cancelar=()=>rec.cancelar();
 signal.addEventListener('abort',cancelar);
 try{
  signal.throwIfAborted();
  await Promise.race([ctx.resume(),new Promise((_,reject)=>setTimeout(()=>reject(Error('Vuelve a pulsar Probar grabador.')),2500))]);
  signal.throwIfAborted();
  tono.start();
  await rec.iniciar();
  await new Promise(resolve=>setTimeout(resolve,1200));
  signal.throwIfAborted();
  const wav=await rec.detener();
  signal.throwIfAborted();
  return wav;
 }finally{
  signal.removeEventListener('abort',cancelar);
  rec.cancelar();
  salida.stream.getTracks().forEach(t=>t.stop());
  await ctx.close();
 }
}
