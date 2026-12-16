# Lectovía · Registro de validación R
16 de diciembre de 2026 · Rama develop/lectovia-1.0 · Base 3892ce2a438fa68404bc18c573a63d767b3146c8

## Resultados locales
PostgreSQL 17.12 en loopback, con contraseña efímera y datos sintéticos. Se ejecutaron dos ciclos desde bases vacías. Cada ciclo incluyó los 34 scripts del bucle de ejecutar-laboratorio.sh y semilla-recuperacion-M.sql. Se sustituyó únicamente en copias locales el transporte Docker por psql local, con comprobación de host, puerto y nombre de laboratorio. El servidor del repositorio sigue exigiendo Docker.

- M. pg_dump y pg_restore sobre una segunda base del mismo clúster, con roles compartidos. Coincidieron las huellas y el esquema. Pasaron las pruebas de recuperación y revocación posterior. No cubre archivos externos ni recreación de roles en un clúster nuevo.
- N y O. Pasaron las pruebas HTTP de ambas modalidades, métricas, reintentos, aislamiento, revocación de sesión simulada, historial, rectificación, conflicto de versión, permisos PIE e informe actualizado.
- P y Q. Primer ciclo con tono WAV generado. Segundo ciclo con WAV producido por el micrófono simulado de Chromium, cambiando un byte en una copia para verificar el rechazo de sustitución. Pasaron la comprobación de consentimiento, el reintento con respuesta perdida, la descarga idéntica byte a byte y la eliminación del archivo conservando la evaluación. Archivos en directorio local temporal y catálogo Storage simulado.
- Seis pruebas Node aprobadas. Quedan incluidas al iniciar el script del laboratorio. Para repetir la suite estándar con Docker y Node desde desarrollo-1.0, ejecutar bash ejecutar-laboratorio.sh. La segunda variante con Chromium fue una comprobación local adicional.

## Continuidad
Pendientes de verificación independiente la ejecución en GitHub Actions, Auth y Storage privados en un entorno de prueba Supabase separado, y los dispositivos físicos. Mantener las pruebas con datos ficticios. No se desplegaron cambios en producción.
