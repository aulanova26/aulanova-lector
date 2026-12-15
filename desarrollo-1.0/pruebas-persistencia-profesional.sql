-- H: transacciones de evaluación y rectificación, datos ficticios.
BEGIN;
INSERT INTO public.perfiles(id) VALUES ('a1000000-0000-0000-0000-000000000001'),('a1000000-0000-0000-0000-000000000002');
INSERT INTO public.cuentas_profesionales(usuario_id,estado,cupo) VALUES ('a1000000-0000-0000-0000-000000000001','activo',30),('a1000000-0000-0000-0000-000000000002','activo',30);
INSERT INTO public.estudiantes_profesionales(id,propietario_id,codigo,nombre,nivel_escolar) VALUES ('a2000000-0000-0000-0000-000000000001','a1000000-0000-0000-0000-000000000001','FIC-H','Estudiante ficticio H',4);
INSERT INTO public.instrumentos_lectores(id,codigo,version,nivel,titulo,texto,publicado) VALUES ('a3000000-0000-0000-0000-000000000001','FIC-H',1,3,'Prueba ficticia','uno dos tres cuatro cinco seis',true);
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','a1000000-0000-0000-0000-000000000001',true);
DO $$ DECLARE i uuid:='a4000000-0000-0000-0000-000000000001'; e uuid:='a2000000-0000-0000-0000-000000000001'; t uuid:='a3000000-0000-0000-0000-000000000001'; BEGIN
 IF privado.guardar_profesional_h(i,e,t,'2027-03-15',6,ARRAY[2,3],60,'Fluida','{"ritmo":2}','Ficticia')<>i THEN RAISE EXCEPTION 'Guardado incorrecto'; END IF;
 PERFORM privado.guardar_profesional_h(i,e,t,'2027-03-15',6,ARRAY[3,2],60,'Fluida','{"ritmo":2}','Ficticia');
 IF (SELECT count(*) FROM public.evaluaciones_profesionales)<>1 OR (SELECT pcpm FROM public.evaluaciones_profesionales WHERE id=i)<>4 THEN RAISE EXCEPTION 'Reintento o cálculo incorrecto'; END IF;
 BEGIN PERFORM privado.guardar_profesional_h(i,e,t,'2027-03-15',6,ARRAY[2],60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Reintento cambiado aceptado'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_profesional_h(gen_random_uuid(),e,t,'2027-03-15',7,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Exceso de palabras'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_profesional_h(gen_random_uuid(),e,t,'2027-03-15',6,ARRAY[2,2],60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Marcas duplicadas'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_profesional_h(gen_random_uuid(),e,t,'2027-03-15',6,'{}',60,'Fluida','{"ritmo":4}','Ficticia'); RAISE EXCEPTION 'Prosodia inválida'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 IF privado.rectificar_profesional_h(i,0,'Corrección ficticia',6,ARRAY[2],60,'Fluida','{"ritmo":2}','Ficticia')<>1 THEN RAISE EXCEPTION 'Rectificación incorrecta'; END IF;
 IF (SELECT pcpm FROM public.evaluaciones_profesionales WHERE id=i)<>4 OR (SELECT pcpm FROM public.evaluaciones_profesionales_vigentes WHERE id=i)<>5 THEN RAISE EXCEPTION 'Original o vigente incorrecto'; END IF;
 BEGIN PERFORM privado.rectificar_profesional_h(i,0,'Versión anterior',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Versión obsoleta aceptada'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 IF privado.rectificar_profesional_h(i,1,'Corrección no lector',0,'{}',60,'No lector',NULL,'Ficticia')<>2 THEN RAISE EXCEPTION 'Segunda revisión incorrecta'; END IF;
 IF (SELECT precision_lectora FROM public.evaluaciones_profesionales_vigentes WHERE id=i) IS NOT NULL OR (SELECT pcpm FROM public.evaluaciones_profesionales_vigentes WHERE id=i)<>0 OR (SELECT count(*) FROM public.rectificaciones_profesionales)<>2 THEN RAISE EXCEPTION 'No lector o historial incorrecto'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','a1000000-0000-0000-0000-000000000002',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM public.evaluaciones_profesionales_vigentes) OR EXISTS(SELECT 1 FROM public.rectificaciones_profesionales) THEN RAISE EXCEPTION 'Fuga de vista o auditoría'; END IF;
 BEGIN PERFORM privado.rectificar_profesional_h('a4000000-0000-0000-0000-000000000001',2,'Intento ficticio',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Rectificación ajena'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
UPDATE public.cuentas_profesionales SET estado='suspendido' WHERE usuario_id='a1000000-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','a1000000-0000-0000-0000-000000000001',true);
DO $$ BEGIN IF EXISTS(SELECT 1 FROM public.evaluaciones_profesionales_vigentes) THEN RAISE EXCEPTION 'Suspendido accede a vista'; END IF; END $$;
RESET ROLE;
ROLLBACK;
SELECT 'H: guardado idempotente, rectificación y vista vigente comprobados' AS resultado;
