# Lectovía — AA: persistencia autenticada, auditoría y cronómetro
Corte: 27-12-2026 (Chile). Solo proyecto lectovia-pruebas y rama develop/lectovia-1.0. No se modificó la base de producción, no se crearon cuentas, sesiones ni evaluaciones remotas en esta intervención.

## Estado remoto verificado
- Proyecto lectovia-pruebas activo; 8 cuentas, todas bajo el dominio ficticio lectovia.invalid; 0 sesiones y 1 evaluación institucional (la que se guardó previamente), 0 profesionales.
- 27 tablas públicas con RLS activado (0 sin RLS), dos buckets privados y 0 objetos WAV. Las tablas de evaluación, matrícula, estudiantes y audio tienen políticas. Las RPC de contexto, guardado, historial y reserva deniegan EXECUTE a anon, permiten authenticated y comprueban autorización dentro del código existente.
- Servicio lectovia-confirmar-audio-z ACTIVE, verify_jwt=true, versión 1. Registro de las tres migraciones anteriores observado; no se reaplicó audio-y.
- HTTP sin sesión con clave publicable: GET evaluaciones 401 sin datos; POST confirmación de audio 401 sin datos. Consulta de contexto por HTTP no respondió dentro del límite de red; su privilegio SQL es denegado a anon. No es una prueba del inicio de sesión auténtico.
- Asesor de seguridad: 7 avisos informativos RLS sin políticas (denegación por defecto; revisar antes de exponer deliberadamente), 1 advertencia por protección de contraseñas filtradas desactivada. No se cambió configuración Auth.

## Código preparado
- prueba-http-evaluacion-aa.mjs: ensayo real preparado exclusivamente para el proyecto de laboratorio. Dos cuentas existentes ficticias, credenciales por entrada estándar privada, clave publicable y HTTP normal. Guarda una evaluación de laboratorio con UUID determinista, reintenta exactamente la misma solicitud, comprueba que el historial tiene una instancia, intenta consulta y guardado del colegio A desde B, prueba acceso anónimo y revocación, y cierra solo sesiones iniciadas por el ensayo. Métrica esperada: 18 PCPM, 90% de precisión. No imprime credenciales ni tokens.
- prueba-http-evaluacion-aa.test.mjs: cinco escenarios HTTP simulados aprobados (éxito, acceso cruzado, sesión revocada, fallo de cierre y configuración no autorizada).
- piloto.html/piloto.css: controles persistentes de tiempo, palabras y errores en una hoja CSS externa para cumplir style-src 'self' del servidor. interfaz-cronometro.test.mjs garantiza CSS externo, IDs únicos y controles antes del texto. browser.test.mjs ahora exige posición sticky visible en texto largo y viewport de 390px.

## Validación
- 37/37 pruebas locales Node/PGlite y simulaciones aprobadas, incluyendo sesión S/X/Y, cálculo y persistencia, MFA, aislamiento, revocación, audio Z, nueva prueba AA y cronómetro.
- npm run build: aprobado.
- No se ejecutó browser.test.mjs: el ejecutable Chromium del entorno no está disponible. Falta verificar desplazamiento real y dispositivos físicos.
- No se ejecutó prueba-http-evaluacion-aa.mjs contra Auth remoto ni prueba-http-audio-z.mjs: no se dispone de credenciales de las cuentas ficticias A/B por una vía segura. No se cambiaron sus contraseñas ni se generaron tokens administrativos.
- No usar el piloto con estudiantes reales, ni confundir el ensayo SQL local/simulado con un login real. Próximo paso: habilitar acceso privado legítimo para A/B, ejecutar ambos ensayos HTTP con cuentas sintéticas, verificar métricas, aislamiento, descarga y cierre; conservar ramas y producción intactas.

## Verificación en demostración pública (complementaria)
La demo pública anterior, no conectada a Supabase, ya desplegó el cambio del cronómetro. En Chromium de escritorio (1363 × 936), se inició una lectura ficticia y desplazó el texto de 161 palabras hasta scrollY 1580; el cronómetro seguía contando (11,7 s) y la barra estaba fija en y=0, con 64 px de alto. Detener desde esa posición funcionó (15,2 s; fase Completar evaluación), sin guardar datos. Esto verifica la demo en escritorio, no la versión autenticada del piloto ni teléfono físico.

## Validación funcional por el usuario
Alejandro confirmó que el panel de tiempo de la demostración corregida funciona bien durante la lectura oral: puede iniciar/controlar el tiempo, escuchar al estudiante y marcar los errores en el momento sin perder de vista el cronómetro. Se da por aceptado este comportamiento en la demo; no sustituye la validación de persistencia real ni del piloto autenticado.

## Continuidad Auth: recuperación de cuentas ficticias
- Se revisó Authentication > Users en lectovia-pruebas. Las cuentas docente.a y docente.b están presentes; la interfaz oficial de recuperación solo ofrece enviar correo de recuperación o enlace mágico a sus direcciones .invalid, sin buzón. No se enviaron correos, cambiaron credenciales, buscaron claves secretas ni alteraron auth.users directamente.
- La consulta de solo lectura confirma el alcance: cada docente original tiene rol docente, un establecimiento ficticio distinto y un solo curso asignado. En caso de aprobar identidades nuevas, se conservarán las originales, historial y producción; las nuevas deberán tener permisos mínimos equivalentes y no privilegios administrativos. La prueba HTTP deberá vincular las nuevas sesiones a sus propios registros sintéticos.
