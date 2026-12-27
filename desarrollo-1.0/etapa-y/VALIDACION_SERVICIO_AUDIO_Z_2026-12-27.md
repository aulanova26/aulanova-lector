# Lectovía — Etapa Z: servicio de confirmación de audio
Corte: 27-12-2026, laboratorio lectovia-pruebas. Rama develop/lectovia-1.0. Producción y main no intervenidos.

## Instalación efectuada
- Migración registrada por Supabase: lectovia_puente_audio_servicio_z. No reintenta la antigua migración audio-y ni modifica evaluaciones u objetos.
- Edge Function lectovia-confirmar-audio-z, versión 1, ACTIVE, verify_jwt=true.
- Código: servicio-audio-z/puente-z.sql, handler.mjs, index.ts. El único RPC nuevo público es SECURITY INVOKER y exclusivo del rol service_role. Su función auxiliar es SECURITY DEFINER dentro de privado, sin EXECUTE para anon/authenticated.
- El servidor valida el JWT con Auth, comprueba sesión vigente, titular de reserva, autorización de voz, ruta canónica, descarga binaria con límite de tamaño, WAV PCM mono 16 kHz/16 bits (hasta 60 s) y SHA-256 del mismo archivo solicitado. Vuelve a comprobar sesión, permisos, consentimiento, expiración y catálogo al confirmar bajo bloqueo SQL. No acepta una mera declaración de formato/tamaño del cliente.
- El cliente del piloto ahora reserva, carga sin sobrescribir, llama al servicio y solo presenta éxito cuando el servidor confirma el identificador, la evaluación, bytes y hash. Si la carga ya existía puede reintentar la confirmación del mismo contenido; una reserva vencida se mantiene cerrada. No captura voces reales aún.

## Evidencia verificable
- Pruebas Node y PGlite local: 16/16 aprobadas, comando `node --test sesion-y.test.mjs servicio-audio-z.test.mjs laboratorio.test.mjs`. Incluye validación binaria, rechazo de archivo falso/truncado/grande, hash distinto, sesión caducada/revocada, aislamiento institucional/profesional, consentimiento revocado, idempotencia y rechazo de llamada directa por cliente.
- Compilación del piloto con `node build.mjs`: aprobada.
- Prueba de Chromium actualizada para error inicial/reintento/confirmación, pero no ejecutada con éxito: el ejecutable Chromium del entorno no está instalado en la ruta de su lanzador. Repetir `CHROMIUM_PATH=/ruta/chromium node --test browser.test.mjs` con un navegador operativo.
- HTTP real: OPTIONS 204 con CORS; POST sin sesión 401; JWT inválido 401; clave publicable sin JWT 401 (SESION, respuesta del handler); RPC directo con clave publicable 401 (permission denied).
- Auditoría SQL en Supabase: ambos RPC deniegan EXECUTE a anon/authenticated y lo permiten a service_role; no se detectaron advertencias nuevas (sigue la advertencia previa de contraseñas filtradas desactivada).
- El WAV sintético previo sigue pendiente con reserva vencida: no se modificó ni se confirmó manualmente.

## Pendiente siguiente
1. Prueba HTTP real integral con sesión ficticia (reserva nueva, carga, hash, confirmación, descarga). No hubo credenciales de cuenta de prueba disponibles para este turno y no se restablecieron contraseñas ni se fabricaron tokens.
2. Resolver la reserva vencida anterior con procedimiento de eliminación/reconciliación por API Storage y nueva reserva; no modificar directamente storage.objects ni fingir confirmación. Mantener el archivo hasta decidir la limpieza controlada.
3. Reproducción privada del audio confirmado en el historial, pruebas reales entre colegios, perfil profesional y revocación; prueba Chromium escritorio/móvil/tablet.
4. Reconciliar registro de migración previa de audio, mantener acceso no público y no liberar voces reales hasta completar comprobaciones.
