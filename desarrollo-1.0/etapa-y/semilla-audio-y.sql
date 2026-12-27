-- Solo después de esquema-y.sql, semilla-y.sql y audio-y.sql en laboratorio.
DO $$ BEGIN
 IF (SELECT count(*) FROM auth.users)<>8 OR (SELECT count(*) FROM auth.users WHERE email LIKE '%@lectovia.invalid')<>8 OR
 (SELECT count(*) FROM public.estudiantes_profesionales)<>1 OR
 EXISTS(SELECT 1 FROM public.autorizaciones_audio_profesional) THEN RAISE EXCEPTION 'Destino no es laboratorio de audio'; END IF;
 INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision)
 SELECT propietario_id,id,'autorizado',now() FROM public.estudiantes_profesionales WHERE codigo='LAB-P-01';
END $$;
