# Validación remota — Etapa Y (27-12-2026)

## Despliegue
Autorización explícita del propietario y confirmación de Supabase. Exclusivamente `lectovia-pruebas` (laboratorio). El proyecto original, demo y rama de producción no se alteraron; no se contrataron recursos de pago.

- Respaldo lógico privado en los archivos del proyecto: filas de las cinco tablas W, definiciones/ACL de funciones, políticas, referencias de ocho cuentas ficticias; **no** incluye credenciales de Auth, hashes ni configuración completa de Supabase. Se verificó la reconstrucción local de las 5/5 tablas con filas equivalentes.
- SQL exacto aplicado: [esquema-y-revisado.sql](esquema-y-revisado.sql), SHA256 `9edf0cb42c7f85d25fcf60bb12d19e259adba9c259c6f8a14cb0288f8bd5e29e`. Retirado el grant intermedio INSERT, acotadas las revocaciones a relaciones nombradas, guardas exactas y aserciones de RLS/ACL. Prueba local sobre copia de las filas ficticias y suite 7/7 aprobadas.
- Migración Supabase registrada: `20261227191850 lectovia_evaluaciones_piloto_y_revisada`. Resultado confirmado: 24 tablas públicas, 24 con RLS, 0 concesiones directas anónimas/de escritura de autenticados en tablas/vistas, 0 RPC Lectovía públicos con definer o ejecución anónima.
- Cuentas anteriores conservadas: 8 Auth, 8 perfiles, 2 colegios, 5 membresías, 1 cuenta profesional, 1 cuenta central. Cero sesiones.

## Semilla ficticia
Ejecutado `semilla-y.sql`: 3 estudiantes institucionales (dos de A y uno de B), 1 profesional, 2 cursos, 3 matrículas, 4 asignaciones de curso, 1 asignación PIE, 2 períodos, 1 instrumento original, 2 licencias ficticias de tarifa cero y 2 decisiones de autorización de audio. No hay datos de estudiantes reales. Cero evaluaciones grabadas o remitidas en esta etapa.

## Pruebas reales del motor remoto
- 8/8 identidades ficticias sin sesión válida fueron rechazadas por las consultas de historial y no pudieron leer estudiantes/evaluaciones, aunque se simularan reclamos de AAL2 y metadatos de administrador. SQL transaccional, revertido; no se crearon sesiones Auth.
- Función real del motor PostgreSQL, con 10 palabras alcanzadas, un error y 30 segundos, devuelve 18 PCPM y 90% de precisión. No se afirma que se haya guardado una evaluación autenticada.
- Asesores: seis avisos informativos RLS sin política (tablas deliberadamente cerradas frente al cliente); advertencia preexistente sobre protección de contraseñas filtradas deshabilitada. Revisar antes de producción, sin habilitar servicios de pago.
- Storage permanece sin buckets; no se ejecutó la migración `audio-y.sql`.

## Siguiente paso
Probar con inicio real (credenciales de laboratorio temporales, nunca en Git), guardado de evaluación institucional y profesional, historial y separación A/B/PIE. Antes de audio, revisar/autorizar de forma separada `audio-y.sql`, definir servicio confiable de confirmación binaria y verificar Storage en el entorno aislado. No publicar el piloto ni usar alumnos reales hasta concluir dispositivos y seguridad.
