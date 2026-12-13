# Modelo de datos Lectovía 1.0 — propuesta A

Fecha: 2026-12-13. Estado: borrador versionado, no aplicado. La propuesta se apoya en las diez tablas existentes; agrega cuatro y amplía cursos/evaluaciones. No se elimina información histórica.

| Entidad | Finalidad | Acceso previsto |
|---|---|---|
| periodos_evaluacion | Tres cortes institucionales y evaluaciones adicionales, por año y colegio | Lectura por membresía |
| instrumentos_lectores | Texto común, nivel, código y versión | Lectura de publicados |
| evaluaciones.prosodia | Cinco criterios docentes, 1–3 o null (no evaluado) | Políticas vigentes de evaluación |
| evaluaciones.modalidad_audio | Histórico, con o sin grabación | Políticas vigentes |
| errores_lectura | Eventos individuales, posición y tipo | Lectura de cursos autorizados |
| autorizaciones_audio | Historial de decisión de grabación | Administrador/coordinador del colegio |

Las nuevas tablas no permiten escritura directa de usuarios autenticados. Las operaciones administrativas se implementarán en backend con autorización específica. Los instrumentos publicados deben ser inmutables (nueva versión en vez de editar); falta imponerlo en backend/base. Los períodos se relacionan por colegio y año con el curso; los registros históricos conservan referencias nulas.

## Decisiones y límites
- No asumir que una evaluación antigua sin audio es un fallo ni asignarle un período automáticamente.
- La escala 1–3 de prosodia recupera la propuesta anterior; null significa no observado, nunca una puntuación cero.
- La autocorrección se registra sin penalizar el PCPM según el criterio acordado. El cálculo de errores detallados y casos de inserción deben unificarse con el protocolo pedagógico.
- Registrar autorización no equivale a impedir grabaciones: antes de producción deben cambiarse las políticas de Storage y grabaciones y validar vigencia, revocación, sesión y rol. Denegar nuevas grabaciones sin autorización válida. No inventar autorización histórica.
- El campo modalidad_audio no cambia por sí mismo el cronómetro ni el flujo de guardado.
- El servidor deberá validar y recalcular métricas; limitar escrituras directas de evaluaciones y preservar historial de correcciones.
- Falta la estrategia de ciclo de vida de grabaciones, licencias, identidad institucional, auditoría de cambios, panel central y relación de recursos seleccionados.
- No exponer claves secretas ni datos reales en el repositorio público.

## Orden de aplicación (solo local)
1. Extraer esquema DDL, roles, funciones, políticas, índices y restricciones; configurar Supabase CLI y entorno aislado.
2. Restaurar estructura con datos sintéticos. No clonar registros ni audio real.
3. Revisar el SQL de propuesta A; ejecutar en copia local, no en el proyecto remoto.
4. Ejecutar comprobaciones de catálogo y pruebas de integración; validar métricas, seguridad entre colegios, integridad y reversión.
5. Resolver advertencias de seguridad y crear migraciones con la CLI, en orden reproducible.
6. Revisión independiente, pruebas de restauración, aprobación y recién después preparar producción.

Referencias: https://supabase.com/docs/guides/api/securing-your-api y https://supabase.com/docs/guides/storage/security/access-control
