-- Simula catálogo de Storage; no contiene archivos ni es API de Storage.
CREATE SCHEMA storage;
CREATE TABLE storage.buckets(id text PRIMARY KEY,public boolean NOT NULL DEFAULT false,file_size_limit bigint,allowed_mime_types text[]);
CREATE TABLE storage.objects(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),bucket_id text NOT NULL REFERENCES storage.buckets(id),name text NOT NULL,metadata jsonb,UNIQUE(bucket_id,name));
GRANT USAGE ON SCHEMA storage TO authenticated;
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
GRANT SELECT,INSERT,UPDATE,DELETE ON storage.objects TO authenticated;
CREATE TABLE public.grabaciones(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),evaluacion_id uuid NOT NULL,establecimiento_id uuid NOT NULL,ruta_archivo text NOT NULL,formato text,tamano_bytes bigint,creado_en timestamptz NOT NULL DEFAULT now(),FOREIGN KEY(evaluacion_id,establecimiento_id) REFERENCES public.evaluaciones(id,establecimiento_id));
ALTER TABLE public.grabaciones ENABLE ROW LEVEL SECURITY;
GRANT SELECT,INSERT ON public.grabaciones TO authenticated;
CREATE POLICY grabaciones_lectura ON public.grabaciones FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=evaluacion_id AND e.establecimiento_id=grabaciones.establecimiento_id));
CREATE POLICY audios_lectura ON storage.objects FOR SELECT TO authenticated USING(bucket_id='grabaciones-lectura');
INSERT INTO storage.buckets VALUES ('grabaciones-lectura',false,20971520,ARRAY['audio/webm','audio/mp4','audio/ogg','audio/wav','audio/mpeg']);
