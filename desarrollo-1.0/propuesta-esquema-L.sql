-- L: ciclo de vida de audio, exclusivamente laboratorio PostgreSQL. No aplicar en producción.
BEGIN;
CREATE TABLE privado.eventos_audio_l(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 ambito text NOT NULL CHECK(ambito IN ('i','p')), audio_id uuid NOT NULL,
 accion text NOT NULL CHECK(accion IN ('reservado','confirmado','borrado_solicitado','borrado_confirmado')),
 actor_id uuid, creado_en timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON privado.eventos_audio_l FROM PUBLIC,anon,authenticated;

ALTER TABLE public.audio_institucional_k ADD COLUMN autorizacion_id uuid NOT NULL REFERENCES public.autorizaciones_audio(id),
 ADD COLUMN vence_en timestamptz NOT NULL DEFAULT (now()+interval '15 minutes'),
 ADD COLUMN confirmado_en timestamptz,
 ADD COLUMN borrado_solicitado_en timestamptz,
 ADD COLUMN borrado_en timestamptz;

CREATE FUNCTION privado.consentimiento_i_l(p_dueno uuid,p_estudiante uuid) RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT CASE WHEN estado='autorizado' THEN id END FROM public.autorizaciones_audio
 WHERE establecimiento_id=p_dueno AND estudiante_id=p_estudiante AND fecha_decision<=now()
 ORDER BY fecha_decision DESC,creado_en DESC,(estado<>'autorizado') DESC,id DESC LIMIT 1
$$;
REVOKE ALL ON FUNCTION privado.consentimiento_i_l(uuid,uuid) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION privado.puede_audio_i_k(p_ruta text,p_subir boolean) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.audio_institucional_k a JOIN public.evaluaciones e ON e.id=a.evaluacion_id AND e.establecimiento_id=a.establecimiento_id
 WHERE a.ruta=p_ruta AND (privado.puede_acceder_estudiante(e.establecimiento_id,e.estudiante_id))
 AND a.autorizacion_id=privado.consentimiento_i_l(e.establecimiento_id,e.estudiante_id)
 AND CASE WHEN p_subir THEN a.estado='pendiente' AND a.vence_en>now() AND a.actor_id=auth.uid() AND (e.evaluador_id=auth.uid() AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,auth.uid()))
 ELSE a.estado='confirmado' END)
$$;

-- Reserva serializada por evaluación; reintentos idénticos devuelven la misma reserva.
CREATE FUNCTION privado.reservar_audio_i_l(p_evaluacion uuid,p_formato text,p_bytes bigint) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE ev public.evaluaciones%ROWTYPE; v public.audio_institucional_k%ROWTYPE; permiso uuid; nuevo uuid:=gen_random_uuid(); ext text;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=p_evaluacion AND (e.evaluador_id=auth.uid() AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,auth.uid()))) THEN
  RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO ev FROM public.evaluaciones WHERE id=p_evaluacion FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=p_evaluacion AND (e.evaluador_id=auth.uid() AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,auth.uid()))) THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 permiso:=privado.consentimiento_i_l(ev.establecimiento_id,ev.estudiante_id);
 IF permiso IS NULL THEN RAISE EXCEPTION 'No hay autorización vigente' USING ERRCODE='42501'; END IF;
 ext:=CASE p_formato WHEN 'audio/webm' THEN 'webm' WHEN 'audio/mp4' THEN 'm4a' WHEN 'audio/ogg' THEN 'ogg' WHEN 'audio/wav' THEN 'wav' WHEN 'audio/mpeg' THEN 'mp3' END;
 IF ext IS NULL OR p_bytes IS NULL OR p_bytes NOT BETWEEN 1 AND 20971520 THEN RAISE EXCEPTION 'Formato o tamaño inválido' USING ERRCODE='22023'; END IF;
 SELECT * INTO v FROM public.audio_institucional_k WHERE evaluacion_id=ev.id AND estado<>'eliminado' FOR UPDATE;
 IF FOUND THEN
  IF v.autorizacion_id=permiso AND v.formato=p_formato AND v.bytes=p_bytes AND (v.estado='confirmado' OR (v.estado='pendiente' AND v.vence_en>now())) THEN RETURN v.id; END IF;
  RAISE EXCEPTION 'Reserva existente requiere resolución' USING ERRCODE='22023';
 END IF;
 INSERT INTO public.audio_institucional_k(id,establecimiento_id,evaluacion_id,actor_id,ruta,formato,bytes,autorizacion_id)
 VALUES(nuevo,ev.establecimiento_id,ev.id,auth.uid(),ev.establecimiento_id::text||'/'||ev.id::text||'/'||nuevo::text||'.'||ext,p_formato,p_bytes,permiso);
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion,actor_id) VALUES('i',nuevo,'reservado',auth.uid());
 RETURN nuevo;
