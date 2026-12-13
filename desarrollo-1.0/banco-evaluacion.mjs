import {BANCO,instrumentosNivel,instrumentoCodigo} from './banco-instrumentos-2027.mjs';
import {crearAplicacion,exigirArea,cursosIntegrados} from './app-dominio.mjs';
import {resumenLicencia} from './administracion.mjs';
import {estudiantesVisibles} from './evaluador-dominio.mjs';
import {calcularMetricas,validarProsodia} from './evaluacion.mjs';
export function crearAplicacionBanco(){const app=crearAplicacion();for(let n=1;n<=8;n++){if(n===4||n===5)continue;const curso='A'+n;app.inst.cursos.push({id:curso,colegio:'A',nombre:n+'° básico A'});app.trabajo.estudiantes.push({id:'EB'+n,curso,nombre:'Estudiante ficticio '+n+'°'})}for(const c of app.comercial.colegios)c.matriculados=app.trabajo.estudiantes.filter(e=>app.inst.cursos.some(k=>k.id===e.curso&&k.colegio===c.id)).length;return app}
export function instrumentosCurso(app,curso){const c=cursosIntegrados(app).find(x=>x.id===curso);if(!c)throw Error('Curso no autorizado');return instrumentosNivel(Number(c.nombre.match(/^([1-8])°/)?.[1]))}
export function guardarBanco(app,d){const a=exigirArea(app,'evaluacion'),c=app.comercial.colegios.find(x=>x.id===a.colegio);if(!c||!resumenLicencia(c.licencia,c.matriculados,app.fecha).vigente)throw Error('Licencia no vigente');
 const st=estudiantesVisibles(app.inst,app.trabajo,a.id,d.curso).find(x=>x.id===d.estudiante);if(!st)throw Error('Estudiante no autorizado');
 const t=instrumentosCurso(app,d.curso).find(x=>x.codigo===d.texto);if(!t||d.version!==t.version)throw Error('Instrumento o versión no válida');
 if(!Number.isSafeInteger(d.ultima)||d.ultima<0||d.ultima>t.palabras||!Array.isArray(d.marcas)||new Set(d.marcas).size!==d.marcas.length||d.marcas.some(n=>!Number.isSafeInteger(n)||n<1||n>d.ultima))throw Error('Marcas de lectura inválidas');
 if(!['marzo','julio','noviembre','adicional'].includes(d.periodo)||!['No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida'].includes(d.calidad)||(d.ultima===0)!==(d.calidad==='No lector'))throw Error('Completa período y calidad lectora');
 const metricas=calcularMetricas({palabras:d.ultima,errores:d.marcas.length,segundos:d.segundos}),prosodia=validarProsodia(d.prosodia);
 const r={id:'EV'+app.trabajo.seq++,actor:a.id,curso:d.curso,estudiante:st.id,texto:t.codigo,versionInstrumento:t.version,tituloInstrumento:t.titulo,periodo:d.periodo,calidad:d.calidad,segundos:d.segundos,ultima:d.ultima,marcas:[...d.marcas],metricas,prosodia,modalidad:'sin_audio',observaciones:String(d.observaciones??'').slice(0,1000),instrumentoPreliminar:true};app.trabajo.registros.push(r);return {...r,marcas:[...r.marcas]}
}
