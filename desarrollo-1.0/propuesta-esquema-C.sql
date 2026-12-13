-- Propuesta C: membresía activa y evaluadores. SOLO laboratorio / copia aislada.
-- Requiere A/B y el esquema previo. No es migración aplicada.
BEGIN;
ALTER TABLE public.usuarios_establecimientos
 DROP CONSTRAINT IF EXISTS usuarios_establecimientos_rol_check,
 ADD CONSTRAINT usuarios_establecimientos_rol_check CHECK (rol IN ('administrador','coordinador','docente','evaluador')),
 ADD COLUMN estado text NOT NULL DEFAULT 'activo' CHECK (estado IN ('activo','revocado')),
 ADD COLUMN gestion_delegada boolean NOT NULL DEFAULT false,
 ADD COLUMN informes_autorizados boolean NOT NULL DEFAULT false,
 ADD CONSTRAINT gestion_solo_coordinador CHECK (NOT gestion_delegada OR rol='coordinador'),
 ADD CONSTRAINT informes_solo_evaluador CHECK (NOT informes_autorizados OR rol='evaluador');
-- Las invitaciones pendientes se gestionarán en tabla privada y no son membresías.
-- No se otorga escritura directa: solo backend con autorización, auditoría y transacción.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.usuarios_establecimientos,public.docentes_cursos FROM PUBLIC,anon,authenticated;
ALTER TABLE public.usuarios_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.docentes_cursos ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION privado.rol_establecimiento(p_establecimiento uuid)
 RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT ue.rol FROM public.usuarios_establecimientos ue
 JOIN public.establecimientos e ON e.id=ue.establecimiento_id
 WHERE ue.usuario_id=(select auth.uid()) AND ue.establecimiento_id=p_establecimiento
 AND ue.estado='activo' AND e.activo IS TRUE
$$;
CREATE OR REPLACE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.cursos c
 WHERE c.id=p_curso AND c.establecimiento_id=p_establecimiento AND
 (privado.rol_establecimiento(p_establecimiento) IN ('administrador','coordinador')
 OR (privado.rol_establecimiento(p_establecimiento) IN ('docente','evaluador')
 AND EXISTS(SELECT 1 FROM public.docentes_cursos dc WHERE dc.usuario_id=(select auth.uid())
 AND dc.establecimiento_id=p_establecimiento AND dc.curso_id=p_curso))))
$$;
CREATE FUNCTION privado.puede_gestionar_perfil(p_establecimiento uuid,p_rol text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce((privado.rol_establecimiento(p_establecimiento)='administrador'
 AND p_rol IN ('coordinador','docente','evaluador')) OR
 (privado.rol_establecimiento(p_establecimiento)='coordinador'
 AND p_rol IN ('docente','evaluador')
 AND EXISTS(SELECT 1 FROM public.usuarios_establecimientos ue
 WHERE ue.usuario_id=(select auth.uid()) AND ue.establecimiento_id=p_establecimiento
 AND ue.estado='activo' AND ue.gestion_delegada)),false)
$$;
REVOKE ALL ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid),
 privado.puede_gestionar_perfil(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid),
 privado.puede_gestionar_perfil(uuid,text) TO authenticated;
-- Revisar antes de producción: dueño de funciones, exposición del esquema privado,
-- políticas de membresías/perfiles, permisos de backend, permisos de informes y exportación,
-- MFA, revocación de sesiones, audio y RLS en el entorno Supabase completo.
COMMIT;
