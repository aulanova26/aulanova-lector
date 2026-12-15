-- I: guardado y rectificación institucional, identidades y textos ficticios.
BEGIN;
INSERT INTO public.anios_vigentes VALUES ('00000000-0000-0000-0000-000000000001',2027),('00000000-0000-0000-0000-000000000002',2027);
INSERT INTO public.instrumentos_lectores(id,codigo,version,nivel,titulo,texto,publicado) VALUES
 ('b3000000-0000-0000-0000-000000000001','FIC-I',1,4,'Prueba ficticia','uno dos tres cuatro cinco seis',true),
 ('b3000000-0000-0000-0000-000000000002','FIC-I-2',1,3,'Prueba ficticia nivel 3','uno dos tres cuatro',true),
 ('b3000000-0000-0000-0000-000000000003','FIC-I-3',1,4,'Borrador','uno dos tres cuatro',false);
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
DO $$ DECLARE i uuid:='b4000000-0000-0000-0000-000000000001'; e uuid:='30000000-0000-0000-0000-000000000001'; c uuid:='20000000-0000-0000-0000-000000000001'; s uuid:='00000000-0000-0000-0000-000000000001'; t uuid:='b3000000-0000-0000-0000-000000000001'; pe uuid:='50000000-0000-0000-0000-000000000001'; BEGIN
 IF privado.guardar_institucional_i(i,s,c,e,pe,t,'2027-03-15',6,ARRAY[2,3],60,'Fluida','{"ritmo":2}','Ficticia')<>i THEN RAISE EXCEPTION 'Guardado incorrecto'; END IF;
 PERFORM privado.guardar_institucional_i(i,s,c,e,pe,t,'2027-03-15',6,ARRAY[3,2],60,'Fluida','{"ritmo":2}','Ficticia');
 IF (SELECT count(*) FROM public.evaluaciones WHERE id=i)<>1 OR (SELECT pcpm FROM public.evaluaciones WHERE id=i)<>4 OR (SELECT count(*) FROM public.errores_lectura WHERE evaluacion_id=i)<>2 THEN RAISE EXCEPTION 'Reintento o cálculo incorrecto'; END IF;
 BEGIN PERFORM privado.guardar_institucional_i(i,s,c,e,pe,t,'2027-03-15',6,ARRAY[2],60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Reintento cambiado aceptado'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_institucional_i(gen_random_uuid(),s,c,e,'50000000-0000-0000-0000-000000000002',t,'2027-03-15',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Período ajeno'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_institucional_i(gen_random_uuid(),s,c,e,pe,t,'2027-04-01',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Fecha fuera de período'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_institucional_i(gen_random_uuid(),s,c,e,pe,'b3000000-0000-0000-0000-000000000002','2027-03-15',4,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Nivel distinto'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_institucional_i(gen_random_uuid(),s,c,e,pe,'b3000000-0000-0000-0000-000000000003','2027-03-15',4,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Borrador aceptado'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.guardar_institucional_i(gen_random_uuid(),s,c,'30000000-0000-0000-0000-000000000003',pe,t,'2027-03-15',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Estudiante no matriculado'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF privado.rectificar_institucional_i(i,0,'Corrección ficticia',6,ARRAY[2],60,'Fluida','{"ritmo":2}','Ficticia')<>1 THEN RAISE EXCEPTION 'Rectificación incorrecta'; END IF;
 IF (SELECT pcpm FROM public.evaluaciones WHERE id=i)<>4 OR (SELECT pcpm FROM public.evaluaciones_institucionales_vigentes WHERE id=i)<>5 THEN RAISE EXCEPTION 'Original o vigente incorrecto'; END IF;
 BEGIN PERFORM privado.rectificar_institucional_i(i,0,'Versión desactualizada',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Versión obsoleta'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 IF privado.rectificar_institucional_i(i,1,'Corrección no lector',0,'{}',60,'No lector',NULL,'Ficticia')<>2 THEN RAISE EXCEPTION 'Segunda revisión incorrecta'; END IF;
 IF (SELECT precision_lectora FROM public.evaluaciones_institucionales_vigentes WHERE id=i) IS NOT NULL OR (SELECT pcpm FROM public.evaluaciones_institucionales_vigentes WHERE id=i)<>0 OR (SELECT count(*) FROM public.rectificaciones_institucionales WHERE evaluacion_id=i)<>2 THEN RAISE EXCEPTION 'No lector o historial incorrecto'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones_institucionales_vigentes WHERE id='b4000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Administrador no ve resultado'; END IF;
 BEGIN PERFORM privado.rectificar_institucional_i('b4000000-0000-0000-0000-000000000001',2,'Intento ficticio',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Rectificación ajena directa'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000002',true);
DO $$ BEGIN IF EXISTS(SELECT 1 FROM public.evaluaciones_institucionales_vigentes WHERE id='b4000000-0000-0000-0000-000000000001') OR EXISTS(SELECT 1 FROM public.rectificaciones_institucionales) THEN RAISE EXCEPTION 'Fuga intercolegial'; END IF; END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.auditoria_operaciones WHERE accion='evaluacion_corregida' AND objetivo_id='b4000000-0000-0000-0000-000000000001')<>2 THEN RAISE EXCEPTION 'Auditoría incompleta'; END IF;
 BEGIN UPDATE public.instrumentos_lectores SET texto='Texto modificado' WHERE id='b3000000-0000-0000-0000-000000000001'; RAISE EXCEPTION 'Instrumento mutable'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
UPDATE public.usuarios_establecimientos SET estado='revocado' WHERE usuario_id='10000000-0000-0000-0000-000000000003';
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM public.evaluaciones_institucionales_vigentes) THEN RAISE EXCEPTION 'Revocación ineficaz'; END IF;
 BEGIN PERFORM privado.rectificar_institucional_i('b4000000-0000-0000-0000-000000000001',2,'Intento revocado',6,'{}',60,'Fluida',NULL,'Ficticia'); RAISE EXCEPTION 'Rectificación revocada'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'I: guardado institucional, rectificación y auditoría comprobados' AS resultado;
