**Actualización AA (27-12-2026):** 37/37 pruebas locales; auditoría remota de solo lectura, prueba de persistencia A/B preparada y barra de cronómetro compatible con CSP. Queda pendiente ejecutar ensayos autenticados reales con las cuentas ficticias. Véase [VALIDACION_AA_2026-12-27.md](VALIDACION_AA_2026-12-27.md).

**Actualización (27-12-2026):** Reserva vencida anterior cerrada y WAV sintético retirado vía Storage; evaluación original preservada. Reproducción privada incorporada al historial del piloto, 17/17 pruebas locales; falta ensayo HTTP con sesiones ficticias auténticas. Ver [VALIDACION_REPRODUCCION_Z_2026-12-27.md](VALIDACION_REPRODUCCION_Z_2026-12-27.md).

**Actualización etapa Z (27-12-2026):** Servicio de confirmación instalado en lectovia-pruebas, JWT obligatorio; código conectado al piloto. Pruebas locales y negativas HTTP aprobadas; falta validación autenticada integral y resolución controlada de la reserva vencida. Véase [VALIDACION_SERVICIO_AUDIO_Z_2026-12-27.md](VALIDACION_SERVICIO_AUDIO_Z_2026-12-27.md).

**Actualización posterior (27-12-2026):** Este README conserva una instantánea anterior. Para el estado vigente y los próximos pasos, véase [CONTINUACION_2026-12-27.md](CONTINUACION_2026-12-27.md) y [VALIDACION_AUTENTICADA_2026-12-27.md](VALIDACION_AUTENTICADA_2026-12-27.md). Las migraciones Y y de audio se aplicaron solo en lectovia-pruebas con datos ficticios; existen dos buckets privados. La muestra WAV sintética se cargó, pero sigue pendiente: aún no hay servicio confiable desplegado ni confirmación de disponibilidad. No se modificó la producción real.

# Lectovía 1.0 — Etapa Y: piloto de acceso, evaluación y audio (27-12-2026)

## Alcance y estado

**Código de candidato, no desplegado.** Se mantiene intacta la versión pública y el proyecto original. El laboratorio remoto tiene todavía las cinco tablas W, ocho cuentas ficticias X, cero sesiones y cero buckets. El control de seguridad rechazó la migración remota de esquema por su amplitud y exigió revisión, respaldo y autorización específica. No se reintentó ni aplicó por otro medio. El trabajo continuó sobre PostgreSQL desechable (PGlite) y pruebas de navegador con HTTP simulado.

- El nuevo piloto usa el controlador X y el conector S con una única instancia del SDK. Login de cuentas sintéticas, selector de perfiles según respuesta RPC, paneles institucional/profesional/central, TOTP de administrador y cierre que borra datos de la pantalla. No se persiste contraseña ni sesión. MFA de interfaz probado con un SDK simulado; X ya había probado Auth/MFA remoto independientemente.
- Curso, matrícula, ficha del estudiante, período e instrumento se consultan mediante tablas RLS. El modo central no consulta evaluaciones. El rol PIE conserva su restricción individual. La interfaz incluye cronómetro, error por palabra, precisión/PCPM estimadas, prosodia y observaciones. Guarda mediante RPC con cálculo PostgreSQL; una respuesta no verificable conserva el UUID y la solicitud para reintento.
- Historial vigente y métricas retornadas por servidor. El esquema conserva las funciones de rectificación de las propuestas H/I, pero la interfaz todavía no expone la edición ni informes. Administración central de colegios/licencias no integrada.
- Audio: muestra WAV sintética, sin voz real ni micrófono. Reserva, carga sin sobrescritura y estado pendiente de confirmación. El candidato de almacenamiento mantiene la confirmación y eliminación en servicio confiable; no se ha desplegado ese servicio ni la API real de Storage. No confundir el catálogo simulado local con un bucket real.

## Archivos

