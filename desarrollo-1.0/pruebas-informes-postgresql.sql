-- Ejecutar después de pruebas D, con identidades de laboratorio.
DO $$ BEGIN
 IF has_function_privilege('anon','privado.puede_generar_informe(uuid,uuid)','EXECUTE') THEN
 RAISE EXCEPTION 'Función accesible anónimamente';END IF;
END $$;
SET ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000005',false);
DO $$ BEGIN
 IF privado.puede_generar_informe('00000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Informe sin autorización';END IF;
END $$;
RESET ROLE;
UPDATE public.usuarios_establecimientos SET informes_autorizados=true WHERE usuario_id='10000000-0000-0000-0000-000000000005';
SET ROLE authenticated;
DO $$ BEGIN
 IF NOT privado.puede_generar_informe('00000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Informe autorizado denegado';END IF;
 IF privado.puede_generar_informe('00000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002') THEN RAISE EXCEPTION 'Informe cruzado permitido';END IF;
END $$;
RESET ROLE;
UPDATE public.usuarios_establecimientos SET estado='revocado' WHERE usuario_id='10000000-0000-0000-0000-000000000005';
SET ROLE authenticated;
DO $$ BEGIN
 IF privado.puede_generar_informe('00000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001') THEN RAISE EXCEPTION 'Informe tras revocación';END IF;
END $$;
RESET ROLE;
SELECT 'Permiso de generación de informes: aprobado' AS resultado;
