# Lectovía 1.0 — M: preparación de recuperación

## Ensayo automatizado
- Un PostgreSQL 17 sin red crea esquema A–L y datos ficticios, incluidos metadatos simulados de audio.
- El runner produce un dump lógico temporal, restaura en otro PostgreSQL 17 sin red y compara esquema, RLS, ACL, roles del fixture, huellas SHA-256 de filas y estado de secuencias.
- Prueba el acceso legítimo, aislamiento entre propietarios y establecimientos, conservación del historial, y audio revocado. Después reaplica una revocación posterior al snapshot mediante un evento sintético independiente.
- No se conserva el dump: el runner elimina ambos contenedores, volúmenes y temporales.

## Requisitos operativos pendientes (producción no autorizada)
1. Definir frecuencia, retención, RPO y RTO con el responsable; propuesta inicial RPO <=24 h, RTO <=8 h, a validar considerando volumen, recursos y contrato. No son garantías ni se contrata servicio.
2. Mantener los respaldos cifrados, con acceso mínimo y separado de credenciales de producción; probar restauración periódica en entorno aislado y registrar únicamente resultado, tiempo, versión y cobertura. Nunca almacenar copias reales en GitHub o la biblioteca de trabajo.
3. Las copias de base de datos de Supabase no contienen los binarios de Storage. Exportar por API autorizada a repositorio privado separado, con inventario de bucket, ruta, hash, tamaño y momento del corte; contrastar con metadatos, detectar ausentes/huérfanos y no reactivar eliminados. No manipular directamente filas del catálogo storage.objects. Fuente: https://supabase.com/docs/guides/platform/backups.
4. Una copia antigua puede retroceder el consentimiento y las sesiones. Mantener un registro externo protegido, verificable y con retención adecuada de revocaciones, restricciones, solicitudes de borrado y bajas posteriores al corte. Si no se puede verificar el registro, mantener acceso a audios bloqueado. Simular evento externo no equivale a implementarlo.
5. Restaurar inicialmente en cuarentena sin acceso público. Reconciliar archivos, revocaciones y sesiones; volver a validar roles, permisos, licencias, RLS, integridad y pruebas de ambas aplicaciones. Invalidar sesiones antiguas y exigir autenticación nueva antes de volver a habilitar. Revisar las credenciales no incluidas en el dump.
6. Si una grabación no coincide con el inventario autorizado, no servirla. El historial pedagógico permanece disponible según permiso.
7. Abrir el servicio únicamente tras revisión humana de los resultados, con plan de reversión y aprobación explícita de intervención en producción.

Este procedimiento no automatiza backups reales ni restaura Supabase remoto. Las copias de archivos reales, el journal externo y el ensayo de recuperación con Auth/Storage reales quedan pendientes.
