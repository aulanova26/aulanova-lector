-- Propuesta D: escritura de evaluaciones. SOLO laboratorio local, pendiente de revisión.
-- No autoriza escritura de audio ni resuelve validación de métricas en servidor.
BEGIN;
CREATE FUNCTION privado.puede_registrar_evaluacion(p_establecimiento uuid,p_curso uuid,p_estudiante uuid,p_evaluador uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(p_evaluador=(select auth.uid())
 AND privado.puede_acceder_curso(p_establecimiento,p_curso)
 AND EXISTS(SELECT 1 FROM public.matriculas m
 WHERE m.establecimiento_id=p_establecimiento AND m.curso_id=p_curso
 AND m.estudiante_id=p_estudiante AND m.activo IS TRUE AND m.fecha_retiro IS NULL),false)
$$;
REVOKE ALL ON FUNCTION privado.puede_registrar_evaluacion(uuid,uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_registrar_evaluacion(uuid,uuid,uuid,uuid) TO authenticated;
ALTER TABLE public.evaluaciones ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.evaluaciones FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT ON public.evaluaciones TO authenticated;
DROP POLICY IF EXISTS evaluaciones_insertar ON public.evaluaciones;
CREATE POLICY evaluaciones_insertar ON public.evaluaciones FOR INSERT TO authenticated
 WITH CHECK (privado.puede_registrar_evaluacion(establecimiento_id,curso_id,estudiante_id,evaluador_id));
-- Antes de producción revisar TODAS las políticas permissive existentes y sustituir
-- escritura directa por RPC/backend que valide protocolo, métricas, instrumento y auditoría.
COMMIT;
