-- Propuesta B: administración institucional. SOLO copia local aislada.
-- No es migración registrada. Requiere propuesta A y esquema existente.
BEGIN;
CREATE TABLE public.licencias_establecimientos (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
 inicio date NOT NULL,
 fin date NOT NULL CHECK (fin >= inicio),
 cupos integer NOT NULL CHECK (cupos > 0),
 tarifa_clp integer NOT NULL CHECK (tarifa_clp >= 0),
 estado text NOT NULL DEFAULT 'borrador' CHECK (estado IN ('borrador','activa','suspendida','cerrada')),
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id, establecimiento_id)
);
-- Una sola licencia activa por colegio; la renovación se activa mediante transacción de backend.
CREATE UNIQUE INDEX licencias_activa_unica ON public.licencias_establecimientos(establecimiento_id) WHERE estado='activa';

CREATE TABLE public.identidad_establecimientos (
 establecimiento_id uuid PRIMARY KEY REFERENCES public.establecimientos(id),
 nombre_visible text NOT NULL CHECK (length(btrim(nombre_visible)) BETWEEN 1 AND 160),
 color_primario text NOT NULL DEFAULT '#0B3D6E' CHECK (color_primario ~ '^#[0-9A-Fa-f]{6}$'),
 color_secundario text NOT NULL DEFAULT '#00A7B5' CHECK (color_secundario ~ '^#[0-9A-Fa-f]{6}$'),
 logo_ruta text,
 actualizado_en timestamptz NOT NULL DEFAULT now(),
 CHECK (logo_ruta IS NULL OR (split_part(logo_ruta,'/',1)=establecimiento_id::text
 AND logo_ruta ~ '^[0-9a-f-]+/logo[.](png|jpg|webp)$'))
);
-- Solo registro de eventos técnicos mínimos. Sin nombres de estudiantes ni audios.
CREATE TABLE public.auditoria_operaciones (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 establecimiento_id uuid REFERENCES public.establecimientos(id),
 actor_id uuid REFERENCES public.perfiles(id),
 accion text NOT NULL CHECK (accion IN ('colegio_creado','licencia_creada','licencia_activada',
 'licencia_suspendida','licencia_cerrada','usuario_asignado','usuario_revocado',
 'identidad_actualizada','evaluacion_corregida','audio_eliminado','exportacion')),
 objetivo_id uuid,
 creado_en timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX auditoria_est_fecha_idx ON public.auditoria_operaciones(establecimiento_id, creado_en DESC);
CREATE INDEX auditoria_actor_idx ON public.auditoria_operaciones(actor_id);

ALTER TABLE public.licencias_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.identidad_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auditoria_operaciones ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.licencias_establecimientos, public.identidad_establecimientos,
 public.auditoria_operaciones FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.identidad_establecimientos, public.licencias_establecimientos TO authenticated;
CREATE POLICY identidad_lectura ON public.identidad_establecimientos FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id) IS NOT NULL);
CREATE POLICY licencia_lectura ON public.licencias_establecimientos FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id)='administrador');
-- Auditoría: sin acceso directo desde el navegador. Backend pendiente, sin grants nuevos.
-- Rutas de logos, permisos de Storage, cupos efectivos, roles centrales y retención
-- deben implementarse y probarse antes de habilitar estas tablas en producción.
COMMIT;
