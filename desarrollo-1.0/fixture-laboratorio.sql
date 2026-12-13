-- Fixture mínima, exclusivamente en PostgreSQL desechable, no replica Supabase.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA privado;
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS
 $$ SELECT nullif(current_setting('lectovia.test_uid',true),'')::uuid $$;
CREATE TABLE public.establecimientos(id uuid PRIMARY KEY, activo boolean NOT NULL DEFAULT true);
CREATE TABLE public.perfiles(id uuid PRIMARY KEY);
CREATE TABLE public.usuarios_establecimientos(usuario_id uuid REFERENCES public.perfiles(id),
 establecimiento_id uuid REFERENCES public.establecimientos(id), rol text NOT NULL,
 PRIMARY KEY(usuario_id,establecimiento_id));
CREATE TABLE public.cursos(id uuid PRIMARY KEY, establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
 anio integer NOT NULL, UNIQUE(id,establecimiento_id));
CREATE TABLE public.estudiantes(id uuid PRIMARY KEY, establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
 UNIQUE(id,establecimiento_id));
CREATE TABLE public.docentes_cursos(usuario_id uuid NOT NULL, establecimiento_id uuid NOT NULL, curso_id uuid NOT NULL,
 PRIMARY KEY(usuario_id,curso_id),
 FOREIGN KEY(usuario_id,establecimiento_id) REFERENCES public.usuarios_establecimientos(usuario_id,establecimiento_id),
 FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id));
CREATE TABLE public.evaluaciones(id uuid PRIMARY KEY, establecimiento_id uuid NOT NULL,
 estudiante_id uuid NOT NULL, curso_id uuid NOT NULL, evaluador_id uuid REFERENCES public.perfiles(id),
 UNIQUE(id,establecimiento_id),
 FOREIGN KEY(estudiante_id,establecimiento_id) REFERENCES public.estudiantes(id,establecimiento_id),
 FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id));
-- Simulan la lógica de pertenencia observada; no prueban las funciones desplegadas.
CREATE FUNCTION privado.rol_establecimiento(p_establecimiento uuid) RETURNS text
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT ue.rol FROM public.usuarios_establecimientos ue JOIN public.establecimientos e ON e.id=ue.establecimiento_id
 WHERE ue.usuario_id=auth.uid() AND ue.establecimiento_id=p_establecimiento AND e.activo IS TRUE $$;
CREATE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.cursos c WHERE c.id=p_curso AND c.establecimiento_id=p_establecimiento AND
 (privado.rol_establecimiento(p_establecimiento) IN ('administrador','coordinador') OR
 (privado.rol_establecimiento(p_establecimiento)='docente' AND EXISTS(SELECT 1 FROM public.docentes_cursos d
 WHERE d.usuario_id=auth.uid() AND d.establecimiento_id=p_establecimiento AND d.curso_id=p_curso)))) $$;
GRANT USAGE ON SCHEMA public,privado,auth TO authenticated;
REVOKE ALL ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid) TO authenticated;
ALTER TABLE public.evaluaciones ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.evaluaciones TO authenticated;
CREATE POLICY eval_lectura ON public.evaluaciones FOR SELECT TO authenticated
 USING(privado.puede_acceder_curso(establecimiento_id,curso_id));
INSERT INTO public.establecimientos(id) VALUES ('00000000-0000-0000-0000-000000000001'),('00000000-0000-0000-0000-000000000002');
INSERT INTO public.perfiles VALUES ('10000000-0000-0000-0000-000000000001'),('10000000-0000-0000-0000-000000000002'),('10000000-0000-0000-0000-000000000003');
INSERT INTO public.usuarios_establecimientos VALUES
 ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','administrador'),
 ('10000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','administrador'),
 ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001','docente');
INSERT INTO public.cursos VALUES
 ('20000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',2027),
 ('20000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002',2027);
INSERT INTO public.estudiantes VALUES
 ('30000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001'),
 ('30000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002');
INSERT INTO public.evaluaciones VALUES
 ('40000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001'),
 ('40000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002');
