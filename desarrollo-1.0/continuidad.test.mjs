import {crearCola,encolar,pendientes,sincronizar,crearTransportePrueba} from './continuidad.mjs';
let n=0;function eq(a,b){if(!Object.is(a,b))throw Error('Esperado '+b+' recibido '+a);n++}
async function bad(f){let x=false;try{await f()}catch{x=true}eq(x,true)}
const q=crearCola(),t=crearTransportePrueba(),d={id:'ev1',actor:'A3',colegio:'A',audio:{size:500}},i=encolar(q,d),opts={actor:'A3',colegio:'A',online:true,autorizar:async()=>true,guardar:t.guardar,subir:t.subir};
eq(pendientes(q,'A3','A').length,1);eq(pendientes(q,'B1','B').length,0);await bad(()=>encolar(q,d));await bad(()=>encolar(q,{...d,id:'ev2',audio:{size:0}}));await bad(()=>sincronizar(i,{...opts,actor:'B1'}));eq(await sincronizar(i,{...opts,online:false}),'pendiente');eq(t.evaluaciones.size,0);
eq(await sincronizar(i,{...opts,guardar:async id=>{await t.guardar(id);throw Error('ACK perdido')}}),'pendiente');eq(t.evaluaciones.size,1);eq(i.confirmada,false);
eq(await sincronizar(i,{...opts,subir:async()=>{throw Error('red')}}),'audio_pendiente');eq(i.confirmada,true);eq(t.evaluaciones.size,1);eq(t.audios.size,0);
eq(await sincronizar(i,{...opts,autorizar:async()=>false}),'bloqueada');eq(t.audios.size,0);
eq(await sincronizar(i,opts),'confirmada');eq(t.evaluaciones.size,1);eq(t.audios.size,1);eq(i.audio,null);eq(pendientes(q,'A3','A').length,0);eq(await sincronizar(i,opts),'confirmada');
const j=encolar(q,{id:'ev2',actor:'A3',colegio:'A'});eq(await sincronizar(j,opts),'confirmada');eq(t.audios.size,1);
const k=encolar(q,{id:'ev3',actor:'A3',colegio:'A',audio:{size:5}});let auth=0;eq(await sincronizar(k,{...opts,autorizar:async()=>++auth===1}),'bloqueada');eq(k.confirmada,true);eq(t.audios.size,1);
const l=encolar(q,{id:'ev4',actor:'A3',colegio:'A'});let resolve;const first=sincronizar(l,{...opts,guardar:()=>new Promise(r=>resolve=r)});await Promise.resolve();eq(await sincronizar(l,opts),'enviando');resolve();eq(await first,'confirmada');
console.log(n+' comprobaciones de continuidad superadas');
