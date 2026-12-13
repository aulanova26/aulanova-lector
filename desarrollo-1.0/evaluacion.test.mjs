import {calcularMetricas, validarProsodia} from './evaluacion.mjs';
let count = 0;
function equal(a,b){if(!Object.is(a,b))throw Error('Esperado '+b+', recibido '+a);count++;}
function rejects(fn){let threw=false;try{fn();}catch{threw=true;}equal(threw,true);}
equal(calcularMetricas({palabras:80,errores:5,segundos:60}).pcpm,75);
equal(calcularMetricas({palabras:80,errores:5,segundos:60}).precision,93.8);
equal(calcularMetricas({palabras:40,errores:2,segundos:30}).pcpm,76);
equal(calcularMetricas({palabras:0,errores:0,segundos:60}).precision,null);
equal(calcularMetricas({palabras:0,errores:0,segundos:60}).pcpm,0);
equal(calcularMetricas({palabras:8,errores:3,segundos:30}).pcpm,10);
equal(calcularMetricas({palabras:10,errores:10,segundos:10}).precision,0);
rejects(()=>calcularMetricas({palabras:10,errores:11,segundos:60}));
rejects(()=>calcularMetricas({palabras:10,errores:-1,segundos:60}));
rejects(()=>calcularMetricas({palabras:1.5,errores:0,segundos:60}));
rejects(()=>calcularMetricas({palabras:10,errores:0,segundos:0}));
rejects(()=>calcularMetricas({palabras:10,errores:0,segundos:Infinity}));
rejects(()=>calcularMetricas({palabras:10,errores:0,segundos:61}));
equal(validarProsodia(null),null);
equal(validarProsodia({ritmo:2}).ritmo,2);
equal(validarProsodia({ritmo:2}).pausas,null);
rejects(()=>validarProsodia({ritmo:4}));
rejects(()=>validarProsodia({ritmo:'2'}));
rejects(()=>validarProsodia({desconocido:2}));
rejects(()=>validarProsodia([]));
console.log(count+' pruebas superadas');
