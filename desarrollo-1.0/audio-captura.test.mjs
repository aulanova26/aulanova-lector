import {crearCaptura} from './audio-captura.mjs';
let n=0;function eq(a,b){if(!Object.is(a,b))throw Error('Esperado '+b+' recibido '+a);n++}
async function bad(f){let x=false;try{await f()}catch{x=true}eq(x,true)}
let stops=0;const stream={getTracks:()=>[{stop:()=>stops++}]};const mediaDevices={getUserMedia:async()=>stream};
class MockBlob{constructor(parts,{type}){this.size=parts.reduce((a,p)=>a+p.size,0);this.type=type}}
class Rec{constructor(){this.state='inactive';this.mimeType='audio/webm'}start(){this.state='recording'}stop(){this.state='inactive';this.ondataavailable?.({data:{size:12,type:'audio/webm'}});this.onstop?.()}}
const c=crearCaptura({mediaDevices,Recorder:Rec,BlobType:MockBlob});await c.iniciar();await bad(()=>c.iniciar());const b=await c.detener();eq(b.size,12);eq(b.type,'audio/webm');eq(stops,1);await bad(()=>c.detener());await c.iniciar();c.cancelar();eq(stops,2);
const denied=crearCaptura({mediaDevices:{getUserMedia:async()=>{throw Error('denegado')}},Recorder:Rec,BlobType:MockBlob});await bad(()=>denied.iniciar());
const unsupported=crearCaptura({mediaDevices:null,Recorder:Rec,BlobType:MockBlob});await bad(()=>unsupported.iniciar());
let resolve;const delayed=crearCaptura({mediaDevices:{getUserMedia:()=>new Promise(r=>resolve=r)},Recorder:Rec,BlobType:MockBlob});const started=delayed.iniciar();delayed.cancelar();resolve(stream);await bad(()=>started);eq(stops,3);
class Empty extends Rec{stop(){this.state='inactive';this.onstop?.()}}
const empty=crearCaptura({mediaDevices,Recorder:Empty,BlobType:MockBlob});await empty.iniciar();await bad(()=>empty.detener());eq(stops,4);
console.log(n+' comprobaciones de captura con micrófono simulado superadas');
