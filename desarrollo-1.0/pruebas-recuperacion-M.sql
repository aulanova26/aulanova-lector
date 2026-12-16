-- M: permisos restaurados y registros. La lectura es solo interna al laboratorio aislado.
BEGIN;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.audio_institucional_k WHERE estado='confirmado')<>1 OR (SELECT count(*) FROM public.audio_profesional_k WHERE estado='confirmado')<>1 OR (SELECT count(*) FROM privado.eventos_audio_l)<>4 THEN RAISE EXCEPTION 'No se recuperaron audios y auditoría simulados'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales WHERE id='d4000000-0000-0000-0000-000000000001' AND palabras_leidas=4 AND errores=0 AND calidad_lectora='Fluida') THEN RAISE EXCEPTION 'Evaluación profesional perdida'; END IF;
 IF EXISTS(SELECT 1 FROM storage.buckets WHERE id LIKE 'lectovia-audio-%' AND public) THEN RAISE EXCEPTION 'Bucket público restaurado'; END IF;
 IF has_function_privilege('authenticated','privado.confirmar_audio_i_l(uuid,text,bigint)','EXECUTE') OR has_function_privilege('authenticated','privado.confirmar_audio_p_l(uuid,text,bigint)','EXECUTE') OR has_table_privilege('anon','public.evaluaciones','SELECT') THEN RAISE EXCEPTION 'Permisos privilegiados restaurados incorrectamente'; END IF;
END $$;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM storage.objects)<>1 OR NOT EXISTS(SELECT 1 FROM public.audio_institucional_k) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Acceso de audio tras recuperación incorrecto'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales WHERE id='d4000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Propietario perdió acceso a evaluación'; END IF;
END $$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000002',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000002","aal":"aal2"}',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.evaluaciones_profesionales) OR EXISTS(SELECT 1 FROM public.evaluaciones WHERE establecimiento_id='00000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Fuga entre instituciones después de restaurar'; END IF;
END $$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000001","aal":"aal2"}',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM storage.objects)<>1 OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Administrador restaurado con acceso incorrecto'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'M: datos, roles y separación de acceso recuperados' AS resultado;
