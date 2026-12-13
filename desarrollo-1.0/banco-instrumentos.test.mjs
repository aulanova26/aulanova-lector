import {BANCO,instrumentosNivel,instrumentoCodigo} from './banco-instrumentos-2027.mjs';
import {crearAplicacionBanco,instrumentosCurso,guardarBanco} from './banco-evaluacion.mjs';
import {entrar,historialIntegrado,estadoLicenciaIntegrado} from './app-dominio.mjs';
let n=0;function ok(v){if(!v)throw Error('Fallo '+(n+1));n++}function bad(f){let x=false;try{f()}catch{x=true}ok(x)}
ok(BANCO.length===40);ok(new Set(BANCO.map(t=>t.codigo)).size===40);for(let g=1;g<=8;g++){ok(instrumentosNivel(g).length===5);for(const t of instrumentosNivel(g)){ok(t.palabras===t.texto.trim().split(/\s+/u).length);ok(t.estado==='pendiente_validacion'&&t.periodo===null);ok(instrumentoCodigo(t.codigo,g)===t)}}
bad(()=>instrumentoCodigo('G04A',5));const a=crearAplicacionBanco();entrar(a,'A1');for(let g=1;g<=8;g++)ok(instrumentosCurso(a,'A'+g).length===5);
entrar(a,'A3');bad(()=>instrumentosCurso(a,'A1'));bad(()=>instrumentosCurso(a,'B4'));
const d={curso:'A4',estudiante:'E1',texto:'G04B',version:1,periodo:'marzo',calidad:'Fluida',ultima:20,marcas:[2,3],segundos:30,prosodia:{ritmo:2}};
bad(()=>guardarBanco(a,{...d,texto:'G05A'}));bad(()=>guardarBanco(a,{...d,version:2}));bad(()=>guardarBanco(a,{...d,ultima:999}));bad(()=>guardarBanco(a,{...d,estudiante:'E4'}));bad(()=>guardarBanco(a,{...d,marcas:[2,2]}));const r=guardarBanco(a,d);ok(r.metricas.pcpm===36);ok(r.texto==='G04B'&&r.versionInstrumento===1&&r.instrumentoPreliminar);ok(historialIntegrado(a,'A4','E1')[0].tituloInstrumento==='La radio escolar');entrar(a,'A4');ok(instrumentosCurso(a,'A5').length===5);entrar(a,'B1');bad(()=>guardarBanco(a,d));entrar(a,'central');estadoLicenciaIntegrado(a,'A','suspendida');entrar(a,'A3');bad(()=>guardarBanco(a,d));console.log(n+' comprobaciones del banco de instrumentos superadas');
