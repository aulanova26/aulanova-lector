-- O: historial individual y revisión de mediciones sobre vistas vigentes. Solo laboratorio.
-- SECURITY INVOKER: RLS conserva el alcance. Permiso especial de informe institucional antes de extraer resultados.
BEGIN;

CREATE FUNCTION privado.historial_i_o(p_est uuid,p_estudiante uuid,p_informe boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE salida jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.estudiantes e WHERE e.id=p_estudiante AND e.establecimiento_id=p_est) THEN
 RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 IF p_informe AND NOT privado.puede_informe_individual(p_est,p_estudiante) THEN RAISE EXCEPTION 'Informe no autorizado' USING ERRCODE='42501'; END IF;
 WITH datos AS (
 SELECT v.id,(v.fecha AT TIME ZONE 'America/Santiago')::date AS fecha,v.revision,v.pcpm,v.precision_lectora,v.calidad_lectora,v.instrumento_id,v.medicion,
 i.titulo,i.version
 FROM public.evaluaciones_institucionales_vigentes v LEFT JOIN public.instrumentos_lectores i ON i.id=v.instrumento_id
 WHERE v.estudiante_id=p_estudiante AND v.establecimiento_id=p_est
 ), pagina AS (
 SELECT * FROM datos ORDER BY fecha DESC NULLS LAST,id DESC LIMIT 200
 ), validos AS (SELECT * FROM datos WHERE fecha IS NOT NULL AND pcpm IS NOT NULL),
 ultima AS (SELECT * FROM validos WHERE fecha=(SELECT max(fecha) FROM validos))
 SELECT jsonb_build_object('estudiante_id',p_estudiante,'total',(SELECT count(*) FROM datos),
 'resultados_validos',(SELECT count(*) FROM validos),
 'limite',200,'truncado',(SELECT count(*) FROM datos)>200,
 'evaluaciones',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha DESC NULLS LAST,id DESC) FROM pagina p),'[]'::jsonb),
 'informe',p_informe,'ultima_fecha',(SELECT max(fecha) FROM validos),'resultados_ultima_fecha',(SELECT count(*) FROM ultima),
 'ultimo',(SELECT to_jsonb(u) FROM ultima u WHERE (SELECT count(*) FROM ultima)=1))
 INTO salida;
 RETURN salida;
END $$;
CREATE FUNCTION privado.revisiones_i_o(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE e public.evaluaciones_institucionales_vigentes%ROWTYPE; original jsonb; revisiones jsonb; editable boolean;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_institucionales_vigentes WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 SELECT t.solicitud->'medicion' INTO original FROM public.evaluaciones t WHERE t.id=p_id;
 SELECT coalesce(jsonb_agg(jsonb_build_object('revision',r.revision,'motivo',r.motivo,'anterior',r.anterior,'nuevo',r.nuevo,'creado_en',r.creado_en) ORDER BY r.revision),'[]'::jsonb)
 INTO revisiones FROM public.rectificaciones_institucionales r WHERE r.evaluacion_id=p_id;
 editable:=original IS NOT NULL AND e.evaluador_id=auth.uid() AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,auth.uid());
 RETURN jsonb_build_object('id',p_id,'revision',e.revision,'original',original,'vigente',e.medicion,'rectificable',coalesce(editable,false),'revisiones',revisiones);
END $$;
REVOKE ALL ON FUNCTION privado.historial_i_o(uuid,uuid,boolean),privado.revisiones_i_o(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.historial_i_o(uuid,uuid,boolean),privado.revisiones_i_o(uuid) TO authenticated;

CREATE FUNCTION privado.historial_p_o(p_estudiante uuid,p_informe boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE salida jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.estudiantes_profesionales e WHERE e.id=p_estudiante) THEN
 RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 
 WITH datos AS (
 SELECT v.id,v.fecha AS fecha,v.revision,v.pcpm,v.precision_lectora,v.calidad_lectora,v.instrumento_id,v.medicion,
 i.titulo,i.version
 FROM public.evaluaciones_profesionales_vigentes v LEFT JOIN public.instrumentos_lectores i ON i.id=v.instrumento_id
 WHERE v.estudiante_id=p_estudiante
 ), pagina AS (
 SELECT * FROM datos ORDER BY fecha DESC NULLS LAST,id DESC LIMIT 200
 ), validos AS (SELECT * FROM datos WHERE fecha IS NOT NULL AND pcpm IS NOT NULL),
 ultima AS (SELECT * FROM validos WHERE fecha=(SELECT max(fecha) FROM validos))
 SELECT jsonb_build_object('estudiante_id',p_estudiante,'total',(SELECT count(*) FROM datos),
 'resultados_validos',(SELECT count(*) FROM validos),
 'limite',200,'truncado',(SELECT count(*) FROM datos)>200,
 'evaluaciones',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha DESC NULLS LAST,id DESC) FROM pagina p),'[]'::jsonb),
 'informe',p_informe,'ultima_fecha',(SELECT max(fecha) FROM validos),'resultados_ultima_fecha',(SELECT count(*) FROM ultima),
 'ultimo',(SELECT to_jsonb(u) FROM ultima u WHERE (SELECT count(*) FROM ultima)=1))
 INTO salida;
 RETURN salida;
END $$;
CREATE FUNCTION privado.revisiones_p_o(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE e public.evaluaciones_profesionales_vigentes%ROWTYPE; original jsonb; revisiones jsonb; editable boolean;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales_vigentes WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 SELECT t.solicitud->'medicion' INTO original FROM public.evaluaciones_profesionales t WHERE t.id=p_id;
 SELECT coalesce(jsonb_agg(jsonb_build_object('revision',r.revision,'motivo',r.motivo,'anterior',r.anterior,'nuevo',r.nuevo,'creado_en',r.creado_en) ORDER BY r.revision),'[]'::jsonb)
 INTO revisiones FROM public.rectificaciones_profesionales r WHERE r.evaluacion_id=p_id;
 editable:=original IS NOT NULL AND e.propietario_id=auth.uid() AND EXISTS(SELECT 1 FROM public.estudiantes_profesionales s WHERE s.id=e.estudiante_id AND s.propietario_id=e.propietario_id AND s.activo);
 RETURN jsonb_build_object('id',p_id,'revision',e.revision,'original',original,'vigente',e.medicion,'rectificable',coalesce(editable,false),'revisiones',revisiones);
END $$;
REVOKE ALL ON FUNCTION privado.historial_p_o(uuid,boolean),privado.revisiones_p_o(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.historial_p_o(uuid,boolean),privado.revisiones_p_o(uuid) TO authenticated;
COMMIT;
