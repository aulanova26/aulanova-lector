-- Propuesta G. Alcance institucional, SOLO laboratorio desechable posterior a A-F.
-- No aplicar remotamente: exige decisión explícita del año vigente y revisión de políticas reales.
BEGIN;
CREATE TABLE public.anios_vigentes (
 establecimiento_id uuid PRIMARY KEY REFERENCES public.establecimientos(id),
 anio integer NOT NULL CHECK(anio BETWEEN 2020 AND 2100)
);
ALTER TABLE public.matriculas ADD CONSTRAINT matriculas_id_est_uk UNIQUE(id,establecimiento_id);
CREATE TABLE public.asignaciones_pie (
 usuario_id uuid NOT NULL, establecimiento_id uuid NOT NULL, matricula_id uuid NOT NULL,
 PRIMARY KEY(usuario_id,matricula_id),
 FOREIGN KEY(usuario_id,establecimiento_id) REFERENCES public.usuarios_establecimientos(usuario_id,establecimiento_id),
 FOREIGN KEY(matricula_id,establecimiento_id) REFERENCES public.matriculas(id,establecimiento_id)
);
CREATE INDEX asignaciones_pie_matricula_idx ON public.asignaciones_pie(matricula_id,establecimiento_id);
CREATE INDEX matricula_alcance_idx ON public.matriculas(establecimiento_id,estudiante_id,curso_id) WHERE activo IS TRUE AND fecha_retiro IS NULL;
-- Preflight remoto: resolver duplicados de matrícula vigente antes de crear este índice.
CREATE UNIQUE INDEX matricula_vigente_unica_g ON public.matriculas(establecimiento_id,estudiante_id) WHERE activo IS TRUE AND fecha_retiro IS NULL;
CREATE OR REPLACE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.cursos c JOIN public.anios_vigentes y ON y.establecimiento_id=c.establecimiento_id AND y.anio=c.anio
 WHERE c.id=p_curso AND c.establecimiento_id=p_establecimiento
 AND (privado.rol_establecimiento(p_establecimiento)='administrador'
 OR (privado.rol_establecimiento(p_establecimiento) IN ('coordinador','docente','evaluador') AND EXISTS(
 SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=(SELECT auth.uid()) AND d.establecimiento_id=p_establecimiento AND d.curso_id=p_curso))))
$$;
-- El acceso al historial se basa en matrícula vigente, no en el curso de origen de una medición.
CREATE FUNCTION privado.puede_acceder_estudiante(p_est uuid,p_estudiante uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.estudiantes e WHERE e.id=p_estudiante AND e.establecimiento_id=p_est
 AND (privado.rol_establecimiento(p_est)='administrador'
 OR (e.activo IS TRUE AND EXISTS(SELECT 1 FROM public.matriculas m
 WHERE m.establecimiento_id=p_est AND m.estudiante_id=p_estudiante AND m.activo IS TRUE AND m.fecha_retiro IS NULL
 AND privado.puede_acceder_curso(p_est,m.curso_id)
 AND (privado.rol_establecimiento(p_est) IN ('coordinador','docente') OR
 (privado.rol_establecimiento(p_est)='evaluador' AND EXISTS(SELECT 1 FROM public.asignaciones_pie a WHERE a.usuario_id=(SELECT auth.uid()) AND a.establecimiento_id=p_est AND a.matricula_id=m.id)))))))
