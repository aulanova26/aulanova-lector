// Máquina de estados del cronómetro profesional; tiempo monotónico inyectable para pruebas.
import {calcularMetricas} from './evaluacion.mjs';
export function prepararSesionP(t){if(!t||!Number.isInteger(t.palabras)||t.palabras<1||t.texto.trim().split(/\s+/).length!==t.palabras)throw Error('Instrumento inválido');return {fase:'preparada',inicio:null,segundos:0,ultima:null,marcas:[],modo:'ultima',total:t.palabras}}
export function iniciarSesionP(s,ahora){if(s.fase!=='preparada'||!Number.isFinite(ahora))throw Error('Evaluación no preparada');s.fase='leyendo';s.inicio=ahora;return s}
export function avanzarSesionP(s,ahora){if(s.fase!=='leyendo')return s;if(!Number.isFinite(ahora)||ahora<s.inicio)throw Error('Tiempo inválido');s.segundos=Math.min(60,Math.max(s.segundos,(ahora-s.inicio)/1000));if(s.segundos===60)s.fase='detenida';return s}
export function detenerSesionP(s,ahora){if(s.fase!=='leyendo')throw Error('Evaluación no iniciada');avanzarSesionP(s,ahora);if(s.segundos<=0)throw Error('Espera a que transcurra tiempo de lectura');s.fase='detenida';return s}
const editable=s=>['leyendo','detenida'].includes(s.fase);
export function modoSesionP(s,modo){if(!editable(s)||!['ultima','error'].includes(modo))throw Error('Modo inválido');s.modo=modo;return s}
export function marcarSesionP(s,n){if(!editable(s)||!Number.isInteger(n)||n<1||n>s.total)throw Error('Palabra inválida');if(s.modo==='ultima'){s.ultima=n;s.marcas=s.marcas.filter(x=>x<=n)}else{if(s.ultima!==null&&n>s.ultima)throw Error('Error posterior a la última palabra');s.marcas=s.marcas.includes(n)?s.marcas.filter(x=>x!==n):[...s.marcas,n].sort((a,b)=>a-b)}return s}
export function noLectorSesionP(s){if(!editable(s))throw Error('Medición no iniciada');s.ultima=0;s.marcas=[];s.modo='ultima';return s}
export function metricasSesionP(s){return s.ultima!==null&&s.segundos>0?calcularMetricas({palabras:s.ultima,errores:s.marcas.filter(x=>x<=s.ultima).length,segundos:s.segundos}):null}
export function datosSesionP(s){if(s.fase!=='detenida'||s.ultima===null||s.segundos<=0||s.marcas.some(n=>n>s.ultima))throw Error('Completa y detén la medición');return {ultima:s.ultima,marcas:[...s.marcas],segundos:s.segundos}}
export function cerrarSesionP(s){datosSesionP(s);s.fase='guardada';return s}
