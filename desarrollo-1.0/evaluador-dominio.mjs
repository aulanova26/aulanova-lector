import {cursosVisibles,puedeEvaluar,puedeInforme} from './institucion-dominio.mjs';
import {calcularMetricas,validarProsodia} from './evaluacion.mjs';
export const textosPrueba=[
 {id:'T4',cursoNivel:4,titulo:'El pequeño huerto',texto:'En el patio del colegio crecía un pequeño huerto. Cada mañana, los niños regaban la tierra y observaban las hojas nuevas. Una abeja visitaba las flores mientras el viento movía las ramas. Al final de la semana, todos compartieron lo que habían aprendido sobre el cuidado de las plantas.'},
 {id:'T5',cursoNivel:5,titulo:'El camino del agua',texto:'Después de una tarde de lluvia, un grupo de estudiantes salió a observar el paisaje. Descubrieron pequeñas corrientes que descendían por la ladera y se reunían cerca del camino. La profesora explicó que el agua transforma el suelo y alimenta a las plantas. Los estudiantes anotaron sus observaciones para compartirlas durante la siguiente clase.'}];
export function crearTrabajo(){return {seq:1,estudiantes:[{id:'E1',curso:'A4',nombre:'Estudiante A-01'},{id:'E2',curso:'A4',nombre:'Estudiante A-02'},{id:'E3',curso:'A5',nombre:'Estudiante A-03'},{id:'E4',curso:'B4',nombre:'Estudiante B-01'}],registros:[]}}
export function estudiantesVisibles(inst,w,actor,curso){if(!puedeEvaluar(inst,actor,curso))throw Error('Curso no autorizado');return w.estudiantes.filter(s=>s.curso===curso).map(s=>({...s}))}
export function textoCurso(inst,actor,curso){if(!puedeEvaluar(inst,actor,curso))throw Error('Curso no autorizado');const c=cursosVisibles(inst,actor).find(x=>x.id===curso);return textosPrueba.find(t=>c.nombre.startsWith(String(t.cursoNivel)+'°'))}
export function guardarEvaluacion(inst,w,actor,d){
 const st=estudiantesVisibles(inst,w,actor,d.curso).find(x=>x.id===d.estudiante);
 if(!st)throw Error('Estudiante no autorizado');
 const t=textoCurso(inst,actor,d.curso);if(!t||d.texto!==t.id)throw Error('Instrumento no válido');
 const palabras=t.texto.trim().split(/\s+/).length;
 if(!Number.isSafeInteger(d.ultima)||d.ultima<0||d.ultima>palabras||!Array.isArray(d.marcas)||new Set(d.marcas).size!==d.marcas.length||d.marcas.some(n=>!Number.isSafeInteger(n)||n<1||n>d.ultima))throw Error('Marcas de lectura inválidas');
 if(!['marzo','julio','noviembre','adicional'].includes(d.periodo)||!['No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida'].includes(d.calidad))throw Error('Completa período y calidad lectora');
 if((d.ultima===0)!==(d.calidad==='No lector'))throw Error('Revisa calidad y última palabra');
 const metricas=calcularMetricas({palabras:d.ultima,errores:d.marcas.length,segundos:d.segundos});
 const prosodia=validarProsodia(d.prosodia);const r={id:'EV'+w.seq++,actor,curso:d.curso,estudiante:st.id,texto:t.id,periodo:d.periodo,calidad:d.calidad,segundos:d.segundos,ultima:d.ultima,marcas:[...d.marcas],metricas,prosodia,modalidad:'sin_audio',observaciones:String(d.observaciones??'').slice(0,1000)};w.registros.push(r);return {...r,marcas:[...r.marcas]};
}
export function historial(inst,w,actor,curso,estudiante){if(!estudiantesVisibles(inst,w,actor,curso).some(s=>s.id===estudiante))throw Error('Estudiante no autorizado');return w.registros.filter(r=>r.curso===curso&&r.estudiante===estudiante).map(r=>({...r,marcas:[...r.marcas]}))}
export function informe(inst,w,actor,curso,estudiante){if(!puedeInforme(inst,actor,curso))throw Error('Informe no autorizado');return historial(inst,w,actor,curso,estudiante)}
