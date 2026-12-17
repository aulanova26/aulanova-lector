# Lectovía · Acceso por sesión · 17 de diciembre de 2026
El método accesos() del conector S consulta lectovia_contextos_v() sin enviar un identificador de usuario. El servidor obtiene la identidad de la sesión mediante J. El cliente verifica que corresponda al usuario autenticado y separa perfiles disponibles y pendientes de segundo factor. La interfaz debe solicitar accesos al entrar y tras completar MFA, vaciar paneles al cerrar sesión y bloquearlos si la consulta falla. Estos perfiles sirven para navegación. Cada operación mantiene sus controles de servidor.

Las pruebas SQL se ejecutaron en PostgreSQL local con identidades y sesiones sintéticas, primero para la función interna y después para la pública. Las pruebas del SDK usaron respuestas HTTP simuladas. Pasaron 35 resultados Node, además de la prueba de reversión, recuperación y recorrido HTTP local. No se probó un segundo factor físico ni se configuró el servicio remoto.

Pendiente de cierre U/V: entorno Supabase aislado, migraciones compatibles, cuentas ficticias independientes, interfaz de inicio, recuperación, MFA y prueba de cierre/revocación entre dispositivos. No aplicar propuestas de laboratorio al proyecto activo.
