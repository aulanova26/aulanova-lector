**Actualización (27-12-2026):** Reserva vencida anterior cerrada y WAV sintético retirado vía Storage; evaluación original preservada. Reproducción privada incorporada al historial del piloto, 17/17 pruebas locales; falta ensayo HTTP con sesiones ficticias auténticas. Ver [VALIDACION_REPRODUCCION_Z_2026-12-27.md](VALIDACION_REPRODUCCION_Z_2026-12-27.md).

**Actualización etapa Z (27-12-2026):** Servicio de confirmación instalado en lectovia-pruebas, JWT obligatorio; código conectado al piloto. Pruebas locales y negativas HTTP aprobadas; falta validación autenticada integral y resolución controlada de la reserva vencida. Véase [VALIDACION_SERVICIO_AUDIO_Z_2026-12-27.md](VALIDACION_SERVICIO_AUDIO_Z_2026-12-27.md).

\# Lectovia: continuidad de la etapa Y

Corte: 27-12-2026. Repositorio público aulanova26/aulanova-lector, rama develop/lectovia-1.0. No se modificó main de GitHub Pages ni el proyecto real de producción. Trabajar solo con datos ficticios y lectovia-pruebas.

Consultar VALIDACION\_AUTENTICADA\_2026-12-27.md y VALIDACION\_LOCAL\_2026-12-27.md para resultados y límites.

Evaluación e historial se probaron con cuenta ficticia. WAV sintético reservado y cargado, aún pendiente. Validación manual privilegiada no equivale a confirmación operativa.

RLS SQL emulada con sesión ficticia vigente de docente.a: 1 metadato pendiente visible y 0 objetos descargables. No es prueba HTTP ni prueba entre usuarios.



Pendiente: implementar y probar servicio confiable que valide el binario y confirme o rechace la reserva; no confirmar manualmente como sustituto.

Luego probar por HTTP autenticado aislamiento entre usuarios, descarga, revocación y limpieza con datos ficticios antes de voces reales o despliegue.

La migración de audio y permisos persistentes se autorizó y aplicó solo en lectovia-pruebas. No incluir claves ni sesiones en el repositorio.

Pruebas locales: etapa Y 10/10 y etapa S 7/7; sus servicios y Storage son simulados. Consultar los informes de validación para reproducir y no confundir alcances.

Últimos commits de desarrollo: a7d3af0, 95c26fd, 074dfa0 y 890af53. Continuar en develop/lectovia-1.0; preservar main.

