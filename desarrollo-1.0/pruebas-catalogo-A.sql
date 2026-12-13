-- SOLO LOCAL, después de propuesta A. Pruebas de catálogo, no pruebas de acceso efectivo.
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['periodos_evaluacion','instrumentos_lectores','errores_lectura','autorizaciones_audio'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public' AND c.relname=t AND c.relrowsecurity) THEN
      RAISE EXCEPTION 'RLS ausente: %',t;
    END IF;
    IF has_table_privilege('anon','public.'||t,'SELECT') OR has_table_privilege('anon','public.'||t,'INSERT')
      OR has_table_privilege('anon','public.'||t,'UPDATE') OR has_table_privilege('anon','public.'||t,'DELETE') THEN
      RAISE EXCEPTION 'Acceso anon inesperado: %',t;
    END IF;
    IF has_table_privilege('authenticated','public.'||t,'INSERT')
      OR has_table_privilege('authenticated','public.'||t,'UPDATE')
      OR has_table_privilege('authenticated','public.'||t,'DELETE') THEN
      RAISE EXCEPTION 'Escritura cliente inesperada: %',t;
    END IF;
    IF NOT has_table_privilege('authenticated','public.'||t,'SELECT') THEN
      RAISE EXCEPTION 'Lectura autenticada ausente: %',t;
    END IF;
  END LOOP;
  IF (SELECT count(*) FROM pg_constraint WHERE conrelid='public.evaluaciones'::regclass
      AND conname IN ('eval_periodo_requiere_anio','eval_curso_anio_fk','eval_periodo_est_anio_fk','eval_prosodia_estructura')) <> 4 THEN
    RAISE EXCEPTION 'Restricciones de evaluación incompletas';
  END IF;
END $$;
-- Pruebas de integración pendientes: fixtures colegio A/B, profesor asignado/no asignado,
-- coordinación, usuario anónimo, período de otro colegio/año, prosodia fuera de escala,
-- catálogo no publicado, error con evaluación de otro colegio, acceso audio sin permiso,
-- revocación, reintentos, restauración. No considerar aprobación solo por este DO.
