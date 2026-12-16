-- M: un evento POSTERIOR al respaldo, conservado fuera del snapshot en este fixture.
-- Reproduce una revocación antes de considerar la base restaurada apta para servir solicitudes.
BEGIN;
INSERT INTO public.autorizaciones_audio(id,establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por)
 VALUES('e8000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','revocado',now(),'10000000-0000-0000-0000-000000000001')
 ON CONFLICT(id) DO NOTHING;
COMMIT;
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('lectovia.test_uid','10000000-0000-0000-0000-000000000003',true);
SELECT set_config('lectovia.test_jwt','{"session_id":"d9000000-0000-0000-0000-000000000003","aal":"aal1"}',true);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM storage.objects) OR EXISTS(SELECT 1 FROM public.audio_institucional_k) OR EXISTS(SELECT 1 FROM public.audio_profesional_k) THEN RAISE EXCEPTION 'Una recuperación antigua reactivó voz revocada'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.evaluaciones WHERE id='d4000000-0000-0000-0000-000000000002') THEN RAISE EXCEPTION 'Se perdió evaluación al bloquear la voz'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'M: revocación posterior al snapshot reaplicada sin perder evaluación' AS resultado;
