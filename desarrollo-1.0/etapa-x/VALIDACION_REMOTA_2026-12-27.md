# Etapa X — Acta de validación real (27-12-2026)

## Entorno y límites

Exclusivamente proyecto Supabase aislado `lectovia-pruebas`, organización AulaNova, rama `develop/lectovia-1.0`. No se modificó el proyecto original, ni el sitio/demo publicado, ni se incorporaron estudiantes, datos escolares o recursos de pago.

Se crearon ocho usuarios sintéticos con correo reservado `@lectovia.invalid` mediante Auth, confirmados sin enviar mensajes. Se asignaron ocho perfiles, dos establecimientos ficticios, cinco membresías institucionales, una cuenta profesional activa y una cuenta central administrativa. Una cuenta sin rol quedó sin acceso. El script de semilla aplicado está en `datos-ficticios-x.sql`; exige exactamente el conjunto ficticio de cuentas y tablas inicialmente vacías.

## Pruebas reales mediante el cliente Supabase

| Cuenta ficticia | Resultado de autenticación/contexto | Reutilización de token tras cierre |
| --- | --- | --- |
| admin.a | Administrador A, bloqueado hasta MFA | Rechazada |
| coordinador.a | Coordinador A | Rechazada |
| docente.a | Docente A | Rechazada |
| evaluador.a | Evaluador A | Rechazada |
| docente.b | Docente B | Rechazada |
| profesional | Profesional | Rechazada |
| central | Administrador central, bloqueado hasta MFA | Rechazada |
| sinperfil | Sin acceso asignado | Rechazada |

**8/8 aprobadas**: ingreso real con contraseña, consulta RPC de contextos, selección no autorizada rechazada, revalidación y cierre de sesión; RPC rechazada con el token previo después del cierre. Los identificadores de los colegios A y B fueron distintos y cada miembro de A recibió el mismo colegio A. Se comprobó aislamiento de contextos, no aún el aislamiento extremo a extremo de la evaluación y audios.

**2/2 MFA real aprobado**: administrador institucional y administrador central, mediante TOTP temporal con el SDK oficial. Se comprobó bloqueo en AAL1, enrolamiento y verificación de segundo factor, nivel AAL2 y apertura del contexto correcto. Se retiraron ambos factores temporales al finalizar. La interfaz de enrolamiento/ingreso MFA aún no está integrada.

**8/8 pruebas negativas SQL**: se comprobó para las ocho identidades que una sesión inexistente, aun con reclamos de AAL2 y metadatos de administrador, no autoriza la consulta de contextos. También se verificó el bloqueo de la ejecución anónima y del acceso directo a las tablas. Estas simulaciones SQL se revirtieron.

**7/7 pruebas unitarias** del controlador `control-acceso.test.mjs`, ejecutadas nuevamente.

Control posterior de la base de datos: 8 cuentas confirmadas con inicio real, 8 perfiles, 2 colegios, 5 membresías, 0 sesiones y 0 factores residuales. No se guardan contraseñas, tokens ni secretos MFA en este repositorio.

## Repetibilidad

- Instalar SDK con `npm ci --ignore-scripts --prefix desarrollo-1.0/etapa-s`.
- Los scripts `matriz-remota-x.mjs` y `mfa-remoto-x.mjs` conservan la lógica de las pruebas realizadas, adaptada para recibir credenciales sintéticas temporales por stdin como arreglo JSON de objetos con email y pass. Se verificó su sintaxis. Debe suministrarse, por separado, el ref, URL y clave publicable del laboratorio (LECTOVIA_PRUEBAS_REF, LECTOVIA_PRUEBAS_URL, LECTOVIA_PRUEBAS_CLAVE). No guardar las credenciales ni el JSON en el repositorio. Si no se dispone de credenciales de laboratorio, utilizar el procedimiento de Auth para restablecer únicamente las cuentas ficticias.
- Ejecutar los scripts exclusivamente contra el entorno aislado, nunca el proyecto original. No se requiere clave de servicio.
- El resultado MFA fue verificado con un cliente SDK separado del controlador de pantalla.
- No se da por probada la revocación entre dispositivos, el acceso a registros de evaluación/audio ni las pantallas reales en PC, teléfono y tablet.

## Siguiente etapa

Integrar la interfaz de acceso del piloto (inicio de sesión, perfiles, MFA y recuperación), validar sesión y permisos en pantalla, y luego conectar de forma incremental las evaluaciones reales, historial y audios al esquema aislado. Probar con datos ficticios y conservar la demo/producción sin cambios.
