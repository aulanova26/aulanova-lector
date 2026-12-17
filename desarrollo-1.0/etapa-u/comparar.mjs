import {readFileSync} from 'node:fs';
function leer(path){
 const tablas=new Map();
 for(const line of readFileSync(path,'utf8').trim().split('\n')){
  const [tabla,rls,n,cols]=line.split('|');
  if(!tabla||tablas.has(tabla)||!['t','f'].includes(rls)||!/^\d+$/.test(n))throw Error('Inventario inválido');
  tablas.set(tabla,{rls,politicas:Number(n),cols:JSON.parse(cols)});
 }
 return tablas;
}
const [actual,piloto]=process.argv.slice(2).map(leer);
const faltan=(a,b)=>[...a].filter(k=>!b.has(k));
const campos=t=>new Set(Object.keys(t.cols));
const delta={soloActual:faltan(actual.keys(),piloto),soloPiloto:faltan(piloto.keys(),actual),compartidas:{}};
for(const [nombre,a] of actual){
 const b=piloto.get(nombre);
 if(!b)continue;
 const comunes=[...campos(a)].filter(x=>Object.hasOwn(b.cols,x));
 delta.compartidas[nombre]={
  conservar:faltan(campos(a),campos(b)),incorporar:faltan(campos(b),campos(a)),
  revisar:comunes.filter(k=>JSON.stringify(a.cols[k])!==JSON.stringify(b.cols[k])),
  rls:[a.rls,b.rls],politicas:[a.politicas,b.politicas]
 };
}
console.log(JSON.stringify(delta,null,2));
