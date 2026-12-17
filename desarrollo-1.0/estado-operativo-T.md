# Lectovía · Registro operativo T
16 de diciembre de 2026 · develop/lectovia-1.0 · Base S 731bae9

**Decisión de salida.** Apto para pruebas internas con datos ficticios. Pendiente para uso con estudiantes. No se ha publicado la aplicación integrada.

## Evidencia y límites
- 33 resultados aprobados por Node al ejecutar los archivos de prueba de la carpeta y etapa-s salvo persistencia-http-n.test.mjs, ejecutado aparte. Algunos archivos agrupan múltiples comprobaciones.
- PostgreSQL 17.12 local. Esquemas y pruebas hasta T, recuperación en otra base del mismo clúster, comparación de huellas, revocación posterior y recorrido HTTP N/O/P aprobados. Transporte local psql en copias de prueba en lugar de Docker. Audio sintético, sesiones y catálogo Storage simulados. No demuestra restauración de archivos ni ejecución de Actions.
- T añade la función lectovia_reservar_audio_t con permisos del solicitante y el método reservar del conector S. La función delega en L y aplica las políticas existentes. Probados permisos anónimos, consentimiento ausente, cuenta ajena, tamaño máximo excedido, reintento y rutas de las dos modalidades. El SDK se probó con respuestas de red simuladas, incluido el rechazo de una reserva de otra evaluación.
- Supabase en lectura de metadatos. Diez tablas públicas, incluida grabaciones. Sin los dos buckets nuevos, tablas de audio K ni función T. No se verificó equivalencia de cada columna, índice o política del esquema actual. Sin rama de prueba detectada. Ningún cambio remoto en Supabase.
- Revisión de código de los paneles y del piloto. Pendiente recorrido visual completo con usuarios de prueba en dispositivos físicos.

## Orden de implementación y criterios de aceptación

|Prioridad|Área y avance actual|Qué debe comprobarse para cerrar|
|---|---|---|
|1|Entorno y datos. Existen tablas previas y propuestas SQL de laboratorio.|Preparar entorno independiente, comparar esquema y políticas, ensayar migración reversible sobre datos sintéticos y recuperación. No ejecutar fixtures ni la cadena completa de propuestas sobre el proyecto activo.|
|1|Acceso. Conector de sesión separado de las pantallas.|Reemplazar selector ficticio por Auth en el piloto aislado. Probar ingreso, recuperación, vencimiento, cierre y revocación. Verificar roles con dos colegios y un profesional. Docente restringido a evaluación y corrección propia autorizada.|
|1|Administración. Paneles y reglas con ejemplos.|Conectar alta de colegio, usuarios, curso, matrícula, asignaciones, año, calendario y autorizaciones. Verificar búsqueda del estudiante y separación entre cursos, colegios y cuentas profesionales.|
|1|Evaluación. Banco de 40 textos, cinco por nivel de 1° a 8°, métricas, calidad, prosodia, historial y rectificación probados por componentes.|Guardar desde interfaz integrada, reabrir en otra sesión, rectificar conservando original y comprobar que un reintento no duplica. Probar rechazo sin acceso y explicar al docente qué sucede si pierde conexión.|
|1 si hay audio|Grabación. Captura simulada, reserva, almacenamiento temporal y recuperación local.|Crear buckets privados por API en pruebas, validar políticas y consentimiento vigente. Verificar bytes y huella en servicio confiable, confirmar, reproducir, revocar, eliminar y reconciliar cargas interrumpidas. Probar respaldo separado. Mantener desactivado el micrófono real hasta cerrar el circuito.|
|1|Privacidad y operación.|Acordar acceso, plazos de conservación, exportación al colegio, borrado y tratamiento de respaldos. No se ha fijado un plazo ni habilitado reutilización para IA. Ensayar atención de incidentes, respaldo y reversión antes de operar.|
|2|Informes. Individual imprimible en piloto y biblioteca separada con 32 enlaces de Drive.|Integrar formato final, meta, observación, recomendación y QR después de calidad. Abrir los 32 destinos sin sesión. Cotejar informes por curso, cobertura, gráficos e impresión con evaluaciones rectificadas.|
|2|Uso real y publicación.|Probar PC, iPhone y tablet, permisos de micrófono denegados, interrupción, navegación, impresión y cierre en equipo compartido. Aceptación docente con datos ficticios antes de habilitar app.lectovia.cl. Mantener demo independiente.|

## Repetición
En desarrollo-1.0, instalar dependencias con npm ci --ignore-scripts --prefix etapa-s. Ejecutar en Bash con Node 24:

```bash
node --test $(ls *.test.mjs | grep -v persistencia-http) etapa-s/*.test.mjs
bash ejecutar-laboratorio.sh
```

El segundo comando requiere Docker. La prueba T hace rollback de sus datos. Para conectar S se necesita una reserva devuelta por el servidor. Un resultado pendiente permite subir sin sobrescribir. Un resultado confirmado no debe volver a subirse. La subida por sí sola no confirma el archivo.
