-- K: simulación de objetos, autorización de voz y revocación. Sin archivos reales.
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
INSERT INTO public.audio_institucional_k(id,establecimiento_id,evaluacion_id,actor_id,ruta,formato,bytes) VALUES ('d5000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','d4000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001/d4000000-0000-0000-0000-000000000002/d5000000-0000-0000-0000-000000000001.webm','audio/webm',400);
INSERT INTO public.audio_profesional_k(id,propietario_id,evaluacion_id,ruta,formato,bytes) VALUES ('d5000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000003','d4000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003/d4000000-0000-0000-0000-000000000001/d5000000-0000-0000-0000-000000000002.webm','audio/webm',400);
INSERT INTO storage.objects(bucket_id,name) VALUES ('grabaciones-lectura','historico-ficticio.webm');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) OR EXISTS(SELECT 1 FROM public.audio_institucional_k) THEN RAISE EXCEPTION 'Audio visible sin autorización'; END IF;
 BEGIN INSERT INTO storage.objects(bucket_id,name) VALUES ('lectovia-audio-profesional','10000000-0000-0000-0000-000000000003/d4000000-0000-0000-0000-000000000001/d5000000-0000-0000-0000-000000000002.webm'); RAISE EXCEPTION 'Subida sin autorización'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','autorizado',now()-interval '2 days','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','autorizado',now()-interval '2 days');
SET LOCAL ROLE authenticated;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.audio_profesional_k)<>1 OR (SELECT count(*) FROM public.audio_institucional_k)<>1 THEN RAISE EXCEPTION 'Reserva no visible'; END IF;
 INSERT INTO storage.objects(bucket_id,name) SELECT 'lectovia-audio-profesional',ruta FROM public.audio_profesional_k;
 INSERT INTO storage.objects(bucket_id,name) SELECT 'lectovia-audio-institucional',ruta FROM public.audio_institucional_k;
 IF EXISTS(SELECT 1 FROM storage.objects) THEN RAISE EXCEPTION 'Objeto sin confirmar visible'; END IF;
 BEGIN INSERT INTO storage.objects(bucket_id,name) VALUES ('lectovia-audio-profesional','ruta-inventada.webm'); RAISE EXCEPTION 'Ruta arbitraria aceptada'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
UPDATE public.audio_institucional_k SET estado='confirmado';
UPDATE public.audio_profesional_k SET estado='confirmado';
SET LOCAL ROLE authenticated;
DO $$ BEGIN
 IF (SELECT count(*) FROM storage.objects)<>2 THEN RAISE EXCEPTION 'Reproducción autorizada denegada'; END IF;
 UPDATE storage.objects SET name='reemplazo.webm' WHERE bucket_id='lectovia-audio-profesional';
 IF FOUND THEN RAISE EXCEPTION 'Sobrescritura permitida'; END IF;
 DELETE FROM storage.objects WHERE bucket_id='lectovia-audio-institucional';
 IF FOUND THEN RAISE EXCEPTION 'Borrado directo permitido'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000002',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000002","aal":"aal2"}',true);
DO $$ BEGIN IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.audio_institucional_k) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Fuga de audio entre cuentas'; END IF; END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000001","aal":"aal2"}',true);
DO $$ BEGIN IF (SELECT count(*) FROM storage.objects)<>1 OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Separación institucional/profesional incorrecta'; END IF; END $$;
RESET ROLE;
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','revocado',now()-interval '1 day','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','revocado',now()-interval '1 day');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.audio_institucional_k) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Revocación de voz ineficaz'; END IF; END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM storage.objects)<>3 OR NOT EXISTS(SELECT 1 FROM public.evaluaciones WHERE id='d4000000-0000-0000-0000-000000000002') THEN RAISE EXCEPTION 'Revocación elimina registros'; END IF;
 IF EXISTS(SELECT 1 FROM storage.buckets WHERE id LIKE 'lectovia-audio-%' AND public) THEN RAISE EXCEPTION 'Bucket público'; END IF;
END $$;
ROLLBACK;
SELECT 'K: aislamiento, autorización, confirmación y revocación de audio comprobados' AS resultado;