- `esquema-y.sql`: candidato adaptado de A/B/C/D/E/F/G/H/I/J/O. Conserva las tablas W y sus estados. Requiere exactamente las ocho cuentas sintéticas y dos colegios de X y cinco tablas públicas. Las funciones públicas son wrappers invoker y las operaciones privilegiadas están en esquema privado con controles de sesión. No se concede escritura directa desde navegador. Revisar la migración completa antes de aplicarla a un ambiente remoto.
- `semilla-y.sql`: tres estudiantes institucionales, dos cursos (uno por colegio), una ficha profesional, período marzo 2027, licencias ficticias de tarifa cero, instrumento original de prueba y alcances PIE. No se incluye banco editorial completo.
- `audio-y.sql` y `semilla-audio-y.sql`: candidato separado para dos buckets privados WAV y reglas de reserva/consentimiento/confirmación, solo después de Y. Sin despliegue.
- `sesion-y.mjs`, `app.mjs`, `piloto.html`, `piloto.css`: interfaz del piloto. `servidor.mjs` sirve solo en loopback; exige configuración de laboratorio con clave publicable. No usar la clave de servicio, ni publicar credenciales, ni desplegar este servidor.
- `base-laboratorio.mjs`, `laboratorio.test.mjs`: PostgreSQL local embebido desechable, con tablas Auth/Storage simuladas. No son un servidor de autenticación remoto.
- `sesion-y.test.mjs`, `browser.test.mjs`: pruebas del conector y navegador Chromium con rutas HTTP simuladas. Versión del SDK y dependencias fijadas con lockfile.

## Validación realizada

| Prueba | Resultado |
|---|---|
| Instalación candidata W+Y sobre PostgreSQL local | Aprobada |
| MFA pendiente bloquea administrador; AAL2 simulado abre solo su colegio | Aprobada |
| Docente A: cálculo de 18 PCPM y 90% precisión, idempotencia, historial, sin escritura directa | Aprobada |
| Evaluador PIE limitado a una ficha; docente B no lee A | Aprobada |
| Profesional separado, cálculo e historial | Aprobada |
| Central, sin rol, anónimo y sesión inexistente no leen fichas | Aprobada |
| WAV PCM real sintético validado; autorización/denegación, reserva institucional/profesional, catálogo SQL simulado, confirmación solo por servicio local y aislamiento | Aprobada |
| Conector Y: MFA mediante SDK simulado, contrato de guardado/reintento y rechazo de respuestas incongruentes | 2/2 |
| Chromium: login, selección de rol, carga de ficha, cálculo, guardado, historial, cierre y ancho móvil 390 px, con API HTTP simulada | 1/1 |
| Regresión de S/X, métricas y audio de etapas anteriores | 21 resultados Node aprobados |

Las seis subpruebas SQL y su suite (7 resultados Node), las dos pruebas del conector y la prueba Chromium pasaron. El navegador ejecutado fue Chromium headless local. La pantalla se probó en escritorio y teléfono emulado, no equipos físicos. El servicio Auth/Storage real no se usó en Y y no se certifica extremo a extremo remoto. La muestra WAV fue sintética: no hay voz de menores.

## Repetición local

Desde `desarrollo-1.0`:
```sh
npm ci --ignore-scripts --prefix etapa-s
npm ci --ignore-scripts --prefix etapa-y
cd etapa-y
npm run build
node --test laboratorio.test.mjs sesion-y.test.mjs
# Instalar navegador local si falta:
npx playwright install chromium --only-shell
node --test browser.test.mjs
# Alternativamente CHROMIUM_PATH=/ruta/a/chromium node --test browser.test.mjs
```

Para el piloto contra el laboratorio, deberá existir primero el esquema aprobado, probado y sembrado. Configurar LECTOVIA_PRUEBAS_REF, LECTOVIA_PRUEBAS_URL y LECTOVIA_PRUEBAS_CLAVE exclusivamente con la clave publicable del entorno aislado. Iniciar con `npm start` y abrir http://127.0.0.1:8788. Solo con cuentas sintéticas bajo lectovia.invalid; conservar secretos fuera del repositorio. No hay renovación automática de sesión en este prototipo; se requiere volver a ingresar al expirar. Recuperación de contraseña por email no validada (las cuentas ficticias no reciben correo).

## Siguiente paso sujeto a autorización única

1. Revisar diferencias y privilegios del candidato respecto de W; preparar respaldo verificable, registrar plan de reversión, confirmar que el proyecto es exclusivamente lectovia-pruebas.
2. Solicitar autorización específica de las migraciones de evaluaciones e historial, separada de Storage; verificar guardas, RLS, asesores y resultados después de cada despliegue. No aplicar a producción.
3. Aplicar datos ficticios, repetir pruebas con inicio de sesión real de cuentas X (restablecer credenciales ficticias si es necesario mediante Auth).
4. Validar Storage con servicio de confirmación de binario y descargar/revocar en sesiones reales antes de habilitar grabación de voz. No usar datos reales.
5. Validar interfaz, recuperación, renovación de sesión y MFA en dispositivos físicos; integrar rectificaciones y operación administrativa.

No se han contratado servicios de pago.
