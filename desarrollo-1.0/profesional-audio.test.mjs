import assert from 'node:assert/strict';
import {crearProfesional,entrarProfesional,altaProfesional,textosProfesional,evaluarProfesional,historialProfesional} from './profesional-dominio.mjs';
import {crearAudioProfesional} from './profesional-audio.mjs';
let n=0;const eq=(x,y)=>{assert.deepEqual(x,y);n++};const bad=f=>{assert.throws(f);n++};
const a=crearProfesional();entrarProfesional(a,'P1');const e=altaProfesional(a,{nombre:'Estudiante ficticio A',nivel:4}),t=textosProfesional(a,e.id,4)[0];
const d={fecha:'2027-03-15',nivelTexto:4,texto:t.codigo,version:t.version,ultima:40,marcas:[4],segundos:60,calidad:'Unidades cortas',prosodia:null,observaciones:'Prueba'};
const r=evaluarProfesional(a,e.id,d),r2=evaluarProfesional(a,e.id,d);const audio=crearAudioProfesional({limite:10}),blob={size:6,type:'audio/webm'};
eq(audio.obtener(a,e.id,r.id),null);bad(()=>audio.guardar(a,e.id,r.id,blob,false));bad(()=>audio.guardar(a,e.id,r.id,{size:0,type:'audio/webm'},true));bad(()=>audio.guardar(a,e.id,r.id,{size:6,type:'video/mp4'},true));bad(()=>audio.guardar(a,e.id,'no-existe',blob,true));
audio.guardar(a,e.id,r.id,blob,true);eq(audio.obtener(a,e.id,r.id),blob);bad(()=>audio.guardar(a,e.id,r.id,blob,true));bad(()=>audio.guardar(a,e.id,r2.id,blob,true));entrarProfesional(a,'P2');bad(()=>audio.obtener(a,e.id,r.id));bad(()=>audio.eliminar(a,e.id,r.id));entrarProfesional(a,'P1');eq(audio.eliminar(a,e.id,r.id),true);eq(audio.obtener(a,e.id,r.id),null);eq(historialProfesional(a,e.id).length,2);audio.guardar(a,e.id,r2.id,blob,true);eq(audio.obtener(a,e.id,r2.id),blob);console.log(n+' comprobaciones de autorización y límites de audio profesional');
