# Inventario de esquema existente — 2026-12-13

Instantánea documental de metadatos de las tablas public. No es un respaldo SQL ni una migración ejecutable. No incluye datos de estudiantes, configuración privada, políticas completas, funciones ni credenciales. RLS habilitada no equivale a seguridad verificada.

## public.establecimientos

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| nombre | text | No |
| rbd | text | Sí |
| comuna | text | Sí |
| activo | boolean | Sí |
| creado_en | timestamp with time zone | Sí |

## public.perfiles

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| nombre | text | No |
| creado_en | timestamp with time zone | Sí |

## public.usuarios_establecimientos

RLS: habilitada. Clave primaria: usuario_id, establecimiento_id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| usuario_id | uuid | No |
| establecimiento_id | uuid | No |
| rol | text | No |

## public.cursos

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| establecimiento_id | uuid | No |
| nivel | integer | No |
| letra | text | No |
| anio | integer | No |

## public.estudiantes

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| establecimiento_id | uuid | No |
| codigo | text | No |
| nombre | text | No |
| activo | boolean | Sí |
| creado_en | timestamp with time zone | Sí |

## public.evaluaciones

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| establecimiento_id | uuid | No |
| estudiante_id | uuid | No |
| curso_id | uuid | No |
| evaluador_id | uuid | Sí |
| fecha | timestamp with time zone | Sí |
| texto_lectura | text | Sí |
| duracion_segundos | numeric | Sí |
| palabras_leidas | integer | Sí |
| errores | integer | Sí |
| pcpm | numeric | Sí |
| precision_lectora | numeric | Sí |
| calidad_lectora | text | Sí |
| nivel_desempeno | text | Sí |
| observaciones | text | Sí |
| actividades | jsonb | Sí |

## public.grabaciones

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| evaluacion_id | uuid | No |
| establecimiento_id | uuid | No |
| ruta_archivo | text | No |
| formato | text | Sí |
| tamano_bytes | bigint | Sí |
| creado_en | timestamp with time zone | Sí |

## public.recursos_pedagogicos

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| establecimiento_id | uuid | Sí |
| nivel | integer | No |
| actividad | text | No |
| url | text | No |
| activo | boolean | Sí |

## public.matriculas

RLS: habilitada. Clave primaria: id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| id | uuid | No |
| establecimiento_id | uuid | No |
| estudiante_id | uuid | No |
| curso_id | uuid | No |
| fecha_ingreso | date | No |
| fecha_retiro | date | Sí |
| activo | boolean | No |
| creado_en | timestamp with time zone | Sí |

## public.docentes_cursos

RLS: habilitada. Clave primaria: usuario_id, curso_id.

| Columna | Tipo | Admite nulo |
|---|---|---|
| usuario_id | uuid | No |
| establecimiento_id | uuid | No |
| curso_id | uuid | No |
| creado_en | timestamp with time zone | No |

## Pendientes
Obtener y validar esquema DDL completo en entorno local; documentar restricciones, índices, funciones y políticas; versionar migraciones y probar restauración sin datos personales. Conservar tablas existentes y planificar evolución no destructiva de prosodia, períodos, instrumentos, errores, autorizaciones y auditoría. No ejecutar cambios en el proyecto remoto experimental.
