-- Solo laboratorio después de P. Requiere K/L y sus políticas de acceso.
BEGIN;
CREATE FUNCTION public.lectovia_reservar_audio_t(p_ambito text,p_evaluacion uuid,p_bytes bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE reserva uuid; resultado jsonb;
BEGIN
 IF p_bytes IS NULL OR p_bytes NOT BETWEEN 46 AND 1920044 OR p_bytes%2<>0 OR p_evaluacion IS NULL THEN
  RAISE EXCEPTION 'Datos WAV inválidos' USING ERRCODE='22023';
 END IF;
 IF p_ambito='institucional' THEN
  reserva:=privado.reservar_audio_i_l(p_evaluacion,'audio/wav',p_bytes);
  SELECT jsonb_build_object('ambito',p_ambito,'id',id,'evaluacion_id',evaluacion_id,
   'establecimiento_id',establecimiento_id,'ruta',ruta,'bytes',bytes,'formato',formato,'estado',estado)
   INTO resultado FROM public.audio_institucional_k WHERE id=reserva AND evaluacion_id=p_evaluacion;
 ELSIF p_ambito='profesional' THEN
  reserva:=privado.reservar_audio_p_l(p_evaluacion,'audio/wav',p_bytes);
  SELECT jsonb_build_object('ambito',p_ambito,'id',id,'evaluacion_id',evaluacion_id,
   'propietario_id',propietario_id,'ruta',ruta,'bytes',bytes,'formato',formato,'estado',estado)
   INTO resultado FROM public.audio_profesional_k WHERE id=reserva AND evaluacion_id=p_evaluacion;
 ELSE RAISE EXCEPTION 'Modalidad inválida' USING ERRCODE='22023';
 END IF;
 IF resultado IS NULL THEN RAISE EXCEPTION 'Sin acceso' USING ERRCODE='42501'; END IF;
 RETURN resultado;
END $$;
REVOKE ALL ON FUNCTION public.lectovia_reservar_audio_t(text,uuid,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.lectovia_reservar_audio_t(text,uuid,bigint) TO authenticated;
COMMIT;