END $$;
-- Solo servicio confiable: verifica archivo completo por API (tipo real y tamaño); metadatos de Storage son una comprobación adicional.
CREATE FUNCTION privado.confirmar_audio_i_l(p_id uuid,p_formato_verificado text,p_bytes_verificados bigint) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_institucional_k%ROWTYPE; ev public.evaluaciones%ROWTYPE;
BEGIN
 SELECT * INTO v FROM public.audio_institucional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Reserva no encontrada' USING ERRCODE='22023'; END IF;
 SELECT * INTO ev FROM public.evaluaciones WHERE id=v.evaluacion_id AND establecimiento_id=v.establecimiento_id;
 IF privado.consentimiento_i_l(ev.establecimiento_id,ev.estudiante_id) IS DISTINCT FROM v.autorizacion_id THEN RAISE EXCEPTION 'Autorización no vigente' USING ERRCODE='42501'; END IF;
 IF v.estado NOT IN ('pendiente','confirmado') OR (v.estado='pendiente' AND v.vence_en<=now()) OR p_formato_verificado IS DISTINCT FROM v.formato OR p_bytes_verificados IS DISTINCT FROM v.bytes
 OR NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='lectovia-audio-institucional' AND o.name=v.ruta AND o.metadata->>'mimetype'=v.formato AND o.metadata->>'size'=v.bytes::text)
 THEN RAISE EXCEPTION 'Objeto no validado' USING ERRCODE='22023'; END IF;
 IF v.estado='pendiente' THEN
  UPDATE public.audio_institucional_k SET estado='confirmado',confirmado_en=now() WHERE id=p_id;
  INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion) VALUES('i',p_id,'confirmado');
 END IF;
 RETURN p_id;
END $$;
-- Borrado lógico primero: cierra acceso aunque la API de Storage aún no haya eliminado el archivo.
CREATE FUNCTION privado.solicitar_borrado_audio_i_l(p_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_institucional_k%ROWTYPE;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.audio_institucional_k a JOIN public.evaluaciones e ON e.id=a.evaluacion_id AND e.establecimiento_id=a.establecimiento_id WHERE a.id=p_id AND (privado.rol_establecimiento(a.establecimiento_id)='administrador' OR (a.estado='pendiente' AND e.evaluador_id=auth.uid() AND privado.puede_acceder_estudiante(e.establecimiento_id,e.estudiante_id)))) THEN
 RAISE EXCEPTION 'Borrado no autorizado' USING ERRCODE='42501'; END IF;
 SELECT * INTO v FROM public.audio_institucional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.audio_institucional_k a JOIN public.evaluaciones e ON e.id=a.evaluacion_id AND e.establecimiento_id=a.establecimiento_id WHERE a.id=p_id AND (privado.rol_establecimiento(a.establecimiento_id)='administrador' OR (a.estado='pendiente' AND e.evaluador_id=auth.uid() AND privado.puede_acceder_estudiante(e.establecimiento_id,e.estudiante_id)))) THEN RAISE EXCEPTION 'Borrado no autorizado' USING ERRCODE='42501'; END IF;
 IF v.estado IN ('pendiente','confirmado') THEN
 UPDATE public.audio_institucional_k SET estado='eliminacion_pendiente',borrado_solicitado_en=now() WHERE id=p_id;
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion,actor_id) VALUES('i',p_id,'borrado_solicitado',auth.uid());
 END IF;
 RETURN p_id;
