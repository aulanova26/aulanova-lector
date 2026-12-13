import {resumenLicencia} from './administracion.mjs';
import {crearEstado,agregarColegio,cambiarEstado} from './panel-dominio.mjs';
import {crearInstituciones,cursosVisibles,rolesPermitidos,invitar,editarAcceso,revocar,delegar,simularAceptacion,puedeInforme,listarUsuarios} from './institucion-dominio.mjs';
import {crearTrabajo,guardarEvaluacion,historial,informe} from './evaluador-dominio.mjs';
// Orquestación de laboratorio: un solo estado en memoria, nunca autorización de producción.
export function crearAplicacion(){
 const comercial=crearEstado(),inst=crearInstituciones(),trabajo=crearTrabajo();
 comercial.colegios[0].id='A';comercial.colegios[0].licencia.establecimientoId='A';
 comercial.colegios[1].id='B';comercial.colegios[1].licencia.establecimientoId='B';
 comercial.colegios[2].id='C';comercial.colegios[2].licencia.establecimientoId='C';
 // Los recuentos iniciales se ajustan a los estudiantes realmente simulados.
 for(const c of comercial.colegios){c.matriculados=trabajo.estudiantes.filter(e=>inst.cursos.some(k=>k.id===e.curso&&k.colegio===c.id)).length;delete c.usuarios}
 return {comercial,inst,trabajo,sesion:null,fecha:'2027-03-15'};
}
export function entrar(app,id){
 if(id==='central'){app.sesion={id:'central',rol:'central'};return}
 const u=app.inst.usuarios.find(x=>x.id===id&&x.estado==='activo');
 if(!u)throw Error('Perfil inactivo o inexistente');
 app.sesion={id:u.id,rol:u.rol,colegio:u.colegio};
}
export function salir(app){app.sesion=null}
export function sesionActual(app){
 if(!app.sesion)throw Error('Selecciona una identidad de laboratorio');
 if(app.sesion.rol==='central')return app.sesion;
 const u=app.inst.usuarios.find(x=>x.id===app.sesion.id&&x.colegio===app.sesion.colegio&&x.estado==='activo');
 if(!u){salir(app);throw Error('Membresía revocada')}
 return {id:u.id,rol:u.rol,colegio:u.colegio};
}
export function areas(app){
 const a=sesionActual(app);
 return a.rol==='central'?['central']:['administrador','coordinador'].includes(a.rol)?['institucional','evaluacion']:['evaluacion'];
}
export function exigirArea(app,area){if(!areas(app).includes(area))throw Error('Área no autorizada');return sesionActual(app)}
export function crearColegioIntegrado(app,d){exigirArea(app,'central');return agregarColegio(app.comercial,d)}
export function habilitarResponsable(app,id,nombre,email){
 exigirArea(app,'central');
 if(!app.comercial.colegios.some(c=>c.id===id))throw Error('Colegio inexistente');
 if(app.inst.usuarios.some(u=>u.colegio===id&&u.rol==='administrador'&&u.estado!=='revocado'))throw Error('Ya existe responsable institucional');
 nombre=String(nombre??'').trim();email=String(email??'').trim().toLowerCase();
 if(!nombre||nombre.length>100||!/^[a-z0-9._+-]+@example\.invalid$/.test(email))throw Error('Nombre y correo ficticio requeridos');
 const u={id:'R'+app.inst.seq++,colegio:id,nombre,email,rol:'administrador',estado:'pendiente',delegado:false,cursos:[],informes:false};
 app.inst.usuarios.push(u);app.inst.eventos.unshift({colegio:id,actor:'central',objetivo:u.id,accion:'Responsable inicial invitado',fecha:new Date().toISOString()});return u.id
}
export function estadoLicenciaIntegrado(app,id,estado){exigirArea(app,'central');cambiarEstado(app.comercial,id,estado,app.fecha)}
export function equipoIntegrado(app){const a=exigirArea(app,'institucional');return listarUsuarios(app.inst,a.id)}
export function invitarIntegrado(app,d){const a=exigirArea(app,'institucional');return invitar(app.inst,a.id,d)}
export function editarIntegrado(app,id,d){const a=exigirArea(app,'institucional');editarAcceso(app.inst,a.id,id,d)}
export function revocarIntegrado(app,id){const a=exigirArea(app,'institucional');revocar(app.inst,a.id,id)}
export function delegarIntegrado(app,id,v){const a=exigirArea(app,'institucional');delegar(app.inst,a.id,id,v)}
export function aceptarLaboratorio(app,id){const a=sesionActual(app),u=app.inst.usuarios.find(x=>x.id===id);if(!u||u.estado!=='pendiente'||(a.rol==='central'?u.rol!=='administrador':a.colegio!==u.colegio||!rolesPermitidos(app.inst,a.id).includes(u.rol)))throw Error('Aceptación simulada no autorizada');simularAceptacion(app.inst,id)}
export function cursosIntegrados(app){const a=exigirArea(app,'evaluacion');return cursosVisibles(app.inst,a.id)}
export function guardarIntegrado(app,d){const a=exigirArea(app,'evaluacion'),c=app.comercial.colegios.find(x=>x.id===a.colegio);
 // Decisión provisional: suspensión bloquea nuevas evaluaciones, no destruye ni oculta el historial.
 if(!c||!resumenLicencia(c.licencia,c.matriculados,app.fecha).vigente)throw Error('Licencia no vigente: no se pueden guardar nuevas evaluaciones');
 return guardarEvaluacion(app.inst,app.trabajo,a.id,d)
}
export function historialIntegrado(app,curso,estudiante){const a=exigirArea(app,'evaluacion');return historial(app.inst,app.trabajo,a.id,curso,estudiante)}
export function informeIntegrado(app,curso,estudiante){const a=exigirArea(app,'evaluacion');return informe(app.inst,app.trabajo,a.id,curso,estudiante)}
