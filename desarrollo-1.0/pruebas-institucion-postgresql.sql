-- Pruebas de propuesta C sobre fixture A/B ya poblada. Sin datos reales.
INSERT INTO public.perfiles VALUES ('10000000-0000-0000-0000-000000000004'),('10000000-0000-0000-0000-000000000005');
INSERT INTO public.usuarios_establecimientos(usuario_id,establecimiento_id,rol,gestion_delegada) VALUES
 ('10000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000001','coordinador',true),
 ('10000000-0000-0000-0000-000000000005','00000000-0000-0000-0000-000000000001','evaluador',false);
INSERT INTO public.docentes_cursos VALUES
 ('10000000-0000-0000-0000-000000000005','00000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001');
SET ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000004',false);
DO $$ BEGIN
 IF NOT privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000001','evaluador')
 OR privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000001','administrador')
 OR privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000001','coordinador')
 OR privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000002','docente') THEN
  RAISE EXCEPTION 'Delegación incorrecta';
 END IF;
 BEGIN
  UPDATE public.usuarios_establecimientos SET rol='administrador'
    WHERE usuario_id='10000000-0000-0000-0000-000000000004';
  RAISE EXCEPTION 'Autoescalada permitida';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000005',false);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.evaluaciones)<>1 OR
    (SELECT count(*) FROM public.errores_lectura)<>1 OR
    privado.puede_acceder_curso('00000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002')
    OR privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000001','docente') THEN
  RAISE EXCEPTION 'Aislamiento de evaluador incorrecto';
 END IF;
END $$;
RESET ROLE;
UPDATE public.usuarios_establecimientos SET estado='revocado'
 WHERE usuario_id='10000000-0000-0000-0000-000000000005';
SET ROLE authenticated;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.evaluaciones)<>0 OR
    (SELECT count(*) FROM public.errores_lectura)<>0 OR
    (SELECT count(*) FROM public.periodos_evaluacion)<>0 THEN
  RAISE EXCEPTION 'Revocación no efectiva';
 END IF;
END $$;
RESET ROLE;
UPDATE public.usuarios_establecimientos SET gestion_delegada=false
 WHERE usuario_id='10000000-0000-0000-0000-000000000004';
SET ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000004',false);
DO $$ BEGIN
 IF privado.puede_gestionar_perfil('00000000-0000-0000-0000-000000000001','evaluador') THEN
  RAISE EXCEPTION 'Delegación retirada todavía permite gestión';
 END IF;
END $$;
RESET ROLE;
SELECT 'Comprobaciones de membresías y evaluador superadas' AS resultado;
