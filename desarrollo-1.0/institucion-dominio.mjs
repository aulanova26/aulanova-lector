// Simulación institucional: nunca constituye autorización del servidor.
export const perfiles=['administrador','coordinador','docente','evaluador'];
const operadores=['docente','evaluador'];
const limpio=(s,max=100)=>{if(typeof s!=='string'||!s.trim()||s.trim().length>max)throw Error('Texto inválido');return s.trim()};
export function crearInstituciones(){
 const usuarios=[
 {id:'A1',colegio:'A',nombre:'Administración A',rol:'administrador',estado:'activo',delegado:false,cursos:[],informes:false},
 {id:'A2',colegio:'A',nombre:'Coordinación A',rol:'coordinador',estado:'activo',delegado:true,cursos:[],informes:false},
 {id:'A3',colegio:'A',nombre:'Docente A',rol:'docente',estado:'activo',delegado:false,cursos:['A4'],informes:true},
 {id:'A4',colegio:'A',nombre:'Equipo diferencial A',rol:'evaluador',estado:'activo',delegado:false,cursos:['A4','A5'],informes:false},
 {id:'B1',colegio:'B',nombre:'Administración B',rol:'administrador',estado:'activo',delegado:false,cursos:[],informes:false}];
 usuarios.forEach(u=>u.email=u.id.toLowerCase()+'@example.invalid');
 return {seq:1,usuarios,cursos:[{id:'A4',colegio:'A',nombre:'4° básico A'},{id:'A5',colegio:'A',nombre:'5° básico A'},{id:'B4',colegio:'B',nombre:'4° básico B'}],eventos:[]};
}
function actor(s,id){const u=s.usuarios.find(u=>u.id===id&&u.estado==='activo');if(!u)throw Error('Acceso inactivo');return u}
function objetivo(s,a,id){const u=s.usuarios.find(u=>u.id===id&&u.colegio===a.colegio);if(!u)throw Error('Perfil no disponible');return u}
const gestiona=(a,rol)=>a.rol==='administrador'?['coordinador',...operadores].includes(rol):a.rol==='coordinador'&&a.delegado&&operadores.includes(rol);
function exige(a,rol){if(!gestiona(a,rol))throw Error('No autorizado para gestionar este perfil')}
function asignaciones(s,a,rol,cursos,informes){
 if(!Array.isArray(cursos)||new Set(cursos).size!==cursos.length||cursos.some(id=>!s.cursos.some(c=>c.id===id&&c.colegio===a.colegio)))throw Error('Cursos no válidos para este colegio');
 if(operadores.includes(rol)&&!cursos.length)throw Error('Asigna al menos un curso');
 if(rol==='coordinador'&&(cursos.length||informes))throw Error('Coordinación tiene alcance institucional');
 if(typeof informes!=='boolean'||(rol==='docente'&&!informes))throw Error('Permiso de informes inválido');
 return {cursos:[...cursos],informes};
}
function registro(s,a,u,accion){s.eventos.unshift({colegio:a.colegio,actor:a.id,objetivo:u.id,accion,fecha:new Date().toISOString()})}
export function rolesPermitidos(s,id){const a=actor(s,id);return perfiles.filter(r=>gestiona(a,r))}
export function listarUsuarios(s,id){const a=actor(s,id);if(!['administrador','coordinador'].includes(a.rol))throw Error('Sin acceso a gestión de usuarios');return s.usuarios.filter(u=>u.colegio===a.colegio).map(u=>({...u,cursos:[...u.cursos]}))}
export function cursosVisibles(s,id){const a=actor(s,id);return s.cursos.filter(c=>c.colegio===a.colegio&&(!operadores.includes(a.rol)||a.cursos.includes(c.id))).map(c=>({...c}))}
export function puedeEvaluar(s,id,curso){return cursosVisibles(s,id).some(c=>c.id===curso)}
export function puedeInforme(s,id,curso){const a=actor(s,id);return puedeEvaluar(s,id,curso)&&(!operadores.includes(a.rol)||a.informes)}
export function invitar(s,id,d){const a=actor(s,id);exige(a,d.rol);const nombre=limpio(d.nombre),email=limpio(d.email,180).toLowerCase();if(!/^[a-z0-9._+-]+@example\.invalid$/.test(email))throw Error('Usa un correo ficticio @example.invalid');if(s.usuarios.some(u=>u.colegio===a.colegio&&u.email===email&&u.estado!=='revocado'))throw Error('Ya existe perfil o invitación');const permisos=asignaciones(s,a,d.rol,d.cursos,d.informes);const u={id:'I'+s.seq++,colegio:a.colegio,nombre,email,rol:d.rol,estado:'pendiente',delegado:false,...permisos};s.usuarios.push(u);registro(s,a,u,'Invitación simulada');return u.id}
export function editarAcceso(s,id,uid,d){const a=actor(s,id),u=objetivo(s,a,uid);exige(a,u.rol);if(u.estado==='revocado')throw Error('Perfil revocado');Object.assign(u,asignaciones(s,a,u.rol,d.cursos,d.informes));registro(s,a,u,'Accesos actualizados')}
export function delegar(s,id,uid,valor){const a=actor(s,id),u=objetivo(s,a,uid);if(a.rol!=='administrador'||u.rol!=='coordinador'||u.estado!=='activo'||typeof valor!=='boolean')throw Error('Delegación no permitida');u.delegado=valor;registro(s,a,u,'Delegación actualizada')}
export function revocar(s,id,uid){const a=actor(s,id),u=objetivo(s,a,uid);exige(a,u.rol);if(u.estado==='revocado')throw Error('Ya revocado');u.estado='revocado';u.delegado=false;registro(s,a,u,'Acceso institucional revocado')}
export function eventosVisibles(s,id){const a=actor(s,id);if(!['administrador','coordinador'].includes(a.rol))throw Error('Sin acceso a auditoría');return s.eventos.filter(e=>e.colegio===a.colegio).map(e=>({...e}))}
// Solo el laboratorio puede representar aceptación; en producción la realiza el destinatario autenticado.
export function simularAceptacion(s,uid){const u=s.usuarios.find(x=>x.id===uid&&x.estado==='pendiente');if(!u)throw Error('Invitación no pendiente');u.estado='activo';s.eventos.unshift({colegio:u.colegio,actor:u.id,objetivo:u.id,accion:'Aceptación ficticia',fecha:new Date().toISOString()})}