END $$;
-- Solo servicio confiable, después de eliminación por API y reconciliación de cargas en vuelo.
-- No modifica storage.objects. No afirmar borrado físico solo por ausencia del catálogo.
CREATE FUNCTION privado.cerrar_borrado_audio_i_l(p_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_institucional_k%ROWTYPE;
BEGIN
 SELECT * INTO v FROM public.audio_institucional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR v.estado NOT IN ('eliminacion_pendiente','eliminado') OR EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='lectovia-audio-institucional' AND o.name=v.ruta) THEN
 RAISE EXCEPTION 'Borrado no verificado' USING ERRCODE='22023'; END IF;
 IF v.estado='eliminacion_pendiente' THEN
 UPDATE public.audio_institucional_k SET estado='eliminado',borrado_en=now() WHERE id=p_id;
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion) VALUES('i',p_id,'borrado_confirmado');
 END IF;
 RETURN p_id;
END $$;
REVOKE ALL ON FUNCTION privado.reservar_audio_i_l(uuid,text,bigint),privado.confirmar_audio_i_l(uuid,text,bigint),
 privado.solicitar_borrado_audio_i_l(uuid),privado.cerrar_borrado_audio_i_l(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.reservar_audio_i_l(uuid,text,bigint),privado.solicitar_borrado_audio_i_l(uuid) TO authenticated;

ALTER TABLE public.audio_profesional_k ADD COLUMN autorizacion_id uuid NOT NULL REFERENCES public.autorizaciones_audio_profesional(id),
 ADD COLUMN vence_en timestamptz NOT NULL DEFAULT (now()+interval '15 minutes'),
 ADD COLUMN confirmado_en timestamptz,
 ADD COLUMN borrado_solicitado_en timestamptz,
 ADD COLUMN borrado_en timestamptz;

CREATE FUNCTION privado.consentimiento_p_l(p_dueno uuid,p_estudiante uuid) RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT CASE WHEN estado='autorizado' THEN id END FROM public.autorizaciones_audio_profesional
 WHERE propietario_id=p_dueno AND estudiante_id=p_estudiante AND fecha_decision<=now()
 ORDER BY fecha_decision DESC,creado_en DESC,(estado<>'autorizado') DESC,id DESC LIMIT 1
$$;
REVOKE ALL ON FUNCTION privado.consentimiento_p_l(uuid,uuid) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION privado.puede_audio_p_k(p_ruta text,p_subir boolean) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.audio_profesional_k a JOIN public.evaluaciones_profesionales e ON e.id=a.evaluacion_id AND e.propietario_id=a.propietario_id
 WHERE a.ruta=p_ruta AND (e.propietario_id=auth.uid() AND EXISTS(SELECT 1 FROM public.cuentas_profesionales cp WHERE cp.usuario_id=e.propietario_id AND cp.estado='activo'))
 AND a.autorizacion_id=privado.consentimiento_p_l(e.propietario_id,e.estudiante_id)
 AND CASE WHEN p_subir THEN a.estado='pendiente' AND a.vence_en>now()  AND (e.propietario_id=auth.uid() AND EXISTS(SELECT 1 FROM public.cuentas_profesionales cp WHERE cp.usuario_id=e.propietario_id AND cp.estado='activo') AND EXISTS(SELECT 1 FROM public.estudiantes_profesionales sp WHERE sp.id=e.estudiante_id AND sp.propietario_id=e.propietario_id AND sp.activo))
 ELSE a.estado='confirmado' END)