$$;
CREATE OR REPLACE FUNCTION privado.puede_registrar_evaluacion(p_establecimiento uuid,p_curso uuid,p_estudiante uuid,p_evaluador uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(p_evaluador=(SELECT auth.uid()) AND privado.puede_acceder_curso(p_establecimiento,p_curso)
 AND EXISTS(SELECT 1 FROM public.estudiantes e JOIN public.matriculas m ON m.estudiante_id=e.id AND m.establecimiento_id=e.establecimiento_id
 WHERE e.id=p_estudiante AND e.establecimiento_id=p_establecimiento AND e.activo IS TRUE AND m.curso_id=p_curso AND m.activo IS TRUE AND m.fecha_retiro IS NULL
 AND (privado.rol_establecimiento(p_establecimiento)<>'evaluador' OR EXISTS(SELECT 1 FROM public.asignaciones_pie a WHERE a.usuario_id=(SELECT auth.uid()) AND a.establecimiento_id=p_establecimiento AND a.matricula_id=m.id))),false)
$$;
CREATE FUNCTION privado.puede_gestionar_usuario(p_est uuid,p_usuario uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.usuarios_establecimientos u WHERE u.usuario_id=p_usuario AND u.establecimiento_id=p_est AND u.estado='activo'
 AND privado.puede_gestionar_perfil(p_est,u.rol)
 AND (privado.rol_establecimiento(p_est)='administrador' OR
 (EXISTS(SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=p_usuario AND d.establecimiento_id=p_est)
 AND NOT EXISTS(SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=p_usuario AND d.establecimiento_id=p_est AND NOT privado.puede_acceder_curso(p_est,d.curso_id)))))
$$;
REVOKE ALL ON FUNCTION privado.puede_acceder_estudiante(uuid,uuid),privado.puede_gestionar_usuario(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_acceder_estudiante(uuid,uuid),privado.puede_gestionar_usuario(uuid,uuid) TO authenticated;
-- Sustituir predicados generales por alcance individual. No ampliar permisos por OR con políticas antiguas.
ALTER TABLE public.anios_vigentes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.asignaciones_pie ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cursos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estudiantes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.matriculas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evaluaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.errores_lectura ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.anios_vigentes,public.asignaciones_pie,public.cursos,public.estudiantes,public.matriculas,public.evaluaciones,public.errores_lectura FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.anios_vigentes,public.asignaciones_pie,public.cursos,public.estudiantes,public.matriculas,public.evaluaciones,public.errores_lectura TO authenticated;
-- Eliminar todas las políticas de estas tablas en la copia aislada; producción requiere revisión individual.
DO $$ DECLARE p record; BEGIN FOR p IN SELECT tablename,policyname FROM pg_policies WHERE schemaname='public' AND tablename IN ('anios_vigentes','asignaciones_pie','cursos','estudiantes','matriculas','evaluaciones','errores_lectura') LOOP EXECUTE format('DROP POLICY %I ON public.%I',p.policyname,p.tablename); END LOOP; END $$;
CREATE POLICY anio_lectura_g ON public.anios_vigentes FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id) IS NOT NULL);
CREATE POLICY pie_lectura_g ON public.asignaciones_pie FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR (usuario_id=(SELECT auth.uid()) AND privado.rol_establecimiento(establecimiento_id)='evaluador'));
CREATE POLICY curso_lectura_g ON public.cursos FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR privado.puede_acceder_curso(establecimiento_id,id));
CREATE POLICY estudiante_lectura_g ON public.estudiantes FOR SELECT TO authenticated USING(privado.puede_acceder_estudiante(establecimiento_id,id));
CREATE POLICY matricula_lectura_g ON public.matriculas FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR (activo IS TRUE AND fecha_retiro IS NULL AND privado.puede_acceder_curso(establecimiento_id,curso_id) AND privado.puede_acceder_estudiante(establecimiento_id,estudiante_id)));
CREATE POLICY eval_lectura_g ON public.evaluaciones FOR SELECT TO authenticated USING(privado.puede_acceder_estudiante(establecimiento_id,estudiante_id));
CREATE POLICY errores_lectura_g ON public.errores_lectura FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=evaluacion_id AND e.establecimiento_id=errores_lectura.establecimiento_id));
-- La autorización de voz no se expone a coordinadores fuera de sus cursos.
DROP POLICY IF EXISTS autorizaciones_lectura ON public.autorizaciones_audio;
CREATE POLICY autorizaciones_lectura_g ON public.autorizaciones_audio FOR SELECT TO authenticated
 USING(privado.rol_establecimiento(establecimiento_id) IN ('administrador','coordinador') AND privado.puede_acceder_estudiante(establecimiento_id,estudiante_id));
CREATE FUNCTION privado.puede_informe_individual(p_est uuid,p_estudiante uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(privado.puede_acceder_estudiante(p_est,p_estudiante) AND
 (privado.rol_establecimiento(p_est) IN ('administrador','coordinador','docente') OR EXISTS(
 SELECT 1 FROM public.usuarios_establecimientos u WHERE u.usuario_id=(SELECT auth.uid()) AND u.establecimiento_id=p_est AND u.rol='evaluador' AND u.estado='activo' AND u.informes_autorizados)),false)
$$;
REVOKE ALL ON FUNCTION privado.puede_informe_individual(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_informe_individual(uuid,uuid) TO authenticated;
-- Un informe colectivo PIE debe filtrar todas las filas por el predicado individual; no basta autorizar el curso.
-- La gestión de usuarios sigue sin escritura cliente; usar autorización por usuario y por curso en el futuro RPC.
-- No incluye perfiles, metadatos de grabaciones ni storage.objects: requieren políticas específicas.
COMMIT;
