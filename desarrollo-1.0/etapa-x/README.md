# Lectovía 1.0 — Etapa X: control de acceso del piloto

Fecha de preparación: 24 de diciembre de 2026.

## Alcance

El proyecto aislado `lectovia-pruebas` está activo. En la revisión remota de etapa W se comprobaron las cinco tablas de acceso, la migración inicial, RLS habilitada, el bloqueo de ejecuciones anónimas y de acceso directo a las tablas, y el rechazo de la consulta de contextos sin identidad de sesión. Cero cuentas Auth y cero perfiles al iniciar esta etapa. No se modificó ninguna tabla ni el proyecto original durante esta revisión.

El módulo `control-acceso.mjs` recibe una instancia nueva de `sesionS` por ingreso. Solo expone contextos devueltos por el servidor y distingue los perfiles pendientes de segundo factor. Oculta la selección al actualizar, cerrar o fallar; descarta respuestas tardías. Los contextos son navegación, no una autorización de datos: el servidor debe comprobar cada operación.

Siete pruebas unitarias con un conector simulado aprobaron en Node 24. Este controlador aún no está conectado a las pantallas del piloto. No implementa una interfaz de enrolamiento MFA, recuperación de contraseña ni renovación de sesión: estas tareas y las pruebas físicas permanecen pendientes. No equivale a una prueba real de Auth.

## Repetir pruebas locales

Desde la raíz: `node --test desarrollo-1.0/etapa-x/control-acceso.test.mjs`.

## Validar con el servicio real

1. Crear mediante **Authentication → Users → Create new user** del proyecto aislado (sin invitar ni utilizar correos reales) cuentas sintéticas con dominio reservado `.invalid`; confirmar el correo en el entorno de prueba. No insertar usuarios o sesiones directamente en las tablas administradas de Auth.
2. Asignar perfiles de prueba a dos establecimientos ficticios y una cuenta profesional. Las cuentas centrales y administradores deben quedar pendientes de MFA hasta completar el segundo factor. Verificar el aislamiento por colegio y el rol PIE/evaluador.
3. Instalar las dependencias existentes: `npm ci --ignore-scripts --prefix desarrollo-1.0/etapa-s`.
4. En un entorno seguro, suministrar `LECTOVIA_PRUEBAS_REF`, `LECTOVIA_PRUEBAS_URL`, `LECTOVIA_PRUEBAS_CLAVE` (solo clave publicable), `LECTOVIA_PRUEBAS_EMAIL`, `LECTOVIA_PRUEBAS_PASSWORD` y `LECTOVIA_PRUEBAS_PERFIL` (docente, coordinador, evaluador, administrador_mfa, profesional, central_mfa o sin_perfil). No guardar claves, contraseñas ni tokens en Git. Confirmar personalmente que el destino es el proyecto aislado; el programa no puede comprobar el nombre administrativo del proyecto.
5. Ejecutar `node desarrollo-1.0/etapa-x/validar-auth-remoto.mjs` para cada cuenta. Esta prueba valida perfil esperado, actualización y cierre de sesión; no certifica el aislamiento de las operaciones de lectura ni una revocación entre dispositivos.
6. Probar MFA y revocación entre dispositivos. Solo después conectar este controlador a las pantallas y migrar el módulo de evaluación de forma incremental.

**No utilizar datos escolares, ni aplicar los scripts al proyecto original.** No se ha publicado ninguna modificación a producción ni se han creado recursos de pago.
