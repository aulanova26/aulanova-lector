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
 IF has_function_privilege('anon','public.lectovia_reservar_audio_t(text,uuid,bigint)','EXECUTE') THEN RAISE EXCEPTION 'Acceso anónimo'; END IF;
 BEGIN PERFORM public.lectovia_reservar_audio_t('institucional','d4000000-0000-0000-0000-000000000002',400); RAISE EXCEPTION 'Sin autorización'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por) VALUES ('00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','autorizado',now()-interval '3 days','10000000-0000-0000-0000-000000000001');
INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','autorizado',now()-interval '3 days');
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000002',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000002","aal":"aal2"}',true);
DO $$ BEGIN
 BEGIN PERFORM public.lectovia_reservar_audio_t('profesional','d4000000-0000-0000-0000-000000000001',400); RAISE EXCEPTION 'Cuenta ajena'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ DECLARE a text; ev uuid; r jsonb;
BEGIN
 FOREACH a IN ARRAY ARRAY['profesional','institucional'] LOOP
  ev:=CASE WHEN a='profesional' THEN 'd4000000-0000-0000-0000-000000000001'::uuid ELSE 'd4000000-0000-0000-0000-000000000002'::uuid END;
  BEGIN PERFORM public.lectovia_reservar_audio_t(a,ev,1920046); RAISE EXCEPTION 'Exceso'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  r:=public.lectovia_reservar_audio_t(a,ev,400);
  IF r->>'estado' IS DISTINCT FROM 'pendiente' OR r->>'evaluacion_id' IS DISTINCT FROM ev::text OR
    r->>'ruta' IS DISTINCT FROM (coalesce(r->>'propietario_id',r->>'establecimiento_id')||'/'||ev::text||'/'||(r->>'id')||'.wav')
    OR r IS DISTINCT FROM public.lectovia_reservar_audio_t(a,ev,400) THEN RAISE EXCEPTION 'Reserva incorrecta'; END IF;
 END LOOP;
END $$;
ROLLBACK;
