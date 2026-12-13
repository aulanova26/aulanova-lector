-- Propuesta E: control de generación de informes. Laboratorio, NO aplicar remotamente.
BEGIN;
CREATE FUNCTION privado.puede_generar_informe(p_establecimiento uuid,p_curso uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(privado.puede_acceder_curso(p_establecimiento,p_curso) AND (
 privado.rol_establecimiento(p_establecimiento) IN ('administrador','coordinador','docente')
 OR EXISTS(SELECT 1 FROM public.usuarios_establecimientos ue
 WHERE ue.usuario_id=(select auth.uid()) AND ue.establecimiento_id=p_establecimiento
 AND ue.estado='activo' AND ue.rol='evaluador' AND ue.informes_autorizados)),false)
$$;
REVOKE ALL ON FUNCTION privado.puede_generar_informe(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_generar_informe(uuid,uuid) TO authenticated;
-- Pendiente: utilizar este predicado en un RPC/servicio que genere informes y audite exportaciones.
-- No implica ocultar resultados ya legibles por el evaluador ni impide copias manuales.
COMMIT;
