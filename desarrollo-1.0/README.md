# Lectovía 1.0 — desarrollo (inicio 2026-12-13)

Estado: en construcción. No es una versión publicada ni certificada. Base de código: main 6ee178f18d92516294481af6bd0173655b751316 (véase historial Git para la referencia efectiva). La rama RC anterior se conserva y sus cambios se revisarán individualmente.

## Entornos
- Demo: repositorio web independiente; no cambiar sus credenciales, rutas, archivos ni despliegue.
- Desarrollo: esta rama; pruebas locales con datos ficticios. Nunca conectar el frontend de desarrollo a datos reales.
- Producción: un proyecto Supabase comercial multiinstitucional, pendiente de contratación, configuración y aceptación. Cloudflare para alojamiento HTTPS. Los dominios se habilitarán tras pruebas. El repositorio es público: no guardar secretos, datos personales, grabaciones ni informes.

## Alcance v1.0
Conservar gestión de cursos, estudiantes, matrículas, evaluación, historial e informes. Integrar prosodia humana, períodos de marzo/julio/noviembre, instrumentos versionados, errores por tipo, biblioteca de recursos, evaluación con o sin audio y recuperación de guardado. Panel central de establecimientos y licencias con acceso mínimo a datos personales. Roles institucionales por membresía y docente por curso. RLS y Storage privado con validación de pertenencia. Validar métricas también en el servidor; no confiar en el cliente. No requiere IA de voz.

## Orden de implementación
1. Inventario de esquema y copia de seguridad verificable de BD y objetos, por separado.
2. Preparar Supabase local aislado, configurar migraciones reproducibles y datos sintéticos.
3. Validar cambios de prosodia, períodos e instrumentos; evaluar migración sin pérdida de historial.
4. Pruebas negativas de acceso entre colegios/roles, protección de audios, sesiones y permisos.
5. Integrar núcleo y UI, informes, QR, carga CSV, administrador general.
6. Pruebas de restauración, red interrumpida, navegadores y carga; no publicar hasta aprobar.
7. Contratación y despliegue comercial; datos reales solo con autorizaciones y revisión normativa.

## Pruebas iniciales
Desde la raíz del repositorio, con Node.js moderno:
`node desarrollo-1.0/evaluacion.test.mjs`
Núcleo independiente, todavía no conectado a la aplicación. El límite de 60 segundos y la escala de prosodia 1–3 se conservan como supuestos del protocolo vigente, sujetos a validación pedagógica. Sin palabras, precisión no aplicable (null), PCPM cero. No se implementa aún clasificación detallada de errores.

Objetivo de capacidad: 5–10 colegios inicialmente y crecimiento hacia 50; sujeto a pruebas de rendimiento.
