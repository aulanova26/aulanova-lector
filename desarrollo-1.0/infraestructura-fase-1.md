# Lectovía 1.0 — infraestructura, fase 1 (propuesta)
Fecha: 2026-12-15. Entorno: laboratorio aislado. Ningún cambio remoto.
## Decisión de arquitectura provisional
Un proyecto Supabase de producción, con Supabase Auth para identidad, PostgreSQL para datos y Storage privado para audio; un proyecto de pruebas separado antes de aplicar migraciones reales. No confundir el acceso de invitados a las demos estáticas con autenticación de producción. Un usuario puede tener una membresía institucional y, separadamente, una cuenta profesional. No compartir registros entre ambas modalidades automáticamente.
## Estado verificado
Consulta de metadatos (solo lectura): esquema público existente con establecimientos, perfiles, usuarios_establecimientos, cursos, estudiantes, docentes_cursos, matrículas, evaluaciones, grabaciones y recursos_pedagogicos. No se consultaron filas de alumnos ni audios.
Propuestas A–E del laboratorio no equivalen a migraciones desplegadas. F incorpora cuatro tablas profesionales independientes, claves compuestas para impedir referencias entre propietarios, métricas generadas y RLS con lectura de cuenta activa. Identidad vinculada al perfil: verificar previamente su FK con auth.users. La autorización depende del estado y membresía en base, no del rol que el usuario elija en interfaz ni de user_metadata.
## Puertas de control antes del piloto
1. Confirmar inventario de políticas y privilegios, respaldo restaurable y entorno aislado; mapear esquema histórico a modelo objetivo sin alterar datos. No contratar recursos ni desplegar sin autorización.
2. Actualizar alcance institucional: coordinación por curso, PIE por estudiante, matrícula vigente, acceso histórico autorizado y revocación efectiva. Revisar todas las políticas permisivas, no solo agregar nuevas.
3. Definir RPC transaccionales para alta, cupo, evaluación con idempotencia, cálculo en servidor, instrumento inmutable y publicado, marcas, prosodia, apoyos y rectificación por versiones. No aceptar métricas del cliente ni editar originales. Verificar identidad autenticada en cada operación.
4. Integrar Auth mediante invitaciones y verificación de correo, recuperación, MFA según rol, revocación y sesiones. Solo clave publicable en frontend. Nunca secreto de servicio.
5. Storage privado: consentimiento/base jurídica, acceso por alcance, límites de tamaño, URLs temporales, borrado autorizado y respaldo separado. Probar navegador real, flujos offline, restore y aislamiento entre cuentas y establecimientos.
6. Aprobación pedagógica del banco y revisión legal/privacidad antes de datos reales. Demos anteriores intactas.
## Fuentes técnicas
https://supabase.com/changelog.md
https://supabase.com/docs/guides/database/postgres/row-level-security
## Validación F
Ejecutar ejecutar-laboratorio.sh en PostgreSQL 17 desechable. F no es una migración CLI registrada. Sin permisos directos de escritura autenticada. Las pruebas de PostgreSQL no certifican Auth, Storage ni la configuración real de Supabase.