$$;

-- Reserva serializada por evaluación; reintentos idénticos devuelven la misma reserva.
CREATE FUNCTION privado.reservar_audio_p_l(p_evaluacion uuid,p_formato text,p_bytes bigint) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE ev public.evaluaciones_profesionales%ROWTYPE; v public.audio_profesional_k%ROWTYPE; permiso uuid; nuevo uuid:=gen_random_uuid(); ext text;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales e WHERE e.id=p_evaluacion AND (e.propietario_id=auth.uid() AND EXISTS(SELECT 1 FROM public.cuentas_profesionales cp WHERE cp.usuario_id=e.propietario_id AND cp.estado='activo') AND EXISTS(SELECT 1 FROM public.estudiantes_profesionales sp WHERE sp.id=e.estudiante_id AND sp.propietario_id=e.propietario_id AND sp.activo))) THEN
  RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO ev FROM public.evaluaciones_profesionales WHERE id=p_evaluacion FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.evaluaciones_profesionales e WHERE e.id=p_evaluacion AND (e.propietario_id=auth.uid() AND EXISTS(SELECT 1 FROM public.cuentas_profesionales cp WHERE cp.usuario_id=e.propietario_id AND cp.estado='activo') AND EXISTS(SELECT 1 FROM public.estudiantes_profesionales sp WHERE sp.id=e.estudiante_id AND sp.propietario_id=e.propietario_id AND sp.activo))) THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 permiso:=privado.consentimiento_p_l(ev.propietario_id,ev.estudiante_id);
 IF permiso IS NULL THEN RAISE EXCEPTION 'No hay autorización vigente' USING ERRCODE='42501'; END IF;
 ext:=CASE p_formato WHEN 'audio/webm' THEN 'webm' WHEN 'audio/mp4' THEN 'm4a' WHEN 'audio/ogg' THEN 'ogg' WHEN 'audio/wav' THEN 'wav' WHEN 'audio/mpeg' THEN 'mp3' END;
 IF ext IS NULL OR p_bytes IS NULL OR p_bytes NOT BETWEEN 1 AND 20971520 THEN RAISE EXCEPTION 'Formato o tamaño inválido' USING ERRCODE='22023'; END IF;
 SELECT * INTO v FROM public.audio_profesional_k WHERE evaluacion_id=ev.id AND estado<>'eliminado' FOR UPDATE;
 IF FOUND THEN
  IF v.autorizacion_id=permiso AND v.formato=p_formato AND v.bytes=p_bytes AND (v.estado='confirmado' OR (v.estado='pendiente' AND v.vence_en>now())) THEN RETURN v.id; END IF;
  RAISE EXCEPTION 'Reserva existente requiere resolución' USING ERRCODE='22023';
 END IF;
 INSERT INTO public.audio_profesional_k(id,propietario_id,evaluacion_id,ruta,formato,bytes,autorizacion_id)
 VALUES(nuevo,ev.propietario_id,ev.id,ev.propietario_id::text||'/'||ev.id::text||'/'||nuevo::text||'.'||ext,p_formato,p_bytes,permiso);
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion,actor_id) VALUES('p',nuevo,'reservado',auth.uid());
 RETURN nuevo;
