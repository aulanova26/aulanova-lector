import {readFileSync} from 'node:fs';
const html=readFileSync(new URL('./evaluador-prototipo.html',import.meta.url),'utf8');
const script=html.match(/<script>([\s\S]*?)<\/script>/)[1];
const nodes={};
class Element{
 constructor(tag='div'){this.tag=tag;this.children=[];this.style={};this.value='';this.textContent='';this.disabled=false;}
 set id(v){nodes[v]=this;}
 append(...xs){this.children.push(...xs)}
 replaceChildren(...xs){this.children=xs;if(this.tag==='select')this.value=xs[0]?.value||'';}
 setAttribute(k,v){this[k]=v}
 get options(){return this.children}
 get selectedIndex(){return this.children.findIndex(x=>x.value===this.value)}
}
for(const id of [...html.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1]))nodes[id]=new Element(['actor','course','student','period','quality'].includes(id)?'select':'div');
nodes.period.value='marzo';
const document={getElementById:id=>{if(!nodes[id])throw Error('ID missing: '+id);return nodes[id]},createElement:tag=>new Element(tag)};
let time=1000,callback=null,prints=0;
const performance={now:()=>time};
const interval=f=>{callback=f;return 1},clear=()=>{callback=null};
const checks=`
let n=0;function eq(a,b){if(!Object.is(a,b))throw Error('Esperado '+b+' recibido '+a);n++}
eq($('course').children.length,1);eq($('student').children.length,2);eq($('title').textContent,'El pequeño huerto');
eq($('save').disabled,true);$('start').onclick();eq(phase,'running');eq($('course').disabled,true);eq($('start').disabled,true);
$('words').children[19].onclick();$('modeError').onclick();$('words').children[1].onclick();$('words').children[2].onclick();$('words').children[20].onclick();eq(marks.size,2);
advance(30000);$('stop').onclick();eq(seconds,30);eq(phase,'stopped');eq($('save').disabled,true);
$('quality').value='Fluida';$('quality').onchange();$('p-ritmo').value='2';eq($('save').disabled,false);eq($('pcpm').textContent,'36');eq($('precision').textContent,'90 %');
$('save').onclick();eq(work.registros.length,1);eq(phase,'saved');$('save').onclick();eq(work.registros.length,1);eq($('showReport').disabled,false);
$('showReport').onclick();eq($('report').children.length>1,true);$('report').children.at(-1).onclick();eq(printCount(),1);
$('reset').onclick();eq(phase,'ready');eq($('actor').disabled,false);eq($('history').children.length,1);
$('actor').value='A4';$('actor').onchange();eq($('course').children.length,2);eq($('showReport').disabled,true);$('showReport').onclick();eq($('status').className,'error');
$('course').value='A5';$('course').onchange();eq($('title').textContent,'El camino del agua');eq($('student').children.length,1);
$('start').onclick();advance(61000);eq(phase,'stopped');eq(seconds,60);$('noReader').onclick();eq(last,0);eq($('quality').value,'No lector');$('save').onclick();eq(work.registros.length,2);eq(work.registros[1].metricas.precision,null);
$('reset').onclick();$('actor').value='B1';$('actor').onchange();eq($('course').value,'B4');eq($('student').children.length,1);eq($('history').children[0].textContent,'Aún no hay evaluaciones de sesión.');
return n;
`;
const count=new Function('document','performance','setInterval','clearInterval','confirm','window','advance','printCount',script+'\n'+checks)(document,performance,interval,clear,()=>true,{print:()=>prints++},ms=>{time+=ms;if(callback)callback()},()=>prints);
console.log(count+' comprobaciones de interfaz evaluador (DOM simulado) superadas');
