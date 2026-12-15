-- Completar columnas de fixture mínima según inventario de metadatos de Supabase.
-- Exclusivamente laboratorio, no migración.
ALTER TABLE public.cursos ADD COLUMN nivel integer NOT NULL DEFAULT 4;
ALTER TABLE public.evaluaciones ADD COLUMN fecha timestamptz,
 ADD COLUMN texto_lectura text, ADD COLUMN duracion_segundos numeric,
 ADD COLUMN palabras_leidas integer, ADD COLUMN errores integer,
 ADD COLUMN pcpm numeric, ADD COLUMN precision_lectora numeric,
 ADD COLUMN calidad_lectora text, ADD COLUMN observaciones text;
