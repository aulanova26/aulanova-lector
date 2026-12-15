-- K: almacenamiento privado y autorización vigente de voz. SOLO laboratorio desechable.
-- No borrar objetos existentes ni crear buckets remotos. La API de Storage se integra después.
BEGIN;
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
 ruta text NOT NULL UNIQUE, formato text NOT NULL CHECK(formato IN ('audio/webm','audio/mp4','audio/ogg','audio/wav','audio/mpeg')),
 bytes bigint NOT NULL CHECK(bytes BETWEEN 1 AND 20971520),
 estado text NOT NULL DEFAULT 'pendiente' CHECK(estado IN ('pendiente','confirmado','eliminacion_pendiente','eliminado')),
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(evaluacion_id,establecimiento_id) REFERENCES public.evaluaciones(id,establecimiento_id),
 CHECK(ruta=establecimiento_id::text||'/'||evaluacion_id::text||'/'||id::text||'.'||CASE formato WHEN 'audio/webm' THEN 'webm' WHEN 'audio/mp4' THEN 'm4a' WHEN 'audio/ogg' THEN 'ogg' WHEN 'audio/wav' THEN 'wav' ELSE 'mp3' END)
);
CREATE TABLE public.audio_profesional_k(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), propietario_id uuid NOT NULL,evaluacion_id uuid NOT NULL,
 ruta text NOT NULL UNIQUE, formato text NOT NULL CHECK(formato IN ('audio/webm','audio/mp4','audio/ogg','audio/wav','audio/mpeg')),
 bytes bigint NOT NULL CHECK(bytes BETWEEN 1 AND 20971520),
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
REVOKE ALL ON public.grabaciones FROM PUBLIC,anon,authenticated;
-- Buckets nuevos privados; el bucket anterior queda fuera del flujo nuevo.
INSERT INTO storage.buckets(id,public,file_size_limit,allowed_mime_types) VALUES
 ('lectovia-audio-institucional',false,20971520,ARRAY['audio/webm','audio/mp4','audio/ogg','audio/wav','audio/mpeg']),
 ('lectovia-audio-profesional',false,20971520,ARRAY['audio/webm','audio/mp4','audio/ogg','audio/wav','audio/mpeg']);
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
COMMIT;
