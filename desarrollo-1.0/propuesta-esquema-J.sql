-- Propuesta J: frontera de sesión y perfiles. SOLO laboratorio posterior a I.
-- No configurar Auth remoto, no crear usuarios reales ni exponer RPC.
BEGIN;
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
-- MFA de administración institucional: propuesta conservadora para revisión.
CREATE OR REPLACE FUNCTION privado.rol_establecimiento(p_establecimiento uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT ue.rol FROM public.usuarios_establecimientos ue
 JOIN public.establecimientos e ON e.id=ue.establecimiento_id
 WHERE ue.usuario_id=(SELECT auth.uid()) AND ue.establecimiento_id=p_establecimiento
 AND ue.estado='activo' AND e.activo IS TRUE
 AND privado.sesion_vigente_j(ue.rol='administrador')
$$;
-- Administración del proveedor separada; no crea membresías institucionales.
CREATE TABLE public.cuentas_centrales (
 usuario_id uuid PRIMARY KEY REFERENCES public.perfiles(id),
 rol text NOT NULL CHECK(rol IN ('administrador','soporte','finanzas','desarrollo')),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','activo','revocado'))
);
ALTER TABLE public.cuentas_centrales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cuentas_centrales FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.cuentas_centrales TO authenticated;
CREATE POLICY central_propia_j ON public.cuentas_centrales FOR SELECT TO authenticated
 USING(usuario_id=(SELECT auth.uid()) AND estado='activo' AND privado.sesion_vigente_j(true));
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
-- Capa restrictiva adicional en tablas de laboratorio ya protegidas por RLS.
-- No convierte una sesión válida en autorización de datos: las políticas previas siguen siendo necesarias.
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['cuentas_profesionales','estudiantes_profesionales','evaluaciones_profesionales','planes_profesionales','rectificaciones_profesionales','anios_vigentes','asignaciones_pie','cursos','estudiantes','matriculas','evaluaciones','errores_lectura','rectificaciones_institucionales','periodos_evaluacion','instrumentos_lectores','autorizaciones_audio','identidad_establecimientos','licencias_establecimientos'] LOOP
 EXECUTE format('CREATE POLICY sesion_vigente_j ON public.%I AS RESTRICTIVE FOR SELECT TO authenticated USING(privado.sesion_vigente_j(false))',t);
 END LOOP;
END $$;
CREATE OR REPLACE FUNCTION privado.guardar_profesional_h(p_id uuid,p_estudiante uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); est public.estudiantes_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; old public.evaluaciones_profesionales%ROWTYPE; m jsonb; req jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 IF actor IS NULL OR p_id IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Solicitud inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO est FROM public.estudiantes_profesionales WHERE id=p_estudiante AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=p_instrumento;
 IF NOT FOUND THEN RAISE EXCEPTION 'Instrumento no disponible' USING ERRCODE='22023'; END IF;
 m:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 req:=jsonb_build_object('estudiante',p_estudiante,'instrumento',p_instrumento,'fecha',p_fecha,'medicion',m);
 SELECT * INTO old FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF FOUND THEN IF old.solicitud=req THEN RETURN p_id; ELSE RAISE EXCEPTION 'Identificador ya utilizado' USING ERRCODE='22023'; END IF; END IF;
 IF NOT ins.publicado THEN RAISE EXCEPTION 'Instrumento no publicado' USING ERRCODE='22023'; END IF;
 INSERT INTO public.evaluaciones_profesionales(id,propietario_id,estudiante_id,instrumento_id,nivel_escolar,fecha,duracion_segundos,palabras_leidas,errores,calidad_lectora,observaciones,marcas,prosodia,solicitud)
 VALUES(p_id,actor,p_estudiante,p_instrumento,est.nivel_escolar,p_fecha,p_segundos,p_ultima,(m->>'errores')::integer,p_calidad,m->>'observaciones',ARRAY(SELECT v::integer FROM jsonb_array_elements_text(m->'marcas') v),p_prosodia,req)
 ON CONFLICT(id) DO NOTHING;
 IF NOT FOUND THEN RAISE EXCEPTION 'Identificador no disponible' USING ERRCODE='22023'; END IF;
 RETURN p_id;
END $$;
CREATE OR REPLACE FUNCTION privado.rectificar_profesional_h(p_id uuid,p_revision integer,p_motivo text,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); e public.evaluaciones_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; v integer; previo jsonb; nuevo jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 IF actor IS NULL OR p_revision IS NULL OR p_revision<0 OR p_motivo IS NULL OR length(btrim(p_motivo)) NOT BETWEEN 8 AND 300 THEN RAISE EXCEPTION 'Rectificación inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.estudiantes_profesionales WHERE id=e.estudiante_id AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor FOR UPDATE;
 IF NOT FOUND OR e.solicitud IS NULL THEN RAISE EXCEPTION 'Evaluación histórica no rectificable por este procedimiento' USING ERRCODE='22023'; END IF;
 SELECT r.revision,r.nuevo INTO v,previo FROM public.rectificaciones_profesionales r WHERE r.evaluacion_id=e.id ORDER BY r.revision DESC LIMIT 1;
 IF NOT FOUND THEN v:=0; previo:=e.solicitud->'medicion'; END IF;
 IF v<>p_revision THEN RAISE EXCEPTION 'Versión desactualizada' USING ERRCODE='40001'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=e.instrumento_id;
 nuevo:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 IF nuevo=previo THEN RAISE EXCEPTION 'Sin cambios' USING ERRCODE='22023'; END IF;
 INSERT INTO public.rectificaciones_profesionales(evaluacion_id,propietario_id,revision,motivo,anterior,nuevo) VALUES(e.id,actor,v+1,btrim(p_motivo),previo,nuevo);
 RETURN v+1;
END $$;
COMMIT;
