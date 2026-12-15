-- Datos ficticios únicamente. Prueba en PostgreSQL 17 aislado.
BEGIN;
INSERT INTO public.perfiles(id) VALUES ('f1000000-0000-0000-0000-000000000001'),('f1000000-0000-0000-0000-000000000002'),('f1000000-0000-0000-0000-000000000003');
INSERT INTO public.cuentas_profesionales(usuario_id,estado,cupo) VALUES
 ('f1000000-0000-0000-0000-000000000001','activo',30),('f1000000-0000-0000-0000-000000000002','activo',30),('f1000000-0000-0000-0000-000000000003','suspendido',30);
INSERT INTO public.estudiantes_profesionales(id,propietario_id,codigo,nombre,nivel_escolar) VALUES
 ('f2000000-0000-0000-0000-000000000001','f1000000-0000-0000-0000-000000000001','FIC-1','Estudiante ficticio A',4),
 ('f2000000-0000-0000-0000-000000000002','f1000000-0000-0000-0000-000000000002','FIC-1','Estudiante ficticio B',4),
 ('f2000000-0000-0000-0000-000000000003','f1000000-0000-0000-0000-000000000003','FIC-1','Estudiante ficticio C',4);
INSERT INTO public.instrumentos_lectores(id,codigo,version,nivel,titulo,texto,publicado) VALUES ('f3000000-0000-0000-0000-000000000001','FIC-F',1,4,'Texto ficticio','Texto ficticio de laboratorio',true);
INSERT INTO public.evaluaciones_profesionales(id,propietario_id,estudiante_id,instrumento_id,nivel_escolar,fecha,duracion_segundos,palabras_leidas,errores,calidad_lectora) VALUES
 ('f4000000-0000-0000-0000-000000000001','f1000000-0000-0000-0000-000000000001','f2000000-0000-0000-0000-000000000001','f3000000-0000-0000-0000-000000000001',4,'2027-03-15',60,4,1,'Unidades cortas'),
 ('f4000000-0000-0000-0000-000000000002','f1000000-0000-0000-0000-000000000002','f2000000-0000-0000-0000-000000000002','f3000000-0000-0000-0000-000000000001',4,'2027-03-15',60,0,0,'No lector');
INSERT INTO public.planes_profesionales(propietario_id,estudiante_id,inicio,revision,meta_pcpm,objetivo) VALUES
 ('f1000000-0000-0000-0000-000000000001','f2000000-0000-0000-0000-000000000001','2027-03-15','2027-04-15',10,'Objetivo ficticio'),
 ('f1000000-0000-0000-0000-000000000002','f2000000-0000-0000-0000-000000000002','2027-03-15','2027-04-15',10,'Objetivo ficticio');
DO $$ BEGIN
 IF (SELECT pcpm FROM public.evaluaciones_profesionales WHERE id='f4000000-0000-0000-0000-000000000001')<>3 THEN RAISE EXCEPTION 'PCPM incorrecto'; END IF;
 IF (SELECT precision_lectora FROM public.evaluaciones_profesionales WHERE id='f4000000-0000-0000-0000-000000000001')<>75 THEN RAISE EXCEPTION 'Precisión incorrecta'; END IF;
 IF (SELECT precision_lectora FROM public.evaluaciones_profesionales WHERE id='f4000000-0000-0000-0000-000000000002') IS NOT NULL THEN RAISE EXCEPTION 'Precisión no lector'; END IF;
 BEGIN
 INSERT INTO public.planes_profesionales(propietario_id,estudiante_id,inicio,revision,meta_pcpm,objetivo) VALUES ('f1000000-0000-0000-0000-000000000001','f2000000-0000-0000-0000-000000000002','2027-03-15','2027-04-15',10,'Cruce indebido');
 RAISE EXCEPTION 'Cruce entre propietarios permitido';
 EXCEPTION WHEN foreign_key_violation THEN NULL; END;
 IF has_table_privilege('anon','public.estudiantes_profesionales','SELECT') OR has_table_privilege('authenticated','public.evaluaciones_profesionales','INSERT') OR has_table_privilege('authenticated','public.evaluaciones_profesionales','UPDATE') OR has_table_privilege('authenticated','public.planes_profesionales','DELETE') THEN RAISE EXCEPTION 'Privilegios no autorizados'; END IF;
END $$;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','f1000000-0000-0000-0000-000000000001',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.cuentas_profesionales)<>1 OR (SELECT count(*) FROM public.estudiantes_profesionales)<>1 OR (SELECT count(*) FROM public.evaluaciones_profesionales)<>1 OR (SELECT count(*) FROM public.planes_profesionales)<>1 THEN RAISE EXCEPTION 'Fuga entre carteras'; END IF;
 IF EXISTS(SELECT 1 FROM public.estudiantes_profesionales WHERE codigo='FIC-1' AND propietario_id<>'f1000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Estudiante ajeno'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','f1000000-0000-0000-0000-000000000002',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.evaluaciones_profesionales)<>1 OR NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales WHERE calidad_lectora='No lector') THEN RAISE EXCEPTION 'Cartera B incorrecta'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','f1000000-0000-0000-0000-000000000003',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.estudiantes_profesionales)<>0 OR (SELECT count(*) FROM public.evaluaciones_profesionales)<>0 OR (SELECT count(*) FROM public.planes_profesionales)<>0 THEN RAISE EXCEPTION 'Suspendido accede a datos'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.cuentas_profesionales)<>0 OR (SELECT count(*) FROM public.estudiantes_profesionales)<>0 THEN RAISE EXCEPTION 'Usuario institucional sin cuenta accede'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'Propuesta F: pruebas de aislamiento y métricas completadas' AS resultado;
