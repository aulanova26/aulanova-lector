-- Verificar carga, versión, nivel y acceso antes de publicar.
DO $$ BEGIN
 IF (SELECT count(*) FROM public.instrumentos_lectores WHERE codigo ~ '^G0[1-8][A-E]$')<>40 THEN RAISE EXCEPTION 'Banco incompleto'; END IF;
 IF EXISTS (SELECT n FROM generate_series(1,8) n WHERE (SELECT count(*) FROM public.instrumentos_lectores WHERE nivel=n AND codigo ~ '^G0[1-8][A-E]$')<>5) THEN RAISE EXCEPTION 'Nivel incompleto'; END IF;
 IF EXISTS(SELECT 1 FROM public.instrumentos_lectores WHERE codigo ~ '^G0[1-8][A-E]$' AND (publicado OR version<>1)) THEN RAISE EXCEPTION 'Estado o versión incorrecta'; END IF;
END $$;
SET ROLE authenticated;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM public.instrumentos_lectores WHERE codigo ~ '^G0[1-8][A-E]$') THEN RAISE EXCEPTION 'Borrador visible a cliente'; END IF;
END $$;
RESET ROLE;
BEGIN;
UPDATE public.instrumentos_lectores SET publicado=true WHERE codigo='G01A' AND version=1;
SET LOCAL ROLE authenticated;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.instrumentos_lectores WHERE codigo ~ '^G0[1-8][A-E]$')<>1 THEN RAISE EXCEPTION 'Visibilidad de publicación incorrecta'; END IF;
END $$;
ROLLBACK;
SELECT 'Banco preliminar: catálogo y RLS aprobados' AS resultado;
