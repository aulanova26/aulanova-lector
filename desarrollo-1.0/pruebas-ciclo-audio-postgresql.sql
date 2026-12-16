-- L: pruebas de estados y consentimiento. Storage simulado; sin grabaciones reales.
BEGIN;
INSERT INTO auth.users(id,email_confirmed_at) VALUES
 ('10000000-0000-0000-0000-000000000001',now()),('10000000-0000-0000-0000-000000000003',now()),('10000000-0000-0000-0000-000000000002',now());
INSERT INTO auth.sessions(id,user_id,aal) VALUES
 ('d9000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','aal2'),
 ('d9000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000003','aal1'),
 ('d9000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','aal2');
INSERT INTO public.anios_vigentes VALUES ('00000000-0000-0000-0000-000000000001',2027),('00000000-0000-0000-0000-000000000002',2027);
INSERT INTO public.cuentas_profesionales(usuario_id,estado,cupo) VALUES ('10000000-0000-0000-0000-000000000003','activo',30);
INSERT INTO public.estudiantes_profesionales(id,propietario_id,codigo,nombre,nivel_escolar) VALUES ('d2000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003','FIC-K','Estudiante ficticio K',4);
INSERT INTO public.instrumentos_lectores(id,codigo,version,nivel,titulo,texto,publicado) VALUES ('d3000000-0000-0000-0000-000000000001','FIC-K',1,4,'Prueba ficticia','uno dos tres cuatro',true);
INSERT INTO public.evaluaciones_profesionales(id,propietario_id,estudiante_id,instrumento_id,nivel_escolar,fecha,duracion_segundos,palabras_leidas,errores,calidad_lectora) VALUES ('d4000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','d3000000-0000-0000-0000-000000000001',4,'2027-03-15',60,4,0,'Fluida');
INSERT INTO public.evaluaciones(id,establecimiento_id,estudiante_id,curso_id,evaluador_id) VALUES ('d4000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 BEGIN PERFORM privado.reservar_audio_i_l('d4000000-0000-0000-0000-000000000002','audio/webm',400); RAISE EXCEPTION 'Reserva sin consentimiento'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
DO $$ BEGIN
 BEGIN PERFORM privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400); RAISE EXCEPTION 'Reserva sin consentimiento'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','autorizado',now()-interval '3 days','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','autorizado',now()-interval '3 days');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000002',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000002","aal":"aal2"}',true);
DO $$ BEGIN
 BEGIN PERFORM privado.reservar_audio_i_l('d4000000-0000-0000-0000-000000000002','audio/webm',400); RAISE EXCEPTION 'Reserva ajena'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
DO $$ BEGIN
 BEGIN PERFORM privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400); RAISE EXCEPTION 'Reserva ajena'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
SELECT set_config('lectovia.audio_i',privado.reservar_audio_i_l('d4000000-0000-0000-0000-000000000002','audio/webm',400)::text,true);
DO $$ BEGIN
 IF privado.reservar_audio_i_l('d4000000-0000-0000-0000-000000000002','audio/webm',400)<>current_setting('lectovia.audio_i')::uuid THEN RAISE EXCEPTION 'Reintento duplicado'; END IF;
 BEGIN PERFORM privado.reservar_audio_i_l('d4000000-0000-0000-0000-000000000002','audio/webm',401); RAISE EXCEPTION 'Cambio de tamaño aceptado'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.confirmar_audio_i_l(current_setting('lectovia.audio_i')::uuid,'audio/webm',400); RAISE EXCEPTION 'Confirmación directa'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO storage.objects(bucket_id,name,metadata) SELECT 'lectovia-audio-institucional',ruta,'{"size":400,"mimetype":"audio/webm"}'::jsonb FROM public.audio_institucional_k WHERE id=current_setting('lectovia.audio_i')::uuid;
 IF EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='lectovia-audio-institucional') THEN RAISE EXCEPTION 'Objeto pendiente visible'; END IF;
END $$;
SELECT set_config('lectovia.audio_p',privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400)::text,true);
DO $$ BEGIN
 IF privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400)<>current_setting('lectovia.audio_p')::uuid THEN RAISE EXCEPTION 'Reintento duplicado'; END IF;
 BEGIN PERFORM privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',401); RAISE EXCEPTION 'Cambio de tamaño aceptado'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.confirmar_audio_p_l(current_setting('lectovia.audio_p')::uuid,'audio/webm',400); RAISE EXCEPTION 'Confirmación directa'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO storage.objects(bucket_id,name,metadata) SELECT 'lectovia-audio-profesional',ruta,'{"size":400,"mimetype":"audio/webm"}'::jsonb FROM public.audio_profesional_k WHERE id=current_setting('lectovia.audio_p')::uuid;
 IF EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='lectovia-audio-profesional') THEN RAISE EXCEPTION 'Objeto pendiente visible'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 BEGIN PERFORM privado.confirmar_audio_i_l(current_setting('lectovia.audio_i')::uuid,'audio/webm',399); RAISE EXCEPTION 'Confirmación de archivo inválido'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM privado.confirmar_audio_i_l(current_setting('lectovia.audio_i')::uuid,'audio/webm',400);
 PERFORM privado.confirmar_audio_i_l(current_setting('lectovia.audio_i')::uuid,'audio/webm',400);
