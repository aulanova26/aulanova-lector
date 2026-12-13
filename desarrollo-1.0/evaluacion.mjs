// Lectovia 1.0 — núcleo de evaluación independiente de la interfaz y de la nube.
export const PROSODIA = Object.freeze(['entonacion','pausas','ritmo','enfasis','expresividad']);
const round1 = n => Math.round(n * 10) / 10;
export function calcularMetricas({palabras, errores, segundos}) {
  if (!Number.isSafeInteger(palabras) || palabras < 0 ||
      !Number.isSafeInteger(errores) || errores < 0 || errores > palabras ||
      !Number.isFinite(segundos) || segundos <= 0 || segundos > 60)
    throw new RangeError('Medición inválida');
  const correctas = palabras - errores;
  return Object.freeze({correctas, pcpm: round1(correctas * 60 / segundos),
    precision: palabras === 0 ? null : round1(correctas * 100 / palabras),
    ppm: round1(palabras * 60 / segundos)});
}
export function validarProsodia(valor) {
  if (valor === null) return null;
  if (!valor || typeof valor !== 'object' || Array.isArray(valor) ||
      ![Object.prototype, null].includes(Object.getPrototypeOf(valor)))
    throw new TypeError('Prosodia inválida');
  const claves = Object.keys(valor);
  if (claves.some(k => !PROSODIA.includes(k))) throw new RangeError('Criterio desconocido');
  const resultado = {};
  for (const k of PROSODIA) {
    const v = Object.hasOwn(valor,k) ? valor[k] : null;
    if (v !== null && ![1,2,3].includes(v)) throw new RangeError('Nivel de prosodia inválido');
    resultado[k] = v;
  }
  return Object.freeze(resultado);
}
