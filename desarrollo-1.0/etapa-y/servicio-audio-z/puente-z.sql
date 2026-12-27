-- Etapa Z: exclusivamente para laboratorio Lectovía. Sin borrados ni cambios a evaluaciones.
-- El puente RPC es INVOKER y solo service_role puede ejecutarlo.
DO $$ BEGIN
 IF (SELECT count(*) FROM auth.users)<>8 OR (SELECT count(*) FROM auth.users WHERE email LIKE '%@lectovia.invalid')<>8
 OR (SELECT count(*) FROM public.establecimientos WHERE nombre LIKE 'COLEGIO FICTICIO % - LABORATORIO')<>2
 OR (SELECT count(*) FROM storage.buckets WHERE id IN ('lectovia-audio-institucional','lectovia-audio-profesional') AND NOT public)<>2
 THEN RAISE EXCEPTION 'Destino no es laboratorio de Lectovia'; END IF;
END $$;
CREATE FUNCTION privado.audio_servicio_z(p_ambito text,p_id uuid,p_actor uuid,p_sesion uuid,p_aal text,p_bytes bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE vi public.audio_institucional_k%ROWTYPE; vp public.audio_profesional_k%ROWTYPE; resultado jsonb; claims text;
BEGIN
 IF p_actor IS NULL OR p_sesion IS NULL OR p_id IS NULL OR p_aal IS NULL OR p_aal NOT IN ('aal1','aal2') OR p_ambito IS NULL OR p_ambito NOT IN ('institucional','profesional')
 OR (p_bytes IS NOT NULL AND (p_bytes<46 OR p_bytes>1920044 OR p_bytes%2<>0)) THEN
  RAISE EXCEPTION 'Solicitud inválida' USING ERRCODE='22023';
 END IF;
 -- Claims mínimos del JWT ya validado por Auth en la Edge Function. Nunca provienen del cuerpo HTTP.
 claims:=jsonb_build_object('sub',p_actor,'session_id',p_sesion,'role','authenticated','aal',p_aal)::text;
 PERFORM set_config('request.jwt.claims',claims,true);
 PERFORM set_config('request.jwt.claim',claims,true);
 PERFORM set_config('request.jwt.claim.sub',p_actor::text,true);
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sin acceso' USING ERRCODE='42501'; END IF;
 IF p_ambito='institucional' THEN
  SELECT * INTO vi FROM public.audio_institucional_k WHERE id=p_id FOR UPDATE;
  IF NOT FOUND OR vi.actor_id<>p_actor OR vi.estado NOT IN ('pendiente','confirmado')
  OR NOT privado.puede_audio_i_k(vi.ruta,vi.estado='pendiente') THEN
   RAISE EXCEPTION 'Sin acceso' USING ERRCODE='42501'; END IF;
  IF p_bytes IS NOT NULL THEN
   PERFORM privado.confirmar_audio_i_l(p_id,'audio/wav',p_bytes);
   vi.estado:='confirmado';
  END IF;
  resultado:=jsonb_build_object('id',vi.id,'evaluacion_id',vi.evaluacion_id,'ruta',vi.ruta,'bytes',vi.bytes,'estado',vi.estado);
 ELSE
  SELECT * INTO vp FROM public.audio_profesional_k WHERE id=p_id FOR UPDATE;
  IF NOT FOUND OR vp.propietario_id<>p_actor OR vp.estado NOT IN ('pendiente','confirmado')
  OR NOT privado.puede_audio_p_k(vp.ruta,vp.estado='pendiente') THEN
   RAISE EXCEPTION 'Sin acceso' USING ERRCODE='42501'; END IF;
  IF p_bytes IS NOT NULL THEN
   PERFORM privado.confirmar_audio_p_l(p_id,'audio/wav',p_bytes);
   vp.estado:='confirmado';
  END IF;
  resultado:=jsonb_build_object('id',vp.id,'evaluacion_id',vp.evaluacion_id,'ruta',vp.ruta,'bytes',vp.bytes,'estado',vp.estado);
 END IF;
 RETURN resultado;
END $$;
REVOKE ALL ON FUNCTION privado.audio_servicio_z(text,uuid,uuid,uuid,text,bigint) FROM PUBLIC,anon,authenticated;
GRANT USAGE ON SCHEMA privado TO service_role;
GRANT EXECUTE ON FUNCTION privado.audio_servicio_z(text,uuid,uuid,uuid,text,bigint) TO service_role;

CREATE FUNCTION public.lectovia_audio_servicio_z(p_ambito text,p_id uuid,p_actor uuid,p_sesion uuid,p_aal text,p_bytes bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT privado.audio_servicio_z(p_ambito,p_id,p_actor,p_sesion,p_aal,p_bytes)
$$;
REVOKE ALL ON FUNCTION public.lectovia_audio_servicio_z(text,uuid,uuid,uuid,text,bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.lectovia_audio_servicio_z(text,uuid,uuid,uuid,text,bigint) TO service_role;
