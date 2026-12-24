// Lectovía 1.0 — control de acceso al piloto aislado.
// La navegación no sustituye los controles de autorización del servidor.
const vacios = () => Object.freeze([]);
const inicial = (fase, aviso = '') => Object.freeze({
  fase, disponibles: vacios(), pendientes: vacios(), seleccionado: null, aviso
});
const misma = (a, b) => a?.tipo === b?.tipo &&
  (a.tipo !== 'institucional' || a.colegio === b.colegio && a.rol === b.rol) &&
  (a.tipo !== 'central' || a.rol === b.rol);

export function controlAcceso({crearSesion, notificar = () => {}}) {
  if (typeof crearSesion !== 'function') throw new TypeError('Se requiere el conector de sesión');
  let sesion = null, vigente = 0, estado = inicial('cerrado');
  function publicar(nuevo) {
    estado = Object.freeze(nuevo);
    notificar(estado);
    return estado;
  }
  function perfil(p) {
    if (!p || !['institucional','profesional','central'].includes(p.tipo)) throw Error('Perfil inválido');
    if (p.tipo === 'institucional') {
      if (typeof p.colegio !== 'string' || !['administrador','coordinador','docente','evaluador'].includes(p.rol))
        throw Error('Perfil institucional inválido');
      return Object.freeze({tipo:p.tipo, colegio:p.colegio, rol:p.rol});
    }
    if (p.tipo === 'central') {
      if (p.rol !== undefined && !['administrador','soporte','finanzas','desarrollo'].includes(p.rol))
        throw Error('Perfil central inválido');
      return Object.freeze(p.rol ? {tipo:p.tipo, rol:p.rol} : {tipo:p.tipo});
    }
    return Object.freeze({tipo:p.tipo});
  }
  async function cargar(actual, turno) {
    const respuesta = await actual.accesos();
    if (turno !== vigente || actual !== sesion) return estado;
    const disponibles = Object.freeze(respuesta.disponibles.map(perfil));
    const pendientes = Object.freeze(respuesta.pendientes.map(perfil));
    if (disponibles.some(p => p.tipo === 'central' && !p.rol)) throw Error('Perfil central incompleto');
    const fase = disponibles.length ? 'disponible' : pendientes.length ? 'mfa_pendiente' : 'sin_perfil';
    const aviso = fase === 'mfa_pendiente' ? 'Se requiere un segundo factor.' :
      fase === 'sin_perfil' ? 'No tienes perfiles activos asignados.' : '';
    return publicar({fase, disponibles, pendientes, seleccionado:null, aviso});
  }
  async function fallo(actual, turno, aviso) {
    if (turno !== vigente || actual !== sesion) return estado;
    sesion = null;
    ++vigente;
    publicar(inicial('error', aviso));
    try { await actual.cerrar(); } catch {}
    return estado;
  }
  return Object.freeze({
    estado: () => estado,
    async entrar(email, password) {
      if (sesion || !['cerrado','error'].includes(estado.fase)) throw Error('Cierra la sesión anterior');
      const turno = ++vigente;
      const actual = crearSesion();
      sesion = actual;
      publicar(inicial('ingresando'));
      try {
        await actual.entrar(email, password);
        if (turno !== vigente || actual !== sesion) return estado;
        return await cargar(actual, turno);
      } catch {
        return await fallo(actual, turno, 'No se pudo verificar el acceso.');
      }
    },
    async actualizar() {
      if (!sesion || !['disponible','sin_perfil','mfa_pendiente'].includes(estado.fase))
        throw Error('No hay una sesión disponible');
      const actual = sesion, turno = ++vigente;
      publicar(inicial('verificando'));
      try { return await cargar(actual, turno); }
      catch { return await fallo(actual, turno, 'No se pudo verificar el acceso.'); }
    },
    seleccionar(candidato) {
      if (estado.fase !== 'disponible' || !candidato) throw Error('Acceso no disponible');
      const encontrado = estado.disponibles.find(p => misma(p, candidato));
      if (!encontrado) throw Error('Perfil no autorizado');
      return publicar({...estado, seleccionado: encontrado});
    },
    async cerrar() {
      const actual = sesion, turno = ++vigente;
      sesion = null;
      publicar(inicial('cerrando'));
      try {
        if (actual) await actual.cerrar();
        if (turno === vigente) publicar(inicial('cerrado'));
      } catch {
        if (turno === vigente) publicar(inicial('error', 'Acceso local cerrado; no se confirmó el cierre remoto.'));
      }
      return estado;
    }
  });
}
