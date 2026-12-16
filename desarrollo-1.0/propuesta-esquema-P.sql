-- P: comprobación previa de autorización de voz. Solo laboratorio.
BEGIN;
CREATE FUNCTION privado.preparar_audio_i_p(p_eval uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.evaluaciones e WHERE e.id=p_eval AND e.evaluador_id=auth.uid()
 AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,auth.uid())
 AND privado.consentimiento_i_l(e.establecimiento_id,e.estudiante_id) IS NOT NULL)
$$;
CREATE FUNCTION privado.preparar_audio_p_p(p_eval uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.evaluaciones_profesionales e JOIN public.cuentas_profesionales c ON c.usuario_id=e.propietario_id
 JOIN public.estudiantes_profesionales s ON s.id=e.estudiante_id AND s.propietario_id=e.propietario_id
 WHERE e.id=p_eval AND e.propietario_id=auth.uid() AND c.estado='activo' AND s.activo
 AND privado.consentimiento_p_l(e.propietario_id,e.estudiante_id) IS NOT NULL)
$$;
REVOKE ALL ON FUNCTION privado.preparar_audio_i_p(uuid),privado.preparar_audio_p_p(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.preparar_audio_i_p(uuid),privado.preparar_audio_p_p(uuid) TO authenticated;
COMMIT;
