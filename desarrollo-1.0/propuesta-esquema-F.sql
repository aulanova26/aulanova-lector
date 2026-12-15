-- Propuesta F: identidad y almacenamiento de Lectovía Profesional.
-- Exclusivamente PostgreSQL desechable. Requiere catálogo A y perfiles existentes.
-- No aplicar a Supabase remoto. No crea cuentas Auth ni otorga escritura de cliente.
BEGIN;
CREATE TABLE public.cuentas_profesionales (
 usuario_id uuid PRIMARY KEY REFERENCES public.perfiles(id),
 estado text NOT NULL DEFAULT 'pendiente' CHECK (estado IN ('pendiente','activo','suspendido','cerrado')),
 cupo integer NOT NULL CHECK (cupo>0),
 creado_en timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.estudiantes_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 codigo text NOT NULL CHECK (length(btrim(codigo)) BETWEEN 1 AND 80),
 nombre text NOT NULL CHECK (length(btrim(nombre)) BETWEEN 1 AND 160),
 nivel_escolar integer NOT NULL CHECK (nivel_escolar BETWEEN 1 AND 8),
 activo boolean NOT NULL DEFAULT true,
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id,propietario_id), UNIQUE(propietario_id,codigo)
);
CREATE TABLE public.evaluaciones_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 estudiante_id uuid NOT NULL,
 instrumento_id uuid NOT NULL REFERENCES public.instrumentos_lectores(id),
 nivel_escolar integer NOT NULL CHECK (nivel_escolar BETWEEN 1 AND 8),
 fecha date NOT NULL,
 duracion_segundos numeric NOT NULL CHECK (duracion_segundos>0 AND duracion_segundos<=60),
 palabras_leidas integer NOT NULL CHECK (palabras_leidas>=0),
 errores integer NOT NULL CHECK (errores>=0 AND errores<=palabras_leidas),
 pcpm numeric GENERATED ALWAYS AS (round((palabras_leidas-errores)*60.0/duracion_segundos,1)) STORED,
 precision_lectora numeric GENERATED ALWAYS AS (round((palabras_leidas-errores)*100.0/nullif(palabras_leidas,0),1)) STORED,
 calidad_lectora text NOT NULL CHECK(calidad_lectora IN ('No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida')),
 CHECK ((palabras_leidas=0)=(calidad_lectora='No lector')),
 observaciones text NOT NULL DEFAULT '' CHECK(length(observaciones)<=1000),
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id,propietario_id),
 FOREIGN KEY(estudiante_id,propietario_id) REFERENCES public.estudiantes_profesionales(id,propietario_id)
);
CREATE TABLE public.planes_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 estudiante_id uuid NOT NULL,
 inicio date NOT NULL,
 revision date NOT NULL CHECK(revision>=inicio),
 meta_pcpm numeric NOT NULL CHECK(meta_pcpm>=0 AND meta_pcpm<'Infinity'::numeric),
 objetivo text NOT NULL CHECK(length(btrim(objetivo)) BETWEEN 1 AND 300),
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(estudiante_id,propietario_id) REFERENCES public.estudiantes_profesionales(id,propietario_id)
);
CREATE INDEX profesional_estudiantes_activos_idx ON public.estudiantes_profesionales(propietario_id,activo);
CREATE INDEX profesional_eval_historial_idx ON public.evaluaciones_profesionales(propietario_id,estudiante_id,fecha);
CREATE INDEX profesional_eval_instrumento_idx ON public.evaluaciones_profesionales(instrumento_id);
CREATE INDEX profesional_plan_revision_idx ON public.planes_profesionales(propietario_id,estudiante_id,revision);
ALTER TABLE public.cuentas_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estudiantes_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evaluaciones_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.planes_profesionales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cuentas_profesionales,public.estudiantes_profesionales,public.evaluaciones_profesionales,public.planes_profesionales FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.cuentas_profesionales,public.estudiantes_profesionales,public.evaluaciones_profesionales,public.planes_profesionales TO authenticated;
CREATE POLICY cuenta_profesional_propia ON public.cuentas_profesionales FOR SELECT TO authenticated USING(usuario_id=(SELECT auth.uid()));
CREATE POLICY estudiante_profesional_propio ON public.estudiantes_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
CREATE POLICY evaluacion_profesional_propia ON public.evaluaciones_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
CREATE POLICY plan_profesional_propio ON public.planes_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
-- Pendientes: RPC transaccional y cupos, verificación instrumento publicado/longitud,
-- marcas y prosodia, versiones de rectificación, recursos, audio y ciclo contractual.
COMMIT;