END $$;
-- Solo servicio confiable: verifica archivo completo por API (tipo real y tamaño); metadatos de Storage son una comprobación adicional.
CREATE FUNCTION privado.confirmar_audio_p_l(p_id uuid,p_formato_verificado text,p_bytes_verificados bigint) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_profesional_k%ROWTYPE; ev public.evaluaciones_profesionales%ROWTYPE;
BEGIN
 SELECT * INTO v FROM public.audio_profesional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Reserva no encontrada' USING ERRCODE='22023'; END IF;
 SELECT * INTO ev FROM public.evaluaciones_profesionales WHERE id=v.evaluacion_id AND propietario_id=v.propietario_id;
 IF privado.consentimiento_p_l(ev.propietario_id,ev.estudiante_id) IS DISTINCT FROM v.autorizacion_id THEN RAISE EXCEPTION 'Autorización no vigente' USING ERRCODE='42501'; END IF;
 IF v.estado NOT IN ('pendiente','confirmado') OR (v.estado='pendiente' AND v.vence_en<=now()) OR p_formato_verificado IS DISTINCT FROM v.formato OR p_bytes_verificados IS DISTINCT FROM v.bytes
 OR NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='lectovia-audio-profesional' AND o.name=v.ruta AND o.metadata->>'mimetype'=v.formato AND o.metadata->>'size'=v.bytes::text)
 THEN RAISE EXCEPTION 'Objeto no validado' USING ERRCODE='22023'; END IF;
 IF v.estado='pendiente' THEN
  UPDATE public.audio_profesional_k SET estado='confirmado',confirmado_en=now() WHERE id=p_id;
  INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion) VALUES('p',p_id,'confirmado');
 END IF;
 RETURN p_id;
END $$;
-- Borrado lógico primero: cierra acceso aunque la API de Storage aún no haya eliminado el archivo.
CREATE FUNCTION privado.solicitar_borrado_audio_p_l(p_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_profesional_k%ROWTYPE;
BEGIN
 IF NOT privado.sesion_vigente_j(false) OR NOT EXISTS(SELECT 1 FROM public.audio_profesional_k a JOIN public.evaluaciones_profesionales e ON e.id=a.evaluacion_id AND e.propietario_id=a.propietario_id WHERE a.id=p_id AND (a.propietario_id=auth.uid())) THEN
 RAISE EXCEPTION 'Borrado no autorizado' USING ERRCODE='42501'; END IF;
 SELECT * INTO v FROM public.audio_profesional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM public.audio_profesional_k a JOIN public.evaluaciones_profesionales e ON e.id=a.evaluacion_id AND e.propietario_id=a.propietario_id WHERE a.id=p_id AND (a.propietario_id=auth.uid())) THEN RAISE EXCEPTION 'Borrado no autorizado' USING ERRCODE='42501'; END IF;
 IF v.estado IN ('pendiente','confirmado') THEN
 UPDATE public.audio_profesional_k SET estado='eliminacion_pendiente',borrado_solicitado_en=now() WHERE id=p_id;
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion,actor_id) VALUES('p',p_id,'borrado_solicitado',auth.uid());
 END IF;
 RETURN p_id;
END $$;
-- Solo servicio confiable, después de eliminación por API y reconciliación de cargas en vuelo.
-- No modifica storage.objects. No afirmar borrado físico solo por ausencia del catálogo.
CREATE FUNCTION privado.cerrar_borrado_audio_p_l(p_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.audio_profesional_k%ROWTYPE;
BEGIN
 SELECT * INTO v FROM public.audio_profesional_k WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR v.estado NOT IN ('eliminacion_pendiente','eliminado') OR EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='lectovia-audio-profesional' AND o.name=v.ruta) THEN
 RAISE EXCEPTION 'Borrado no verificado' USING ERRCODE='22023'; END IF;
 IF v.estado='eliminacion_pendiente' THEN
 UPDATE public.audio_profesional_k SET estado='eliminado',borrado_en=now() WHERE id=p_id;
 INSERT INTO privado.eventos_audio_l(ambito,audio_id,accion) VALUES('p',p_id,'borrado_confirmado');
 END IF;
 RETURN p_id;
END $$;
REVOKE ALL ON FUNCTION privado.reservar_audio_p_l(uuid,text,bigint),privado.confirmar_audio_p_l(uuid,text,bigint),
 privado.solicitar_borrado_audio_p_l(uuid),privado.cerrar_borrado_audio_p_l(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.reservar_audio_p_l(uuid,text,bigint),privado.solicitar_borrado_audio_p_l(uuid) TO authenticated;
COMMIT;
