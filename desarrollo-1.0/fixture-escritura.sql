-- Complemento sintético para pruebas de escritura. No ejecutar en Supabase remoto.
CREATE TABLE public.matriculas(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),establecimiento_id uuid NOT NULL,
 curso_id uuid NOT NULL,estudiante_id uuid NOT NULL,activo boolean NOT NULL DEFAULT true,fecha_retiro date,
 FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id),
 FOREIGN KEY(estudiante_id,establecimiento_id) REFERENCES public.estudiantes(id,establecimiento_id)
);
INSERT INTO public.matriculas(establecimiento_id,curso_id,estudiante_id) SELECT establecimiento_id,curso_id,estudiante_id FROM public.evaluaciones;
INSERT INTO public.estudiantes VALUES ('30000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001');
