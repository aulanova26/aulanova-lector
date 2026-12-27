\# Validación autenticada de Etapa Y — 2026-12-27



Proyecto lectovia-pruebas; datos ficticios. Producción intacta.



Acceso docente y guardado remoto correctos: A-01, 28 palabras/60 s, 1 error, 27 PCPM y 96,4 %. El historial mostró esa evaluación del 10-03-2027, Fluida y revisión 0.



Audio: un intento con WAV sintético sin voz devolvió HTTP 404 en la RPC de reserva. No se confirmó reserva ni carga. El README identifica audio-y.sql como candidato no desplegado y exige verificación por un servicio confiable.



Se corrigió el estado de error de la tarjeta y se añadió una regresión simulada. Tras compilar: 10/10 pruebas locales aprobadas (Chrome y PGlite). Esto no valida Storage real.



\## Actualización: audio remoto en pruebas



Tras autorización específica, audio-y.sql se aplicó solo en lectovia-pruebas con RLS. La tabla privada de eventos tiene RLS y SELECT denegado a anon y authenticated; el SQL refleja esa defensa.


Dos buckets son privados y limitados a WAV de 1.920.044 bytes; se observaron siete políticas de Storage. Un nuevo intento autenticado con WAV sintético creó una reserva y un objeto vinculado, ambos con metadatos de 11.244 bytes y audio/wav. El registro sigue pendiente y confirmado=false.

Esto no valida el binario ni confirma disponibilidad. Faltan el servicio confiable de verificación y confirmación y pruebas negativas autenticadas contra Storage real. No usar datos reales ni desplegar a producción.

Tras el ajuste RLS, npm test aprobó 10/10 con Chrome y PGlite. HTTP y Storage en esas pruebas son simulados.
