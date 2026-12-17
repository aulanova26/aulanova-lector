# Lectovía · Etapa U · 17 de diciembre de 2026

## Alcance
Comparación de metadatos públicos del proyecto activo y del laboratorio PostgreSQL 17.12 al cierre T. No se copiaron registros del proyecto. El servicio remoto permanece sin cambios.

|Comprobación|Resultado|
|---|---|
|Tablas públicas ordinarias|10 en el proyecto, 28 en laboratorio, 9 comunes|
|Solo en el proyecto|recursos_pedagogicos. Conservar la tabla y sus vínculos.|
|Solo en laboratorio|19. Revisar dependencias antes de promover cada una.|
|Campos en tablas comunes|15 exclusivos del proyecto y 10 exclusivos del piloto. Los tipos compartidos coinciden.|
|Diferencias de obligatoriedad o presencia de valor predeterminado|9 campos repartidos entre cursos, establecimientos, estudiantes, evaluaciones y grabaciones.|
|Seguridad por fila|Activa en las diez tablas del proyecto. Contar políticas no demuestra que otorguen el acceso previsto.|

## Ensayo repetible
El ejecutor de laboratorio incluye etapa-u/ensayo.sql. En tablas temporales reconstruye las columnas de evaluaciones y usuarios_establecimientos, añade siete campos de medición y tres de permisos, verifica datos ficticios y revierte todo. Se conservan actividades y nivel_desempeno. La etiqueta historica no presupone que exista audio. Las asignaciones simuladas quedan revocadas hasta revisión, a diferencia del valor activo en la propuesta C. Resolver el procedimiento de reactivación antes de migrar para evitar dejar usuarios sin acceso. No se alteraron cuentas reales.

Para comparar dos entornos autorizados, ejecutar en cada uno psql -XAt -v ON_ERROR_STOP=1 -f inventario.sql y guardar la salida localmente. Usar node comparar.mjs actual.txt piloto.txt. Los pares se muestran en orden actual y piloto. El informe detecta tipo, nulabilidad y existencia de valor predeterminado. No compara expresiones, funciones, índices, claves externas ni semántica de políticas. No publicar inventarios de clientes.

## Siguiente verificación
1. Preparar Supabase aislado sin datos de estudiantes. Confirmar coste antes de crear recursos.
2. Revisar restricciones, políticas y privilegios de los dos esquemas. Construir migraciones independientes de las semillas y fixtures. No aplicar los scripts de laboratorio al proyecto activo.
3. Ensayar respaldo, transición y recuperación completa con usuarios de prueba. Validar acceso por rol y colegio, sesión revocada, conservación de recursos y descarga privada.
4. Conectar inicio de sesión al piloto solo tras validar los permisos anteriores.

Resultados locales: ensayo U, 33 resultados Node, restauración del esquema y datos de laboratorio y recorrido HTTP de persistencia, historial y audio simulado aprobados. Queda pendiente la prueba remota de Auth y Storage.
