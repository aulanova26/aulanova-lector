-- Pruebas J: identidad y sesiones ficticias, sin contraseñas ni JWT reales.
BEGIN;
INSERT INTO auth.users(id,email_confirmed_at) VALUES
 ('10000000-0000-0000-0000-000000000001',now()),
 ('10000000-0000-0000-0000-000000000003',now()),
 ('c1000000-0000-0000-0000-000000000001',now()),
 ('c1000000-0000-0000-0000-000000000002',NULL);
INSERT INTO auth.sessions(id,user_id,aal) VALUES
 ('c9000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','aal1'),
 ('c9000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000003','aal1'),
 ('c9000000-0000-0000-0000-000000000004','c1000000-0000-0000-0000-000000000001','aal2'),
 ('c9000000-0000-0000-0000-000000000005','c1000000-0000-0000-0000-000000000002','aal1');
INSERT INTO public.perfiles(id) VALUES ('c1000000-0000-0000-0000-000000000001'),('c1000000-0000-0000-0000-000000000002');
INSERT INTO public.cuentas_centrales VALUES ('c1000000-0000-0000-0000-000000000001','administrador','activo');
INSERT INTO public.cuentas_profesionales(usuario_id,estado,cupo) VALUES ('10000000-0000-0000-0000-000000000003','activo',30);
INSERT INTO public.estudiantes_profesionales(id,propietario_id,codigo,nombre,nivel_escolar) VALUES ('c2000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003','FIC-J','Estudiante ficticio J',4);
INSERT INTO public.instrumentos_lectores(id,codigo,version,nivel,titulo,texto,publicado) VALUES ('c3000000-0000-0000-0000-000000000001','FIC-J',1,4,'Prueba ficticia','uno dos tres cuatro',true);
INSERT INTO public.anios_vigentes VALUES ('00000000-0000-0000-0000-000000000001',2027);
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000001","aal":"aal1","user_metadata":{"rol":"administrador"}}',true);
DO $$ BEGIN
 IF NOT privado.sesion_vigente_j(false) OR privado.sesion_vigente_j(true) THEN RAISE EXCEPTION 'Sesión AAL1 incorrecta'; END IF;
 IF privado.rol_establecimiento('00000000-0000-0000-0000-000000000001') IS NOT NULL OR EXISTS(SELECT 1 FROM public.evaluaciones) THEN RAISE EXCEPTION 'Administrador sin MFA accede'; END IF;
 IF (privado.contextos_j()#>>'{instituciones,0,requiere_mfa}') IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'Aviso MFA ausente'; END IF;
END $$;
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000001","aal":"aal2"}',true);
DO $$ BEGIN IF privado.sesion_vigente_j(true) THEN RAISE EXCEPTION 'MFA de sesión no coincide'; END IF; END $$;
RESET ROLE;
UPDATE auth.sessions SET aal='aal2' WHERE id='c9000000-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;
DO $$ BEGIN
 IF NOT privado.sesion_vigente_j(true) OR privado.rol_establecimiento('00000000-0000-0000-0000-000000000001') IS DISTINCT FROM 'administrador' OR NOT EXISTS(SELECT 1 FROM public.evaluaciones) THEN RAISE EXCEPTION 'Administrador con MFA denegado'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000003","aal":"aal1","user_metadata":{"rol":"administrador"}}',true);
DO $$ BEGIN
 IF privado.rol_establecimiento('00000000-0000-0000-0000-000000000001') IS DISTINCT FROM 'docente' OR (privado.contextos_j()->>'profesional') IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'Contexto dual incorrecto'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones) OR EXISTS(SELECT 1 FROM public.cuentas_centrales) THEN RAISE EXCEPTION 'Acceso docente incorrecto'; END IF;
 PERFORM privado.guardar_profesional_h('c4000000-0000-0000-0000-000000000001','c2000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000001','2027-03-15',4,'{}',60,'Fluida',NULL,'');
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales WHERE id='c4000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Guardado con sesión válida denegado'; END IF;
END $$;
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000001","aal":"aal2"}',true);
DO $$ BEGIN
 IF privado.sesion_vigente_j(false) OR EXISTS(SELECT 1 FROM public.cuentas_profesionales) THEN RAISE EXCEPTION 'Sesión ajena aceptada'; END IF;
 BEGIN PERFORM privado.contextos_j(); RAISE EXCEPTION 'Contexto ajeno'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('lectovia.test_uid','c1000000-0000-0000-0000-000000000001',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000004","aal":"aal2"}',true);
DO $$ BEGIN
 IF (privado.contextos_j()->>'central') IS DISTINCT FROM 'administrador' OR EXISTS(SELECT 1 FROM public.evaluaciones) OR EXISTS(SELECT 1 FROM public.estudiantes_profesionales) THEN RAISE EXCEPTION 'Central accede a datos pedagógicos'; END IF;
END $$;
SELECT set_config('lectovia.test_uid','c1000000-0000-0000-0000-000000000002',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000005","aal":"aal1"}',true);
DO $$ BEGIN IF privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Correo no verificado aceptado'; END IF; END $$;
RESET ROLE;
DELETE FROM auth.sessions WHERE id='c9000000-0000-0000-0000-000000000003';
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"c9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF privado.sesion_vigente_j(false) OR EXISTS(SELECT 1 FROM public.evaluaciones) OR EXISTS(SELECT 1 FROM public.cuentas_profesionales) THEN RAISE EXCEPTION 'Sesión revocada conserva acceso'; END IF;
 BEGIN PERFORM privado.guardar_profesional_h(gen_random_uuid(),'c2000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000001','2027-03-15',0,'{}',60,'No lector',NULL,''); RAISE EXCEPTION 'Escritura con sesión revocada'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'J: sesión, MFA y contextos comprobados' AS resultado;
