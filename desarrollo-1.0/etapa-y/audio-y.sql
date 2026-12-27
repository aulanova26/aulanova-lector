-- CANDIDATO etapa Y, no desplegado. Solo después de Y, revisar y aprobar separadamente.
DO $$ BEGIN
 IF (SELECT count(*) FROM auth.users)<>8 OR (SELECT count(*) FROM auth.users WHERE email LIKE '%@lectovia.invalid')<>8 OR
 (SELECT count(*) FROM public.establecimientos WHERE nombre LIKE 'COLEGIO FICTICIO % - LABORATORIO')<>2 OR
 EXISTS(SELECT 1 FROM storage.buckets) THEN RAISE EXCEPTION 'No es laboratorio vacío de Storage'; END IF;
END $$;
-- K: almacenamiento privado y autorización vigente de voz. SOLO laboratorio desechable.
-- No borrar objetos existentes ni crear buckets remotos. La API de Storage se integra después.

CREATE TABLE public.autorizaciones_audio_profesional(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), propietario_id uuid NOT NULL, estudiante_id uuid NOT NULL,
 estado text NOT NULL CHECK(estado IN ('autorizado','denegado','revocado')), fecha_decision timestamptz NOT NULL,
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(estudiante_id,propietario_id) REFERENCES public.estudiantes_profesionales(id,propietario_id)
);
CREATE INDEX autorizacion_profesional_k ON public.autorizaciones_audio_profesional(propietario_id,estudiante_id,fecha_decision DESC,creado_en DESC);
ALTER TABLE public.autorizaciones_audio_profesional ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.autorizaciones_audio_profesional FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.autorizaciones_audio_profesional TO authenticated;
CREATE POLICY autorizacion_profesional_k ON public.autorizaciones_audio_profesional FOR SELECT TO authenticated USING(
 propietario_id=(SELECT auth.uid()) AND privado.sesion_vigente_j(false) AND EXISTS(SELECT 1 FROM public.estudiantes_profesionales e WHERE e.id=estudiante_id AND e.propietario_id=autorizaciones_audio_profesional.propietario_id));
