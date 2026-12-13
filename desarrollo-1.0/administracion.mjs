// Capa de dominio para administración; no sustituye autorización del servidor.
const fechaValida = s => typeof s==='string' && /^\d{4}-\d{2}-\d{2}$/.test(s)
  && Number.isFinite(Date.parse(s+'T00:00:00Z'))
  && new Date(s+'T00:00:00Z').toISOString().slice(0,10)===s;
export function validarLicencia(l) {
  if(!l || typeof l!=='object' || typeof l.establecimientoId!=='string' || !l.establecimientoId.trim()
    || !fechaValida(l.inicio) || !fechaValida(l.fin) || l.fin<l.inicio
    || !Number.isSafeInteger(l.cupos) || l.cupos<=0
    || !Number.isSafeInteger(l.tarifaClp) || l.tarifaClp<0
    || !['borrador','activa','suspendida','cerrada'].includes(l.estado)
    || !Number.isSafeInteger(l.cupos*l.tarifaClp)) throw new RangeError('Licencia inválida');
  return {...l};
}
export function resumenLicencia(licencia, matriculados, hoy) {
  const l=validarLicencia(licencia);
  if(!Number.isSafeInteger(matriculados)||matriculados<0||!fechaValida(hoy))
    throw new RangeError('Parámetros inválidos');
  const vigente=l.estado==='activa' && hoy>=l.inicio && hoy<=l.fin;
  return {vigente,cuposDisponibles:Math.max(0,l.cupos-matriculados),
    exceso:Math.max(0,matriculados-l.cupos),totalClp:l.cupos*l.tarifaClp,
    puedeAgregar:vigente && matriculados<l.cupos};
}
export function transicionLicencia(actual,destino) {
  const transiciones={borrador:['activa','cerrada'],activa:['suspendida','cerrada'],
    suspendida:['activa','cerrada'],cerrada:[]};
  if(!Object.hasOwn(transiciones,actual)||!transiciones[actual].includes(destino))
    throw new RangeError('Transición no permitida');
  return destino;
}
