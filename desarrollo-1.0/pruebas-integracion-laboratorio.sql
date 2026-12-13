-- Fixture A/B tras propuestas. Cualquier error aborta el laboratorio.
INSERT INTO public.periodos_evaluacion(id,establecimiento_id,anio,codigo,nombre,inicio,fin) VALUES
 ('50000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',2027,'marzo','Marzo','2027-03-01','2027-03-31'),
 ('50000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002',2027,'marzo','Marzo','2027-03-01','2027-03-31');
INSERT INTO public.licencias_establecimientos(establecimiento_id,inicio,fin,cupos,tarifa_clp,estado)
 SELECT id,'2027-03-01','2027-12-31',640,2500,'activa' FROM public.establecimientos;
INSERT INTO public.identidad_establecimientos(establecimiento_id,nombre_visible)
 SELECT id,'Colegio ficticio' FROM public.establecimientos;
INSERT INTO public.errores_lectura(evaluacion_id,establecimiento_id,posicion,tipo,secuencia)
 SELECT id,establecimiento_id,1,'omision',1 FROM public.evaluaciones;
INSERT INTO public.instrumentos_lectores(codigo,version,nivel,titulo,texto,publicado)
 VALUES ('TEST',1,1,'Publicado','Texto sintético',true),('TEST',2,1,'Borrador','Texto sintético',false);
DO $$ BEGIN
 BEGIN
  UPDATE public.evaluaciones SET anio_escolar=2027,periodo_id='50000000-0000-0000-0000-000000000002'
   WHERE id='40000000-0000-0000-0000-000000000001';
  RAISE EXCEPTION 'Período ajeno aceptado';
 EXCEPTION WHEN foreign_key_violation THEN NULL; END;
 BEGIN
  UPDATE public.evaluaciones SET prosodia='{"ritmo":4}' WHERE id='40000000-0000-0000-0000-000000000001';
  RAISE EXCEPTION 'Prosodia inválida aceptada';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
  INSERT INTO public.licencias_establecimientos(establecimiento_id,inicio,fin,cupos,tarifa_clp,estado)
   VALUES ('00000000-0000-0000-0000-000000000001','2027-03-01','2027-12-31',640,2500,'activa');
  RAISE EXCEPTION 'Licencia duplicada aceptada';
 EXCEPTION WHEN unique_violation THEN NULL; END;
END $$;
SET ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000001',false);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.periodos_evaluacion)<>1 OR
    (SELECT count(*) FROM public.licencias_establecimientos)<>1 OR
    (SELECT count(*) FROM public.identidad_establecimientos)<>1 OR
    (SELECT count(*) FROM public.errores_lectura)<>1 OR
    (SELECT count(*) FROM public.instrumentos_lectores)<>1 THEN
  RAISE EXCEPTION 'Administrador A: visibilidad incorrecta';
 END IF;
 IF EXISTS(SELECT 1 FROM public.licencias_establecimientos WHERE establecimiento_id='00000000-0000-0000-0000-000000000002') THEN
  RAISE EXCEPTION 'Licencia colegio B visible para A';
 END IF;
 BEGIN
  PERFORM 1 FROM public.auditoria_operaciones;
  RAISE EXCEPTION 'Auditoría expuesta';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',false);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.licencias_establecimientos)<>0 OR
    (SELECT count(*) FROM public.errores_lectura)<>0 OR
    (SELECT count(*) FROM public.identidad_establecimientos)<>1 THEN
  RAISE EXCEPTION 'Docente sin asignación: visibilidad incorrecta';
 END IF;
END $$;
RESET ROLE;
INSERT INTO public.docentes_cursos VALUES ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001');
SET ROLE authenticated;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.errores_lectura)<>1 THEN RAISE EXCEPTION 'Docente asignado: visibilidad incorrecta'; END IF;
END $$;
RESET ROLE;
SELECT 'Comprobaciones de fixture superadas' AS resultado;