-- Registro de permisos de voz no sustituye evidencia jurídica ni consentimiento válido.
CREATE FUNCTION privado.audio_autorizado_i_k(p_est uuid,p_estudiante uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce((SELECT a.estado='autorizado' FROM public.autorizaciones_audio a WHERE a.establecimiento_id=p_est AND a.estudiante_id=p_estudiante AND a.fecha_decision<=now()
 ORDER BY a.fecha_decision DESC,a.creado_en DESC,(a.estado<>'autorizado') DESC,a.id DESC LIMIT 1),false)
$$;
CREATE FUNCTION privado.audio_autorizado_p_k(p_prop uuid,p_estudiante uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce((SELECT a.estado='autorizado' FROM public.autorizaciones_audio_profesional a WHERE a.propietario_id=p_prop AND a.estudiante_id=p_estudiante AND a.fecha_decision<=now()
 ORDER BY a.fecha_decision DESC,a.creado_en DESC,(a.estado<>'autorizado') DESC,a.id DESC LIMIT 1),false)
$$;
CREATE TABLE public.audio_institucional_k(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), establecimiento_id uuid NOT NULL,evaluacion_id uuid NOT NULL,
 actor_id uuid NOT NULL REFERENCES public.perfiles(id),
 ruta text NOT NULL UNIQUE, formato text NOT NULL CHECK(formato='audio/wav'),
 bytes bigint NOT NULL CHECK(bytes BETWEEN 46 AND 1920044 AND bytes%2=0),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','confirmado','eliminacion_pendiente','eliminado')),
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(evaluacion_id,establecimiento_id) REFERENCES public.evaluaciones(id,establecimiento_id),
 CHECK(ruta=establecimiento_id::text||'/'||evaluacion_id::text||'/'||id::text||'.'||CASE formato WHEN 'audio/webm' THEN 'webm' WHEN 'audio/mp4' THEN 'm4a' WHEN 'audio/ogg' THEN 'ogg' WHEN 'audio/wav' THEN 'wav' ELSE 'mp3' END)
);
CREATE TABLE public.audio_profesional_k(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), propietario_id uuid NOT NULL,evaluacion_id uuid NOT NULL,
 ruta text NOT NULL UNIQUE, formato text NOT NULL CHECK(formato='audio/wav'),
 bytes bigint NOT NULL CHECK(bytes BETWEEN 46 AND 1920044 AND bytes%2=0),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','confirmado','eliminacion_pendiente','eliminado')),
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(evaluacion_id,propietario_id) REFERENCES public.evaluaciones_profesionales(id,propietario_id),
 CHECK(ruta=propietario_id::text||'/'||evaluacion_id::text||'/'||id::text||'.'||CASE formato WHEN 'audio/webm' THEN 'webm' WHEN 'audio/mp4' THEN 'm4a' WHEN 'audio/ogg' THEN 'ogg' WHEN 'audio/wav' THEN 'wav' ELSE 'mp3' END)
);
CREATE UNIQUE INDEX audio_i_unico_k ON public.audio_institucional_k(evaluacion_id) WHERE estado<>'eliminado';
CREATE UNIQUE INDEX audio_p_unico_k ON public.audio_profesional_k(evaluacion_id) WHERE estado<>'eliminado';
ALTER TABLE public.audio_institucional_k ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audio_profesional_k ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.audio_institucional_k,public.audio_profesional_k FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.audio_institucional_k,public.audio_profesional_k TO authenticated;
-- Las funciones de autorización interna no son invocables directamente por clientes.
CREATE FUNCTION privado.puede_audio_i_k(p_ruta text,p_subir boolean) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.audio_institucional_k a JOIN public.evaluaciones e ON e.id=a.evaluacion_id AND e.establecimiento_id=a.establecimiento_id
 WHERE a.ruta=p_ruta AND privado.puede_acceder_estudiante(e.establecimiento_id,e.estudiante_id)
 AND privado.audio_autorizado_i_k(e.establecimiento_id,e.estudiante_id)
 AND CASE WHEN p_subir THEN a.estado='pendiente' AND a.actor_id=(SELECT auth.uid()) AND e.evaluador_id=(SELECT auth.uid())
 AND privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,(SELECT auth.uid()))
 ELSE a.estado='confirmado' END)
$$;
CREATE FUNCTION privado.puede_audio_p_k(p_ruta text,p_subir boolean) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT privado.sesion_vigente_j(false) AND EXISTS(
 SELECT 1 FROM public.audio_profesional_k a JOIN public.evaluaciones_profesionales e ON e.id=a.evaluacion_id AND e.propietario_id=a.propietario_id
 JOIN public.cuentas_profesionales c ON c.usuario_id=a.propietario_id
 JOIN public.estudiantes_profesionales s ON s.id=e.estudiante_id AND s.propietario_id=e.propietario_id
 WHERE a.ruta=p_ruta AND a.propietario_id=(SELECT auth.uid()) AND c.estado='activo'
 AND privado.audio_autorizado_p_k(e.propietario_id,e.estudiante_id)
 AND CASE WHEN p_subir THEN a.estado='pendiente' AND s.activo ELSE a.estado='confirmado' END)
