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

## Verificaciones posteriores

La muestra ficticia se descargó desde el dashboard administrativo de Storage. El validador local validarWavP aceptó sus 11.244 bytes y la comparación fue idéntica byte a byte a muestraWavP(). Esta comprobación es manual y privilegiada: no prueba descarga como docente ni reemplaza un servicio confiable.

En una consulta SQL con SET LOCAL ROLE anon, storage.objects mostró 0 objetos del bucket institucional, frente a 1 como administrador. Es una prueba RLS SQL, no una prueba HTTP ni una cobertura completa de permisos.

El registro sigue pendiente; no se ejecutó la confirmación. Faltan servicio de validación y confirmación, pruebas de acceso entre usuarios y ciclo de descarga/revocación. No usar voces reales ni desplegar a producción.

Una solicitud HTTP sin sesión, desde incógnito, a la ruta pública construida a partir del objeto ficticio existente devolvió 404 (NoSuchBucket) y no entregó el WAV. Esto comprueba solo esa ruta pública; no prueba las rutas autenticadas, enlaces firmados ni revocación.

Una consulta SQL de solo lectura bajo authenticated, con claims construidos a partir de una sesión vigente de docente.a ficticio, devolvió identidad y sesión válidas, 1 metadato visible y 0 objetos visibles en el bucket institucional. Esto es coherente con el estado pendiente, pero no equivale a HTTP autenticado, a una prueba entre usuarios ni a una prueba tras confirmar el audio. La emulación inicial con solo sub no incluía session_id y no era una sesión válida.