END $$;
DO $$ BEGIN
 BEGIN PERFORM privado.confirmar_audio_p_l(current_setting('lectovia.audio_p')::uuid,'audio/webm',399); RAISE EXCEPTION 'Confirmación de archivo inválido'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM privado.confirmar_audio_p_l(current_setting('lectovia.audio_p')::uuid,'audio/webm',400);
 PERFORM privado.confirmar_audio_p_l(current_setting('lectovia.audio_p')::uuid,'audio/webm',400);
END $$;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN IF (SELECT count(*) FROM storage.objects)<>2 THEN RAISE EXCEPTION 'Acceso confirmado incorrecto'; END IF; END $$;
RESET ROLE;
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','revocado',now()-interval '2 days','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','revocado',now()-interval '2 days');
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','autorizado',now()-interval '1 days','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','autorizado',now()-interval '1 days');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.audio_institucional_k) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Nueva autorización reactivó audio antiguo'; END IF;
 BEGIN PERFORM privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400); RAISE EXCEPTION 'Duplicado tras renovación'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM privado.solicitar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid); RAISE EXCEPTION 'Evaluador borró audio confirmado'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM privado.solicitar_borrado_audio_p_l(current_setting('lectovia.audio_p')::uuid);
 BEGIN PERFORM privado.cerrar_borrado_audio_p_l(current_setting('lectovia.audio_p')::uuid); RAISE EXCEPTION 'Cierre directo'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000001","aal":"aal2"}',true);
SELECT privado.solicitar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid);
SELECT privado.solicitar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid);
RESET ROLE;
DO $$ BEGIN
 BEGIN PERFORM privado.cerrar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid); RAISE EXCEPTION 'Borrado cerrado con archivo existente'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
-- Solo el fixture imita la eliminación por API; no usar DELETE SQL de Storage en producción.
DELETE FROM storage.objects WHERE bucket_id='lectovia-audio-institucional' AND name=(SELECT ruta FROM public.audio_institucional_k WHERE id=current_setting('lectovia.audio_i')::uuid);
SELECT privado.cerrar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid);
SELECT privado.cerrar_borrado_audio_i_l(current_setting('lectovia.audio_i')::uuid);
DO $$ BEGIN
 BEGIN PERFORM privado.cerrar_borrado_audio_p_l(current_setting('lectovia.audio_p')::uuid); RAISE EXCEPTION 'Borrado cerrado con archivo existente'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
-- Solo el fixture imita la eliminación por API; no usar DELETE SQL de Storage en producción.
DELETE FROM storage.objects WHERE bucket_id='lectovia-audio-profesional' AND name=(SELECT ruta FROM public.audio_profesional_k WHERE id=current_setting('lectovia.audio_p')::uuid);
SELECT privado.cerrar_borrado_audio_p_l(current_setting('lectovia.audio_p')::uuid);
SELECT privado.cerrar_borrado_audio_p_l(current_setting('lectovia.audio_p')::uuid);
DO $$ BEGIN
 IF (SELECT count(*) FROM privado.eventos_audio_l)<>8 THEN RAISE EXCEPTION 'Eventos duplicados o ausentes'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones WHERE id='d4000000-0000-0000-0000-000000000002') OR NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales WHERE id='d4000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Evaluación eliminada junto al audio'; END IF;
END $$;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
SELECT set_config('lectovia.audio_nuevo',privado.reservar_audio_p_l('d4000000-0000-0000-0000-000000000001','audio/webm',400)::text,true);
RESET ROLE;
UPDATE public.audio_profesional_k SET vence_en=now()-interval '1 minute' WHERE id=current_setting('lectovia.audio_nuevo')::uuid;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Reserva expirada visible'; END IF;
 BEGIN INSERT INTO storage.objects(bucket_id,name) VALUES ('lectovia-audio-profesional','10000000-0000-0000-0000-000000000003/d4000000-0000-0000-0000-000000000001/'||current_setting('lectovia.audio_nuevo')||'.webm'); RAISE EXCEPTION 'Carga expirada'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'L: reserva, confirmación, consentimiento específico, expiración y borrado lógico comprobados' AS resultado;