$$;
REVOKE ALL ON FUNCTION privado.audio_autorizado_i_k(uuid,uuid),privado.audio_autorizado_p_k(uuid,uuid),privado.puede_audio_i_k(text,boolean),privado.puede_audio_p_k(text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.puede_audio_i_k(text,boolean),privado.puede_audio_p_k(text,boolean) TO authenticated;
CREATE POLICY audio_i_metadatos_k ON public.audio_institucional_k FOR SELECT TO authenticated USING(privado.puede_audio_i_k(ruta,false) OR privado.puede_audio_i_k(ruta,true));
CREATE POLICY audio_p_metadatos_k ON public.audio_profesional_k FOR SELECT TO authenticated USING(privado.puede_audio_p_k(ruta,false) OR privado.puede_audio_p_k(ruta,true));
-- Aislamiento de los objetos históricos. No migrarlos automáticamente ni borrar sus archivos.
-- No existe catálogo histórico en este destino vacío.
-- Buckets nuevos privados; el bucket anterior queda fuera del flujo nuevo.
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES
 ('lectovia-audio-institucional','lectovia-audio-institucional',false,1920044,ARRAY['audio/wav']),
 ('lectovia-audio-profesional','lectovia-audio-profesional',false,1920044,ARRAY['audio/wav']);
-- Restrictivas: incluso una política permisiva histórica no abre acceso a estos buckets.
CREATE POLICY audio_guardia_select_k ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING(
 CASE bucket_id WHEN 'grabaciones-lectura' THEN false WHEN 'lectovia-audio-institucional' THEN privado.puede_audio_i_k(name,false)
 WHEN 'lectovia-audio-profesional' THEN privado.puede_audio_p_k(name,false) ELSE true END);
CREATE POLICY audio_guardia_insert_k ON storage.objects AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK(
 CASE bucket_id WHEN 'grabaciones-lectura' THEN false WHEN 'lectovia-audio-institucional' THEN privado.puede_audio_i_k(name,true)
 WHEN 'lectovia-audio-profesional' THEN privado.puede_audio_p_k(name,true) ELSE true END);
CREATE POLICY audio_select_k ON storage.objects FOR SELECT TO authenticated USING(
 (bucket_id='lectovia-audio-institucional' AND privado.puede_audio_i_k(name,false)) OR (bucket_id='lectovia-audio-profesional' AND privado.puede_audio_p_k(name,false)));
CREATE POLICY audio_insert_k ON storage.objects FOR INSERT TO authenticated WITH CHECK(
 (bucket_id='lectovia-audio-institucional' AND privado.puede_audio_i_k(name,true)) OR (bucket_id='lectovia-audio-profesional' AND privado.puede_audio_p_k(name,true)));
CREATE POLICY audio_no_update_k ON storage.objects AS RESTRICTIVE FOR UPDATE TO authenticated USING(bucket_id NOT IN ('grabaciones-lectura','lectovia-audio-institucional','lectovia-audio-profesional')) WITH CHECK(bucket_id NOT IN ('grabaciones-lectura','lectovia-audio-institucional','lectovia-audio-profesional'));
CREATE POLICY audio_no_delete_k ON storage.objects AS RESTRICTIVE FOR DELETE TO authenticated USING(bucket_id NOT IN ('grabaciones-lectura','lectovia-audio-institucional','lectovia-audio-profesional'));
CREATE POLICY audio_no_anon_k ON storage.objects AS RESTRICTIVE FOR ALL TO anon USING(bucket_id NOT IN ('grabaciones-lectura','lectovia-audio-institucional','lectovia-audio-profesional')) WITH CHECK(bucket_id NOT IN ('grabaciones-lectura','lectovia-audio-institucional','lectovia-audio-profesional'));
-- Pendiente: RPC transaccional para reserva/confirmación, verificación real de MIME, bytes y objeto,
-- eliminación vía API de Storage, reconciliación de huérfanos, retención y respaldos.
-- No emitir URLs firmadas persistentes; usar descarga autenticada y revalidar acceso por solicitud.
-- L: ciclo de vida de audio, exclusivamente laboratorio PostgreSQL. No aplicar en producción.

CREATE TABLE privado.eventos_audio_l(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 ambito text NOT NULL CHECK(ambito IN ('i','p')), audio_id uuid NOT NULL,
 accion text NOT NULL CHECK(accion IN ('reservado','confirmado','borrado_solicitado','borrado_confirmado')),
 actor_id uuid, creado_en timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE privado.eventos_audio_l ENABLE ROW LEVEL SECURITY;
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
-- P: comprobación previa de autorización de voz. Solo laboratorio.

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
-- Solo laboratorio después de P. Requiere K/L y sus políticas de acceso.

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
