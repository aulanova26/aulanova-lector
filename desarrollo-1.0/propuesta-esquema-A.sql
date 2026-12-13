-- Lectovía 1.0 | Propuesta de evolución A. NO aplicar al proyecto remoto.
-- Requiere una copia LOCAL del esquema experimental auditado y una revisión.
-- No es una migración CLI registrada. Ejecutar pruebas de integración antes de promover.
BEGIN;

CREATE TABLE public.periodos_evaluacion (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
  anio integer NOT NULL CHECK (anio BETWEEN 2020 AND 2100),
  codigo text NOT NULL CHECK (codigo IN ('marzo','julio','noviembre','adicional')),
  nombre text NOT NULL CHECK (length(btrim(nombre)) > 0),
  inicio date NOT NULL, fin date NOT NULL,
  CHECK (fin >= inicio AND extract(year FROM inicio)=anio AND extract(year FROM fin)=anio),
  UNIQUE (id, establecimiento_id, anio)
);
CREATE UNIQUE INDEX periodos_oficiales_unicos ON public.periodos_evaluacion
  (establecimiento_id, anio, codigo) WHERE codigo <> 'adicional';

-- Catálogo común: contenido curricular sin información personal.
CREATE TABLE public.instrumentos_lectores (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  codigo text NOT NULL CHECK (length(btrim(codigo))>0),
  version integer NOT NULL CHECK (version>0),
  nivel integer NOT NULL CHECK (nivel BETWEEN 1 AND 8),
  titulo text NOT NULL CHECK (length(btrim(titulo))>0),
  texto text NOT NULL CHECK (length(btrim(texto))>0),
  publicado boolean NOT NULL DEFAULT false,
  creado_en timestamptz NOT NULL DEFAULT now(),
  UNIQUE (codigo, version)
);

-- Compatibilidad con registros históricos: nuevas referencias opcionales durante transición.
ALTER TABLE public.cursos ADD CONSTRAINT cursos_id_est_anio_uk UNIQUE (id, establecimiento_id, anio);
ALTER TABLE public.evaluaciones
  ADD COLUMN anio_escolar integer,
  ADD COLUMN periodo_id uuid,
  ADD COLUMN instrumento_id uuid REFERENCES public.instrumentos_lectores(id),
  ADD COLUMN prosodia jsonb,
  ADD COLUMN modalidad_audio text NOT NULL DEFAULT 'historica'
    CHECK (modalidad_audio IN ('historica','sin_audio','con_audio')),
  ADD CONSTRAINT eval_periodo_requiere_anio CHECK (periodo_id IS NULL OR anio_escolar IS NOT NULL),
  ADD CONSTRAINT eval_curso_anio_fk FOREIGN KEY (curso_id, establecimiento_id, anio_escolar)
    REFERENCES public.cursos(id, establecimiento_id, anio),
  ADD CONSTRAINT eval_periodo_est_anio_fk FOREIGN KEY (periodo_id, establecimiento_id, anio_escolar)
    REFERENCES public.periodos_evaluacion(id, establecimiento_id, anio),
  ADD CONSTRAINT eval_prosodia_estructura CHECK (
    prosodia IS NULL OR (
      jsonb_typeof(prosodia)='object'
      AND (prosodia - ARRAY['entonacion','pausas','ritmo','enfasis','expresividad'])='{}'::jsonb
      AND coalesce(prosodia->'entonacion','null'::jsonb) IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)
      AND coalesce(prosodia->'pausas','null'::jsonb) IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)
      AND coalesce(prosodia->'ritmo','null'::jsonb) IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)
      AND coalesce(prosodia->'enfasis','null'::jsonb) IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)
      AND coalesce(prosodia->'expresividad','null'::jsonb) IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)
    )
  );

CREATE TABLE public.errores_lectura (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  evaluacion_id uuid NOT NULL,
  establecimiento_id uuid NOT NULL,
  posicion integer NOT NULL CHECK (posicion>0),
  tipo text NOT NULL CHECK (tipo IN ('sustitucion','omision','insercion','autocorreccion','otro')),
  secuencia integer NOT NULL CHECK (secuencia>0),
  FOREIGN KEY (evaluacion_id, establecimiento_id) REFERENCES public.evaluaciones(id, establecimiento_id),
  UNIQUE (evaluacion_id, secuencia)
);

-- Registro de decisión: NO sustituye autorización válida ni aplica todavía al bucket.
-- Escrituras solo por backend autorizado; no guardar documentos de identidad ni firmas aquí.
CREATE TABLE public.autorizaciones_audio (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  establecimiento_id uuid NOT NULL,
  estudiante_id uuid NOT NULL,
  estado text NOT NULL CHECK (estado IN ('autorizado','denegado','revocado')),
  fecha_decision timestamptz NOT NULL,
  registrado_por uuid NOT NULL REFERENCES public.perfiles(id),
  creado_en timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (estudiante_id, establecimiento_id) REFERENCES public.estudiantes(id, establecimiento_id)
);

CREATE INDEX eval_periodo_idx ON public.evaluaciones(establecimiento_id, anio_escolar, periodo_id, curso_id);
CREATE INDEX eval_instrumento_idx ON public.evaluaciones(instrumento_id);
CREATE INDEX errores_eval_est_idx ON public.errores_lectura(evaluacion_id, establecimiento_id);
CREATE INDEX autorizaciones_estudiante_idx ON public.autorizaciones_audio(establecimiento_id, estudiante_id, fecha_decision DESC, creado_en DESC);

-- Exposición explícita: los cuatro objetos nuevos nacen sin acceso anónimo ni escritura desde navegador.
ALTER TABLE public.periodos_evaluacion ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.instrumentos_lectores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.errores_lectura ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.autorizaciones_audio ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.periodos_evaluacion, public.instrumentos_lectores,
 public.errores_lectura, public.autorizaciones_audio FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.periodos_evaluacion, public.instrumentos_lectores,
 public.errores_lectura, public.autorizaciones_audio TO authenticated;
CREATE POLICY periodos_lectura ON public.periodos_evaluacion FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id) IS NOT NULL);
CREATE POLICY instrumentos_lectura ON public.instrumentos_lectores FOR SELECT TO authenticated
 USING (publicado IS TRUE);
CREATE POLICY errores_lectura_autorizada ON public.errores_lectura FOR SELECT TO authenticated
 USING (EXISTS (SELECT 1 FROM public.evaluaciones e
   WHERE e.id=errores_lectura.evaluacion_id AND e.establecimiento_id=errores_lectura.establecimiento_id
     AND privado.puede_acceder_curso(e.establecimiento_id,e.curso_id)));
CREATE POLICY autorizaciones_lectura ON public.autorizaciones_audio FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id) IN ('administrador','coordinador'));
-- No habilitar escritura por servicio hasta definir endpoints, autorización y auditoría.
-- Los permisos existentes de evaluaciones y storage NO se modifican en esta propuesta.
COMMIT;
