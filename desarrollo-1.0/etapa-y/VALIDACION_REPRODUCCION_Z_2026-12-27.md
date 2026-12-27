# Lectovía — Cierre de reserva vencida y reproducción privada
Fecha: 27-12-2026. Solo proyecto lectovia-pruebas, rama develop/lectovia-1.0.

## Reserva anterior: resuelta en Supabase real
- La única reserva institucional anterior estaba vencida y sin confirmación. El WAV era la muestra artificial reproducible de 11.244 bytes (sin voz). El MD5 de la muestra generada coincide con el ETag de Storage; anteriormente se verificó la igualdad binaria.
- Se esperó más de 15 minutos desde su expiración, se marcó eliminación pendiente con registro de auditoría por mantenimiento, y se retiró exclusivamente el archivo WAV mediante el panel de Storage (confirmación "Successfully deleted 1 file(s)"). No se modificó directamente storage.objects.
- Se llamó a la función privada de cierre de borrado, que comprobó la ausencia del objeto. Estado final eliminado, sin haberlo confirmado manualmente. Se conservó la evaluación ficticia A-01 (27 PCPM / 96,4 %), y tres eventos de auditoría de la reserva.
- Comprobación posterior: 0 audios WAV, 0 reservas pendientes, 1 reserva cerrada, 1 objeto de 0 bytes que Storage creó como marcador de carpeta vacía (no es audio), 2 buckets privados, 1 evaluación, 8 cuentas ficticias, 0 sesiones. Ninguna voz real ni otro objeto borrado. La muestra se puede regenerar de manera idéntica.
- La nueva reserva queda habilitada para la evaluación anterior cuando el docente ficticio se autentique. No se afirma que exista una grabación confirmada nueva.

## Reproducción en el piloto
- Historial: columna Audio, botón Escuchar únicamente para registros confirmados y visibles por RLS.
- No se generan enlaces públicos ni firmas compartibles. El SDK descarga con JWT en el bucket privado, valida ruta, formato, tamaño y contenido WAV; reconsulta metadatos y contexto antes de entregar el Blob. El navegador conserva un único reproductor temporal, revoca su URL local al cerrar, cambiar alumno/perfil, actualizar historial, ocultar página, finalizar sesión o transcurrir 120 segundos.
- Disponibilidad determinada por las tablas de audio confirmadas, no por el campo histórico modalidad_audio guardado al crear la evaluación. No se alteran resultados de evaluación.
- No es posible recuperar bytes ya entregados a un usuario autorizado mediante revocación del servidor; el control se aplica en cada nueva descarga y el piloto limita la vida del reproductor local.
- 17/17 pruebas Node/PGlite aprobadas: incluye recuperación con JWT, audio no confirmado no visible, ruta/aislamiento, contenido corrupto y revocación entre descarga y entrega. Compilación aprobada.
- Prueba Chromium actualizada (fallo de confirmación, reintento, reproducción y cierre del Blob); continúa pendiente ejecución en navegador por falta del binario en este entorno de comandos.

## Ensayo HTTP remoto
- Se preparó un ensayo temporal restringido al rol administrativo, pero no se ejecutó: la opción de ampliar credenciales administrativas y el acceso a claves secretas fueron bloqueados por el control de seguridad. No se desactivó la verificación JWT, no se copiaron claves, no se cambiaron contraseñas, no se generaron sesiones ni se amplió acceso. La función temporal fue retirada; el listado de Supabase confirma que solo permanece lectovia-confirmar-audio-z ACTIVE (v1, verify_jwt=true).
- Alternativa propuesta: prueba-http-audio-z.mjs, con inicio de sesión normal de las dos cuentas ficticias existentes y clave publicable. Lee cuentas desde entrada estándar privada, no imprime sesiones ni contraseñas, cierra exclusivamente sus propias sesiones. No necesita una clave de administración. No fue ejecutada sin credenciales de prueba.
- Ejecutar cuando se disponga de las credenciales ficticias por vía segura: reserva/carga/confirmación/descarga auténtica de A, acceso denegado de B y revocación tras cierre. Repetir luego con el perfil profesional y consentimiento ficticio autorizado.
- Advertencias Supabase: la misma protección de contraseñas filtradas desactivada; no se detectaron advertencias nuevas. Pendiente reconciliar el registro de la migración antigua audio-y (ya aplicada, no ejecutar de nuevo). Producción no se modificó.
