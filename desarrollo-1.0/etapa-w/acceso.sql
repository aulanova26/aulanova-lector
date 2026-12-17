-- Destino exclusivo: proyecto vacío de pruebas. Sin usuarios ni políticas de escritura del cliente.
CREATE SCHEMA privado;
REVOKE ALL ON SCHEMA privado FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA privado TO authenticated;
CREATE TABLE public.perfiles(id uuid PRIMARY KEY REFERENCES auth.users(id),nombre text NOT NULL,creado_en timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.establecimientos(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),nombre text NOT NULL,rbd text,comuna text,activo boolean NOT NULL DEFAULT false,creado_en timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.usuarios_establecimientos(
 usuario_id uuid NOT NULL REFERENCES public.perfiles(id),establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
 rol text NOT NULL CHECK(rol IN ('administrador','coordinador','docente','evaluador')),
 estado text NOT NULL DEFAULT 'revocado' CHECK(estado IN ('activo','revocado')),
 gestion_delegada boolean NOT NULL DEFAULT false CHECK(NOT gestion_delegada OR rol='coordinador'),
 informes_autorizados boolean NOT NULL DEFAULT false CHECK(NOT informes_autorizados OR rol='evaluador'),
 PRIMARY KEY(usuario_id,establecimiento_id));
CREATE INDEX membresia_colegio ON public.usuarios_establecimientos(establecimiento_id);
CREATE TABLE public.cuentas_profesionales(usuario_id uuid PRIMARY KEY REFERENCES public.perfiles(id),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','activo','suspendido','revocado')),
 cupo integer NOT NULL DEFAULT 0 CHECK(cupo>=0));
ALTER TABLE public.cuentas_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.usuarios_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.perfiles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cuentas_profesionales,public.usuarios_establecimientos,public.establecimientos,public.perfiles FROM PUBLIC,anon,authenticated;
CREATE FUNCTION privado.sesion_vigente_j(p_mfa boolean DEFAULT false)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(
 SELECT 1 FROM auth.users u JOIN auth.sessions s ON s.user_id=u.id
 WHERE u.id=(SELECT auth.uid()) AND s.id::text=(SELECT auth.jwt()->>'session_id')
 AND u.email_confirmed_at IS NOT NULL AND u.deleted_at IS NULL AND u.is_anonymous IS FALSE
 AND (u.banned_until IS NULL OR u.banned_until<=now())
 AND (s.not_after IS NULL OR s.not_after>now())
 AND (NOT p_mfa OR ((SELECT auth.jwt()->>'aal')='aal2' AND s.aal::text='aal2')))
$$;
REVOKE ALL ON FUNCTION privado.sesion_vigente_j(boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.sesion_vigente_j(boolean) TO authenticated;
CREATE TABLE public.cuentas_centrales (
 usuario_id uuid PRIMARY KEY REFERENCES public.perfiles(id),
 rol text NOT NULL CHECK(rol IN ('administrador','soporte','finanzas','desarrollo')),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','activo','revocado'))
);
ALTER TABLE public.cuentas_centrales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cuentas_centrales FROM PUBLIC,anon,authenticated;
-- Contextos de acceso: identidad obtenida del servidor, nunca de user_metadata ni un parámetro de usuario.
CREATE FUNCTION privado.contextos_j()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); roles jsonb; prof text; central text; mfa boolean;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 mfa:=privado.sesion_vigente_j(true);
 SELECT coalesce(jsonb_agg(jsonb_build_object('establecimiento_id',u.establecimiento_id,'rol',u.rol,'requiere_mfa',u.rol='administrador' AND NOT mfa) ORDER BY u.establecimiento_id),'[]'::jsonb)
 INTO roles FROM public.usuarios_establecimientos u JOIN public.establecimientos e ON e.id=u.establecimiento_id
 WHERE u.usuario_id=actor AND u.estado='activo' AND e.activo;
 SELECT c.estado INTO prof FROM public.cuentas_profesionales c WHERE c.usuario_id=actor;
 SELECT c.rol INTO central FROM public.cuentas_centrales c WHERE c.usuario_id=actor AND c.estado='activo';
 RETURN jsonb_build_object('usuario_id',actor,'instituciones',roles,'profesional',coalesce(prof='activo',false),
 'central',CASE WHEN mfa THEN central ELSE NULL END,'central_requiere_mfa',central IS NOT NULL AND NOT mfa);
END $$;
REVOKE ALL ON FUNCTION privado.contextos_j() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.contextos_j() TO authenticated;
CREATE FUNCTION public.lectovia_contextos_v() RETURNS jsonb
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT privado.contextos_j()
$$;
REVOKE ALL ON FUNCTION public.lectovia_contextos_v() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.lectovia_contextos_v() TO authenticated;
