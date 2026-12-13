-- Pruebas de escritura RLS (el evaluador de C comienza revocado).
DO $$ BEGIN
 IF has_table_privilege('anon','public.evaluaciones','INSERT') OR
 has_table_privilege('authenticated','public.evaluaciones','UPDATE') OR
 has_table_privilege('authenticated','public.evaluaciones','DELETE') THEN
 RAISE EXCEPTION 'Permisos de escritura excesivos'; END IF;
END $$;
-- Cada intento se ejecuta bajo authenticated con identidad simulada, sin privilegios de dueño.
SET ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000005',false);
DO $$ BEGIN
 BEGIN
 INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES
 ('40000000-0000-0000-0000-000000000010','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005');
 RAISE EXCEPTION 'Escritura revocada permitida'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
UPDATE public.usuarios_establecimientos SET estado='activo' WHERE usuario_id='10000000-0000-0000-0000-000000000005';
SET ROLE authenticated;
INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES
 ('40000000-0000-0000-0000-000000000010','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005');
DO $$ BEGIN
 IF (SELECT count(*) FROM public.evaluaciones WHERE id='40000000-0000-0000-0000-000000000010')<>1 THEN RAISE EXCEPTION 'Evaluación válida no visible'; END IF;
 BEGIN
 INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES
 ('40000000-0000-0000-0000-000000000011','00000000-0000-0000-0000-000000000002','30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000005');
 RAISE EXCEPTION 'Escritura entre colegios permitida'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
 INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES
 ('40000000-0000-0000-0000-000000000012','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001');
 RAISE EXCEPTION 'Suplantación permitida'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
 INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES
 ('40000000-0000-0000-0000-000000000013','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005');
 RAISE EXCEPTION 'Estudiante sin matrícula permitido'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SELECT 'Escritura evaluaciones: pruebas superadas' AS resultado;
