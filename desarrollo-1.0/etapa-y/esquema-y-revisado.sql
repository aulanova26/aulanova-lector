-- Migración Y revisada y autorizada por el propietario (27-12-2026) SOLO para lectovia-pruebas.
-- Respaldo lógico previo de las cinco tablas W restaurado y comparado en PostgreSQL desechable.
-- Las advertencias históricas de las propuestas A/J que aparecen más abajo siguen vigentes
-- para producción y para las propuestas sin revisar. Este ensamblado revisado se comprobó
-- localmente con las filas ficticias del respaldo. No toca Auth ni Storage ni el proyecto original.
-- Elimina grant intermedio de INSERT, limita revocaciones a relaciones enumeradas y añade
-- guardas de estructura y comprobaciones de privilegios/RLS al finalizar.
-- Etapa Y: esquema incremental para el laboratorio aislado, nunca producción.
-- Requiere única migración W y las ocho cuentas sintéticas confirmadas de X.
DO $guard$
BEGIN
 IF (SELECT count(*) FROM auth.users)<>8 OR
 (SELECT count(*) FROM auth.users WHERE email IN ('admin.a@lectovia.invalid','coordinador.a@lectovia.invalid','docente.a@lectovia.invalid','evaluador.a@lectovia.invalid','docente.b@lectovia.invalid','profesional@lectovia.invalid','central@lectovia.invalid','sinperfil@lectovia.invalid') AND email_confirmed_at IS NOT NULL)<>8 OR
 (SELECT count(*) FROM public.establecimientos WHERE nombre LIKE 'COLEGIO FICTICIO % - LABORATORIO')<>2 OR
 (SELECT count(*) FROM public.establecimientos)<>2 OR
 (SELECT array_agg(tablename::text ORDER BY tablename) FROM pg_tables WHERE schemaname='public') IS DISTINCT FROM ARRAY['cuentas_centrales','cuentas_profesionales','establecimientos','perfiles','usuarios_establecimientos']::text[] THEN
 RAISE EXCEPTION 'Destino no es el laboratorio X exclusivo y vacío de evaluaciones';
 END IF;
END $guard$;
CREATE TABLE public.cursos(id uuid PRIMARY KEY DEFAULT gen_random_uuid(), establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id), anio integer NOT NULL CHECK(anio BETWEEN 2020 AND 2100), nivel integer NOT NULL CHECK(nivel BETWEEN 1 AND 8), nombre text NOT NULL, UNIQUE(id,establecimiento_id));
CREATE TABLE public.estudiantes(id uuid PRIMARY KEY DEFAULT gen_random_uuid(), establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id), nombre text NOT NULL, activo boolean NOT NULL DEFAULT true, UNIQUE(id,establecimiento_id));
CREATE TABLE public.docentes_cursos(usuario_id uuid NOT NULL, establecimiento_id uuid NOT NULL, curso_id uuid NOT NULL, PRIMARY KEY(usuario_id,curso_id), FOREIGN KEY(usuario_id,establecimiento_id) REFERENCES public.usuarios_establecimientos(usuario_id,establecimiento_id), FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id));
CREATE TABLE public.matriculas(id uuid PRIMARY KEY DEFAULT gen_random_uuid(), establecimiento_id uuid NOT NULL, curso_id uuid NOT NULL, estudiante_id uuid NOT NULL, activo boolean NOT NULL DEFAULT true, fecha_retiro date, FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id), FOREIGN KEY(estudiante_id,establecimiento_id) REFERENCES public.estudiantes(id,establecimiento_id));
CREATE TABLE public.evaluaciones(id uuid PRIMARY KEY, establecimiento_id uuid NOT NULL, estudiante_id uuid NOT NULL, curso_id uuid NOT NULL, evaluador_id uuid NOT NULL REFERENCES public.perfiles(id), fecha timestamptz, texto_lectura text, duracion_segundos numeric, palabras_leidas integer, errores integer, pcpm numeric, precision_lectora numeric, calidad_lectora text, observaciones text, UNIQUE(id,establecimiento_id), FOREIGN KEY(estudiante_id,establecimiento_id) REFERENCES public.estudiantes(id,establecimiento_id), FOREIGN KEY(curso_id,establecimiento_id) REFERENCES public.cursos(id,establecimiento_id));
-- Base provisional: las definiciones definitivas G/J se instalan antes de publicar.
CREATE FUNCTION privado.rol_establecimiento(p_establecimiento uuid) RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT u.rol FROM public.usuarios_establecimientos u JOIN public.establecimientos e ON e.id=u.establecimiento_id
 WHERE u.usuario_id=auth.uid() AND u.establecimiento_id=p_establecimiento AND e.activo AND u.estado='activo' AND privado.sesion_vigente_j(u.rol='administrador')
$$;
CREATE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT false
$$;
REVOKE ALL ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid) TO authenticated;
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['cursos','estudiantes','docentes_cursos','matriculas','evaluaciones'] LOOP
 EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC,anon,authenticated',t);
 END LOOP;
END $$;

-- Adaptado de propuesta A (rama de desarrollo).
-- Lectovía 1.0 | Propuesta de evolución A. NO aplicar al proyecto remoto.
-- Requiere una copia LOCAL del esquema experimental auditado y una revisión.
-- No es una migración CLI registrada. Ejecutar pruebas de integración antes de promover.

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


-- Adaptado de propuesta B (rama de desarrollo).
-- Propuesta B: administración institucional. SOLO copia local aislada.
-- No es migración registrada. Requiere propuesta A y esquema existente.

CREATE TABLE public.licencias_establecimientos (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 establecimiento_id uuid NOT NULL REFERENCES public.establecimientos(id),
 inicio date NOT NULL,
 fin date NOT NULL CHECK (fin >= inicio),
 cupos integer NOT NULL CHECK (cupos > 0),
 tarifa_clp integer NOT NULL CHECK (tarifa_clp >= 0),
 estado text NOT NULL DEFAULT 'borrador' CHECK (estado IN ('borrador','activa','suspendida','cerrada')),
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id, establecimiento_id)
);
-- Una sola licencia activa por colegio; la renovación se activa mediante transacción de backend.
CREATE UNIQUE INDEX licencias_activa_unica ON public.licencias_establecimientos(establecimiento_id) WHERE estado='activa';

CREATE TABLE public.identidad_establecimientos (
 establecimiento_id uuid PRIMARY KEY REFERENCES public.establecimientos(id),
 nombre_visible text NOT NULL CHECK (length(btrim(nombre_visible)) BETWEEN 1 AND 160),
 color_primario text NOT NULL DEFAULT '#0B3D6E' CHECK (color_primario ~ '^#[0-9A-Fa-f]{6}$'),
 color_secundario text NOT NULL DEFAULT '#00A7B5' CHECK (color_secundario ~ '^#[0-9A-Fa-f]{6}$'),
 logo_ruta text,
 actualizado_en timestamptz NOT NULL DEFAULT now(),
 CHECK (logo_ruta IS NULL OR (split_part(logo_ruta,'/',1)=establecimiento_id::text
 AND logo_ruta ~ '^[0-9a-f-]+/logo[.](png|jpg|webp)$'))
);
-- Solo registro de eventos técnicos mínimos. Sin nombres de estudiantes ni audios.
CREATE TABLE public.auditoria_operaciones (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 establecimiento_id uuid REFERENCES public.establecimientos(id),
 actor_id uuid REFERENCES public.perfiles(id),
 accion text NOT NULL CHECK (accion IN ('colegio_creado','licencia_creada','licencia_activada',
 'licencia_suspendida','licencia_cerrada','usuario_asignado','usuario_revocado',
 'identidad_actualizada','evaluacion_corregida','audio_eliminado','exportacion')),
 objetivo_id uuid,
 creado_en timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX auditoria_est_fecha_idx ON public.auditoria_operaciones(establecimiento_id, creado_en DESC);
CREATE INDEX auditoria_actor_idx ON public.auditoria_operaciones(actor_id);

ALTER TABLE public.licencias_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.identidad_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auditoria_operaciones ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.licencias_establecimientos, public.identidad_establecimientos,
 public.auditoria_operaciones FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.identidad_establecimientos, public.licencias_establecimientos TO authenticated;
CREATE POLICY identidad_lectura ON public.identidad_establecimientos FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id) IS NOT NULL);
CREATE POLICY licencia_lectura ON public.licencias_establecimientos FOR SELECT TO authenticated
 USING (privado.rol_establecimiento(establecimiento_id)='administrador');
-- Auditoría: sin acceso directo desde el navegador. Backend pendiente, sin grants nuevos.
-- Rutas de logos, permisos de Storage, cupos efectivos, roles centrales y retención
-- deben implementarse y probarse antes de habilitar estas tablas en producción.


-- Adaptado de propuesta C (rama de desarrollo).
-- Las invitaciones pendientes se gestionarán en tabla privada y no son membresías.
-- No se otorga escritura directa: solo backend con autorización, auditoría y transacción.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.usuarios_establecimientos,public.docentes_cursos FROM PUBLIC,anon,authenticated;
ALTER TABLE public.usuarios_establecimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.docentes_cursos ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.cursos c
 WHERE c.id=p_curso AND c.establecimiento_id=p_establecimiento AND
 (privado.rol_establecimiento(p_establecimiento) IN ('administrador','coordinador')
 OR (privado.rol_establecimiento(p_establecimiento) IN ('docente','evaluador')
 AND EXISTS(SELECT 1 FROM public.docentes_cursos dc WHERE dc.usuario_id=(select auth.uid())
 AND dc.establecimiento_id=p_establecimiento AND dc.curso_id=p_curso))))
$$;
CREATE FUNCTION privado.puede_gestionar_perfil(p_establecimiento uuid,p_rol text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce((privado.rol_establecimiento(p_establecimiento)='administrador'
 AND p_rol IN ('coordinador','docente','evaluador')) OR
 (privado.rol_establecimiento(p_establecimiento)='coordinador'
 AND p_rol IN ('docente','evaluador')
 AND EXISTS(SELECT 1 FROM public.usuarios_establecimientos ue
 WHERE ue.usuario_id=(select auth.uid()) AND ue.establecimiento_id=p_establecimiento
 AND ue.estado='activo' AND ue.gestion_delegada)),false)
$$;
REVOKE ALL ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid),
 privado.puede_gestionar_perfil(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.rol_establecimiento(uuid),privado.puede_acceder_curso(uuid,uuid),
 privado.puede_gestionar_perfil(uuid,text) TO authenticated;
-- Revisar antes de producción: dueño de funciones, exposición del esquema privado,
-- políticas de membresías/perfiles, permisos de backend, permisos de informes y exportación,
-- MFA, revocación de sesiones, audio y RLS en el entorno Supabase completo.


-- Adaptado de propuesta D (rama de desarrollo).
-- Propuesta D: escritura de evaluaciones. SOLO laboratorio local, pendiente de revisión.
-- No autoriza escritura de audio ni resuelve validación de métricas en servidor.

CREATE FUNCTION privado.puede_registrar_evaluacion(p_establecimiento uuid,p_curso uuid,p_estudiante uuid,p_evaluador uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(p_evaluador=(select auth.uid())
 AND privado.puede_acceder_curso(p_establecimiento,p_curso)
 AND EXISTS(SELECT 1 FROM public.matriculas m
 WHERE m.establecimiento_id=p_establecimiento AND m.curso_id=p_curso
 AND m.estudiante_id=p_estudiante AND m.activo IS TRUE AND m.fecha_retiro IS NULL),false)
$$;
REVOKE ALL ON FUNCTION privado.puede_registrar_evaluacion(uuid,uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_registrar_evaluacion(uuid,uuid,uuid,uuid) TO authenticated;
ALTER TABLE public.evaluaciones ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.evaluaciones FROM PUBLIC,anon,authenticated;
-- Sin concesión intermedia de escritura directa; los RPC controlados se instalan al final.
-- Antes de producción revisar TODAS las políticas permissive existentes y sustituir
-- escritura directa por RPC/backend que valide protocolo, métricas, instrumento y auditoría.


-- Adaptado de propuesta E (rama de desarrollo).
-- Propuesta E: control de generación de informes. Laboratorio, NO aplicar remotamente.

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


-- Adaptado de propuesta F (rama de desarrollo).
CREATE TABLE public.estudiantes_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 codigo text NOT NULL CHECK (length(btrim(codigo)) BETWEEN 1 AND 80),
 nombre text NOT NULL CHECK (length(btrim(nombre)) BETWEEN 1 AND 160),
 nivel_escolar integer NOT NULL CHECK (nivel_escolar BETWEEN 1 AND 8),
 activo boolean NOT NULL DEFAULT true,
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id,propietario_id), UNIQUE(propietario_id,codigo)
);
CREATE TABLE public.evaluaciones_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 estudiante_id uuid NOT NULL,
 instrumento_id uuid NOT NULL REFERENCES public.instrumentos_lectores(id),
 nivel_escolar integer NOT NULL CHECK (nivel_escolar BETWEEN 1 AND 8),
 fecha date NOT NULL,
 duracion_segundos numeric NOT NULL CHECK (duracion_segundos>0 AND duracion_segundos<=60),
 palabras_leidas integer NOT NULL CHECK (palabras_leidas>=0),
 errores integer NOT NULL CHECK (errores>=0 AND errores<=palabras_leidas),
 pcpm numeric GENERATED ALWAYS AS (round((palabras_leidas-errores)*60.0/duracion_segundos,1)) STORED,
 precision_lectora numeric GENERATED ALWAYS AS (round((palabras_leidas-errores)*100.0/nullif(palabras_leidas,0),1)) STORED,
 calidad_lectora text NOT NULL CHECK(calidad_lectora IN ('No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida')),
 CHECK ((palabras_leidas=0)=(calidad_lectora='No lector')),
 observaciones text NOT NULL DEFAULT '' CHECK(length(observaciones)<=1000),
 creado_en timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id,propietario_id),
 FOREIGN KEY(estudiante_id,propietario_id) REFERENCES public.estudiantes_profesionales(id,propietario_id)
);
CREATE TABLE public.planes_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 propietario_id uuid NOT NULL REFERENCES public.cuentas_profesionales(usuario_id),
 estudiante_id uuid NOT NULL,
 inicio date NOT NULL,
 revision date NOT NULL CHECK(revision>=inicio),
 meta_pcpm numeric NOT NULL CHECK(meta_pcpm>=0 AND meta_pcpm<'Infinity'::numeric),
 objetivo text NOT NULL CHECK(length(btrim(objetivo)) BETWEEN 1 AND 300),
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(estudiante_id,propietario_id) REFERENCES public.estudiantes_profesionales(id,propietario_id)
);
CREATE INDEX profesional_estudiantes_activos_idx ON public.estudiantes_profesionales(propietario_id,activo);
CREATE INDEX profesional_eval_historial_idx ON public.evaluaciones_profesionales(propietario_id,estudiante_id,fecha);
CREATE INDEX profesional_eval_instrumento_idx ON public.evaluaciones_profesionales(instrumento_id);
CREATE INDEX profesional_plan_revision_idx ON public.planes_profesionales(propietario_id,estudiante_id,revision);
ALTER TABLE public.cuentas_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estudiantes_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evaluaciones_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.planes_profesionales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cuentas_profesionales,public.estudiantes_profesionales,public.evaluaciones_profesionales,public.planes_profesionales FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.cuentas_profesionales,public.estudiantes_profesionales,public.evaluaciones_profesionales,public.planes_profesionales TO authenticated;
CREATE POLICY cuenta_profesional_propia ON public.cuentas_profesionales FOR SELECT TO authenticated USING(usuario_id=(SELECT auth.uid()));
CREATE POLICY estudiante_profesional_propio ON public.estudiantes_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
CREATE POLICY evaluacion_profesional_propia ON public.evaluaciones_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
CREATE POLICY plan_profesional_propio ON public.planes_profesionales FOR SELECT TO authenticated
 USING(propietario_id=(SELECT auth.uid()) AND EXISTS(SELECT 1 FROM public.cuentas_profesionales c WHERE c.usuario_id=propietario_id AND c.estado='activo'));
-- Pendientes: RPC transaccional y cupos, verificación instrumento publicado/longitud,
-- marcas y prosodia, versiones de rectificación, recursos, audio y ciclo contractual.


-- Adaptado de propuesta G (rama de desarrollo).
-- Propuesta G. Alcance institucional, SOLO laboratorio desechable posterior a A-F.
-- No aplicar remotamente: exige decisión explícita del año vigente y revisión de políticas reales.

CREATE TABLE public.anios_vigentes (
 establecimiento_id uuid PRIMARY KEY REFERENCES public.establecimientos(id),
 anio integer NOT NULL CHECK(anio BETWEEN 2020 AND 2100)
);
ALTER TABLE public.matriculas ADD CONSTRAINT matriculas_id_est_uk UNIQUE(id,establecimiento_id);
CREATE TABLE public.asignaciones_pie (
 usuario_id uuid NOT NULL, establecimiento_id uuid NOT NULL, matricula_id uuid NOT NULL,
 PRIMARY KEY(usuario_id,matricula_id),
 FOREIGN KEY(usuario_id,establecimiento_id) REFERENCES public.usuarios_establecimientos(usuario_id,establecimiento_id),
 FOREIGN KEY(matricula_id,establecimiento_id) REFERENCES public.matriculas(id,establecimiento_id)
);
CREATE INDEX asignaciones_pie_matricula_idx ON public.asignaciones_pie(matricula_id,establecimiento_id);
CREATE INDEX matricula_alcance_idx ON public.matriculas(establecimiento_id,estudiante_id,curso_id) WHERE activo IS TRUE AND fecha_retiro IS NULL;
-- Preflight remoto: resolver duplicados de matrícula vigente antes de crear este índice.
CREATE UNIQUE INDEX matricula_vigente_unica_g ON public.matriculas(establecimiento_id,estudiante_id) WHERE activo IS TRUE AND fecha_retiro IS NULL;
CREATE OR REPLACE FUNCTION privado.puede_acceder_curso(p_establecimiento uuid,p_curso uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.cursos c JOIN public.anios_vigentes y ON y.establecimiento_id=c.establecimiento_id AND y.anio=c.anio
 WHERE c.id=p_curso AND c.establecimiento_id=p_establecimiento
 AND (privado.rol_establecimiento(p_establecimiento)='administrador'
 OR (privado.rol_establecimiento(p_establecimiento) IN ('coordinador','docente','evaluador') AND EXISTS(
 SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=(SELECT auth.uid()) AND d.establecimiento_id=p_establecimiento AND d.curso_id=p_curso))))
$$;
-- El acceso al historial se basa en matrícula vigente, no en el curso de origen de una medición.
CREATE FUNCTION privado.puede_acceder_estudiante(p_est uuid,p_estudiante uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.estudiantes e WHERE e.id=p_estudiante AND e.establecimiento_id=p_est
 AND (privado.rol_establecimiento(p_est)='administrador'
 OR (e.activo IS TRUE AND EXISTS(SELECT 1 FROM public.matriculas m
 WHERE m.establecimiento_id=p_est AND m.estudiante_id=p_estudiante AND m.activo IS TRUE AND m.fecha_retiro IS NULL
 AND privado.puede_acceder_curso(p_est,m.curso_id)
 AND (privado.rol_establecimiento(p_est) IN ('coordinador','docente') OR
 (privado.rol_establecimiento(p_est)='evaluador' AND EXISTS(SELECT 1 FROM public.asignaciones_pie a WHERE a.usuario_id=(SELECT auth.uid()) AND a.establecimiento_id=p_est AND a.matricula_id=m.id)))))))
$$;
CREATE OR REPLACE FUNCTION privado.puede_registrar_evaluacion(p_establecimiento uuid,p_curso uuid,p_estudiante uuid,p_evaluador uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(p_evaluador=(SELECT auth.uid()) AND privado.puede_acceder_curso(p_establecimiento,p_curso)
 AND EXISTS(SELECT 1 FROM public.estudiantes e JOIN public.matriculas m ON m.estudiante_id=e.id AND m.establecimiento_id=e.establecimiento_id
 WHERE e.id=p_estudiante AND e.establecimiento_id=p_establecimiento AND e.activo IS TRUE AND m.curso_id=p_curso AND m.activo IS TRUE AND m.fecha_retiro IS NULL
 AND (privado.rol_establecimiento(p_establecimiento)<>'evaluador' OR EXISTS(SELECT 1 FROM public.asignaciones_pie a WHERE a.usuario_id=(SELECT auth.uid()) AND a.establecimiento_id=p_establecimiento AND a.matricula_id=m.id))),false)
$$;
CREATE FUNCTION privado.puede_gestionar_usuario(p_est uuid,p_usuario uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM public.usuarios_establecimientos u WHERE u.usuario_id=p_usuario AND u.establecimiento_id=p_est AND u.estado='activo'
 AND privado.puede_gestionar_perfil(p_est,u.rol)
 AND (privado.rol_establecimiento(p_est)='administrador' OR
 (EXISTS(SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=p_usuario AND d.establecimiento_id=p_est)
 AND NOT EXISTS(SELECT 1 FROM public.docentes_cursos d WHERE d.usuario_id=p_usuario AND d.establecimiento_id=p_est AND NOT privado.puede_acceder_curso(p_est,d.curso_id)))))
$$;
REVOKE ALL ON FUNCTION privado.puede_acceder_estudiante(uuid,uuid),privado.puede_gestionar_usuario(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_acceder_estudiante(uuid,uuid),privado.puede_gestionar_usuario(uuid,uuid) TO authenticated;
-- Sustituir predicados generales por alcance individual. No ampliar permisos por OR con políticas antiguas.
ALTER TABLE public.anios_vigentes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.asignaciones_pie ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cursos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estudiantes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.matriculas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evaluaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.errores_lectura ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.anios_vigentes,public.asignaciones_pie,public.cursos,public.estudiantes,public.matriculas,public.evaluaciones,public.errores_lectura FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.anios_vigentes,public.asignaciones_pie,public.cursos,public.estudiantes,public.matriculas,public.evaluaciones,public.errores_lectura TO authenticated;
-- Eliminar todas las políticas de estas tablas en la copia aislada; producción requiere revisión individual.
DROP POLICY errores_lectura_autorizada ON public.errores_lectura;
CREATE POLICY anio_lectura_g ON public.anios_vigentes FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id) IS NOT NULL);
CREATE POLICY pie_lectura_g ON public.asignaciones_pie FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR (usuario_id=(SELECT auth.uid()) AND privado.rol_establecimiento(establecimiento_id)='evaluador'));
CREATE POLICY curso_lectura_g ON public.cursos FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR privado.puede_acceder_curso(establecimiento_id,id));
CREATE POLICY estudiante_lectura_g ON public.estudiantes FOR SELECT TO authenticated USING(privado.puede_acceder_estudiante(establecimiento_id,id));
CREATE POLICY matricula_lectura_g ON public.matriculas FOR SELECT TO authenticated USING(privado.rol_establecimiento(establecimiento_id)='administrador' OR (activo IS TRUE AND fecha_retiro IS NULL AND privado.puede_acceder_curso(establecimiento_id,curso_id) AND privado.puede_acceder_estudiante(establecimiento_id,estudiante_id)));
CREATE POLICY eval_lectura_g ON public.evaluaciones FOR SELECT TO authenticated USING(privado.puede_acceder_estudiante(establecimiento_id,estudiante_id));
CREATE POLICY errores_lectura_g ON public.errores_lectura FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=evaluacion_id AND e.establecimiento_id=errores_lectura.establecimiento_id));
-- La autorización de voz no se expone a coordinadores fuera de sus cursos.
DROP POLICY IF EXISTS autorizaciones_lectura ON public.autorizaciones_audio;
CREATE POLICY autorizaciones_lectura_g ON public.autorizaciones_audio FOR SELECT TO authenticated
 USING(privado.rol_establecimiento(establecimiento_id) IN ('administrador','coordinador') AND privado.puede_acceder_estudiante(establecimiento_id,estudiante_id));
CREATE FUNCTION privado.puede_informe_individual(p_est uuid,p_estudiante uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT coalesce(privado.puede_acceder_estudiante(p_est,p_estudiante) AND
 (privado.rol_establecimiento(p_est) IN ('administrador','coordinador','docente') OR EXISTS(
 SELECT 1 FROM public.usuarios_establecimientos u WHERE u.usuario_id=(SELECT auth.uid()) AND u.establecimiento_id=p_est AND u.rol='evaluador' AND u.estado='activo' AND u.informes_autorizados)),false)
$$;
REVOKE ALL ON FUNCTION privado.puede_informe_individual(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION privado.puede_informe_individual(uuid,uuid) TO authenticated;
-- Un informe colectivo PIE debe filtrar todas las filas por el predicado individual; no basta autorizar el curso.
-- La gestión de usuarios sigue sin escritura cliente; usar autorización por usuario y por curso en el futuro RPC.
-- No incluye perfiles, metadatos de grabaciones ni storage.objects: requieren políticas específicas.


-- Adaptado de propuesta H (rama de desarrollo).
-- Propuesta H: persistencia profesional y rectificación autónoma, exclusivamente laboratorio.
-- A-F/G requeridos. No expone un RPC público ni modifica Supabase remoto.

ALTER TABLE public.evaluaciones_profesionales ADD COLUMN marcas integer[],
 ADD COLUMN prosodia jsonb, ADD COLUMN solicitud jsonb;
CREATE TABLE public.rectificaciones_profesionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 evaluacion_id uuid NOT NULL, propietario_id uuid NOT NULL,
 revision integer NOT NULL CHECK(revision>0),
 motivo text NOT NULL CHECK(length(btrim(motivo)) BETWEEN 8 AND 300),
 anterior jsonb NOT NULL, nuevo jsonb NOT NULL,
 creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(evaluacion_id,propietario_id) REFERENCES public.evaluaciones_profesionales(id,propietario_id),
 UNIQUE(evaluacion_id,revision)
);
ALTER TABLE public.rectificaciones_profesionales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.rectificaciones_profesionales FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.rectificaciones_profesionales TO authenticated;
CREATE POLICY rectificacion_profesional_propia ON public.rectificaciones_profesionales FOR SELECT TO authenticated
 USING(EXISTS(SELECT 1 FROM public.evaluaciones_profesionales e WHERE e.id=evaluacion_id AND e.propietario_id=rectificaciones_profesionales.propietario_id));
-- Validador de medición compartido. Las métricas jamás se reciben del navegador.
CREATE FUNCTION privado.medicion_h(p_max integer,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE m integer[]; n integer;
BEGIN
 IF p_max IS NULL OR p_ultima IS NULL OR p_ultima<0 OR p_ultima>p_max OR p_marcas IS NULL
 OR p_segundos IS NULL OR NOT(p_segundos>0 AND p_segundos<=60)
 OR p_calidad IS NULL OR p_calidad NOT IN ('No lector','Silábica','Palabra a palabra','Unidades cortas','Fluida')
 OR (p_ultima=0)<>(p_calidad='No lector') OR p_notas IS NULL OR length(p_notas)>1000
 THEN RAISE EXCEPTION 'Medición inválida' USING ERRCODE='22023'; END IF;
 IF array_ndims(p_marcas)>1 OR EXISTS(SELECT 1 FROM unnest(p_marcas) v WHERE v IS NULL OR v<1 OR v>p_ultima)
 OR cardinality(p_marcas)<>(SELECT count(DISTINCT v) FROM unnest(p_marcas) v)
 THEN RAISE EXCEPTION 'Marcas inválidas' USING ERRCODE='22023'; END IF;
 IF p_prosodia IS NOT NULL AND (jsonb_typeof(p_prosodia)<>'object' OR
 (p_prosodia-ARRAY['entonacion','pausas','ritmo','enfasis','expresividad'])<>'{}'::jsonb OR
 EXISTS(SELECT 1 FROM jsonb_each(CASE WHEN jsonb_typeof(p_prosodia)='object' THEN p_prosodia ELSE '{}'::jsonb END) j WHERE j.value NOT IN ('null'::jsonb,'1'::jsonb,'2'::jsonb,'3'::jsonb)))
 THEN RAISE EXCEPTION 'Prosodia inválida' USING ERRCODE='22023'; END IF;
 SELECT coalesce(array_agg(v ORDER BY v),'{}'::integer[]) INTO m FROM unnest(p_marcas) v;
 n:=cardinality(m);
 RETURN jsonb_build_object('ultima',p_ultima,'marcas',m,'segundos',p_segundos,'calidad',p_calidad,'prosodia',p_prosodia,'observaciones',btrim(p_notas),
 'errores',n,'pcpm',round((p_ultima-n)*60.0/p_segundos,1),'precision',round((p_ultima-n)*100.0/nullif(p_ultima,0),1));
END $$;
-- Funciones privilegiadas en esquema no expuesto, con actor obtenido de Auth y comprobaciones propias.
-- Grants authenticated exclusivamente para pruebas SQL del laboratorio. En producción diseñar wrapper y revisar exposición.
CREATE FUNCTION privado.guardar_profesional_h(p_id uuid,p_estudiante uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); est public.estudiantes_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; old public.evaluaciones_profesionales%ROWTYPE; m jsonb; req jsonb;
BEGIN
 IF actor IS NULL OR p_id IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Solicitud inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO est FROM public.estudiantes_profesionales WHERE id=p_estudiante AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=p_instrumento;
 IF NOT FOUND OR ins.nivel<>est.nivel_escolar THEN RAISE EXCEPTION 'Instrumento no disponible para el nivel' USING ERRCODE='22023'; END IF;
 m:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 req:=jsonb_build_object('estudiante',p_estudiante,'instrumento',p_instrumento,'fecha',p_fecha,'medicion',m);
 SELECT * INTO old FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF FOUND THEN IF old.solicitud=req THEN RETURN p_id; ELSE RAISE EXCEPTION 'Identificador ya utilizado' USING ERRCODE='22023'; END IF; END IF;
 IF NOT ins.publicado THEN RAISE EXCEPTION 'Instrumento no publicado' USING ERRCODE='22023'; END IF;
 INSERT INTO public.evaluaciones_profesionales(id,propietario_id,estudiante_id,instrumento_id,nivel_escolar,fecha,duracion_segundos,palabras_leidas,errores,calidad_lectora,observaciones,marcas,prosodia,solicitud)
 VALUES(p_id,actor,p_estudiante,p_instrumento,est.nivel_escolar,p_fecha,p_segundos,p_ultima,(m->>'errores')::integer,p_calidad,m->>'observaciones',ARRAY(SELECT v::integer FROM jsonb_array_elements_text(m->'marcas') v),p_prosodia,req)
 ON CONFLICT(id) DO NOTHING;
 IF NOT FOUND THEN RAISE EXCEPTION 'Identificador no disponible' USING ERRCODE='22023'; END IF;
 RETURN p_id;
END $$;
CREATE FUNCTION privado.rectificar_profesional_h(p_id uuid,p_revision integer,p_motivo text,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); e public.evaluaciones_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; v integer; previo jsonb; nuevo jsonb;
BEGIN
 IF actor IS NULL OR p_revision IS NULL OR p_revision<0 OR p_motivo IS NULL OR length(btrim(p_motivo)) NOT BETWEEN 8 AND 300 THEN RAISE EXCEPTION 'Rectificación inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.estudiantes_profesionales WHERE id=e.estudiante_id AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor FOR UPDATE;
 IF NOT FOUND OR e.solicitud IS NULL THEN RAISE EXCEPTION 'Evaluación histórica no rectificable por este procedimiento' USING ERRCODE='22023'; END IF;
 SELECT r.revision,r.nuevo INTO v,previo FROM public.rectificaciones_profesionales r WHERE r.evaluacion_id=e.id ORDER BY r.revision DESC LIMIT 1;
 IF NOT FOUND THEN v:=0; previo:=e.solicitud->'medicion'; END IF;
 IF v<>p_revision THEN RAISE EXCEPTION 'Versión desactualizada' USING ERRCODE='40001'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=e.instrumento_id;
 nuevo:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 IF nuevo=previo THEN RAISE EXCEPTION 'Sin cambios' USING ERRCODE='22023'; END IF;
 INSERT INTO public.rectificaciones_profesionales(evaluacion_id,propietario_id,revision,motivo,anterior,nuevo) VALUES(e.id,actor,v+1,btrim(p_motivo),previo,nuevo);
 RETURN v+1;
END $$;
REVOKE ALL ON FUNCTION privado.medicion_h(integer,integer,integer[],numeric,text,jsonb,text),
 privado.guardar_profesional_h(uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),
 privado.rectificar_profesional_h(uuid,integer,text,integer,integer[],numeric,text,jsonb,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.guardar_profesional_h(uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),
 privado.rectificar_profesional_h(uuid,integer,text,integer,integer[],numeric,text,jsonb,text) TO authenticated;
CREATE VIEW public.evaluaciones_profesionales_vigentes WITH(security_invoker=true) AS
 SELECT e.id,e.propietario_id,e.estudiante_id,e.instrumento_id,e.nivel_escolar,e.fecha,
 coalesce(r.revision,0) AS revision,
 coalesce((r.nuevo->>'pcpm')::numeric,e.pcpm) AS pcpm,
 CASE WHEN r.revision IS NOT NULL THEN (r.nuevo->>'precision')::numeric ELSE e.precision_lectora END AS precision_lectora,
 coalesce(r.nuevo->>'calidad',e.calidad_lectora) AS calidad_lectora,
 coalesce(r.nuevo,e.solicitud->'medicion') AS medicion
 FROM public.evaluaciones_profesionales e LEFT JOIN LATERAL (
 SELECT x.revision,x.nuevo FROM public.rectificaciones_profesionales x WHERE x.evaluacion_id=e.id ORDER BY x.revision DESC LIMIT 1
 ) r ON true;
REVOKE ALL ON public.evaluaciones_profesionales_vigentes FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.evaluaciones_profesionales_vigentes TO authenticated;


-- Adaptado de propuesta I (rama de desarrollo).
-- Propuesta I: persistencia institucional. SOLO PostgreSQL desechable después de H.
-- No publicar RPC, no habilitar audio, no ejecutar contra Supabase remoto.

ALTER TABLE public.evaluaciones ADD COLUMN solicitud jsonb, ADD COLUMN marcas integer[];
CREATE TABLE public.rectificaciones_institucionales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), evaluacion_id uuid NOT NULL,
 establecimiento_id uuid NOT NULL, actor_id uuid NOT NULL REFERENCES public.perfiles(id),
 revision integer NOT NULL CHECK(revision>0), motivo text NOT NULL CHECK(length(btrim(motivo)) BETWEEN 8 AND 300),
 anterior jsonb NOT NULL,nuevo jsonb NOT NULL,creado_en timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(evaluacion_id,establecimiento_id) REFERENCES public.evaluaciones(id,establecimiento_id),
 UNIQUE(evaluacion_id,revision)
);
ALTER TABLE public.rectificaciones_institucionales ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.rectificaciones_institucionales FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.rectificaciones_institucionales TO authenticated;
CREATE POLICY rectificacion_lectura_i ON public.rectificaciones_institucionales FOR SELECT TO authenticated
 USING(EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.id=evaluacion_id AND e.establecimiento_id=rectificaciones_institucionales.establecimiento_id));
-- El texto y versión publicados o ya utilizados no pueden editarse en el lugar.
CREATE FUNCTION privado.inmutable_instrumento_i() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 IF (NEW.codigo,NEW.version,NEW.nivel,NEW.titulo,NEW.texto) IS DISTINCT FROM (OLD.codigo,OLD.version,OLD.nivel,OLD.titulo,OLD.texto)
 AND (OLD.publicado OR EXISTS(SELECT 1 FROM public.evaluaciones e WHERE e.instrumento_id=OLD.id)
 OR EXISTS(SELECT 1 FROM public.evaluaciones_profesionales e WHERE e.instrumento_id=OLD.id))
 THEN RAISE EXCEPTION 'Crea una versión nueva del instrumento' USING ERRCODE='22023'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION privado.inmutable_instrumento_i() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER instrumento_inmutable_i BEFORE UPDATE ON public.instrumentos_lectores
 FOR EACH ROW EXECUTE FUNCTION privado.inmutable_instrumento_i();
CREATE FUNCTION privado.guardar_institucional_i(p_id uuid,p_est uuid,p_curso uuid,p_estudiante uuid,p_periodo uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); c public.cursos%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; previo public.evaluaciones%ROWTYPE; m jsonb; req jsonb;
BEGIN
 IF actor IS NULL OR p_id IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Solicitud inválida' USING ERRCODE='22023'; END IF;
 -- Orden de bloqueo compartido con futuras operaciones de gestión: colegio, membresía, matrícula, instrumento.
 PERFORM 1 FROM public.establecimientos WHERE id=p_est AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Colegio no autorizado' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.usuarios_establecimientos WHERE establecimiento_id=p_est AND usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Membresía no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.matriculas WHERE establecimiento_id=p_est AND curso_id=p_curso AND estudiante_id=p_estudiante AND activo AND fecha_retiro IS NULL FOR UPDATE;
 IF NOT FOUND OR NOT privado.puede_registrar_evaluacion(p_est,p_curso,p_estudiante,actor) THEN RAISE EXCEPTION 'Evaluación fuera de alcance' USING ERRCODE='42501'; END IF;
 SELECT * INTO c FROM public.cursos WHERE id=p_curso AND establecimiento_id=p_est;
 IF NOT FOUND THEN RAISE EXCEPTION 'Curso inválido' USING ERRCODE='22023'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=p_instrumento FOR SHARE;
 IF NOT FOUND OR ins.nivel<>c.nivel THEN RAISE EXCEPTION 'Instrumento de nivel incorrecto' USING ERRCODE='22023'; END IF;
 m:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 req:=jsonb_build_object('colegio',p_est,'curso',p_curso,'estudiante',p_estudiante,'periodo',p_periodo,'instrumento',p_instrumento,'fecha',p_fecha,'medicion',m);
 SELECT * INTO previo FROM public.evaluaciones WHERE id=p_id AND establecimiento_id=p_est AND evaluador_id=actor;
 IF FOUND THEN IF previo.solicitud=req THEN RETURN p_id; ELSE RAISE EXCEPTION 'Identificador ya utilizado' USING ERRCODE='22023'; END IF; END IF;
 IF NOT ins.publicado OR NOT EXISTS(SELECT 1 FROM public.periodos_evaluacion pe WHERE pe.id=p_periodo AND pe.establecimiento_id=p_est AND pe.anio=c.anio AND p_fecha BETWEEN pe.inicio AND pe.fin)
 THEN RAISE EXCEPTION 'Instrumento o período no autorizado' USING ERRCODE='22023'; END IF;
 -- En laboratorio la licencia cubre la fecha evaluada. En producción añadir comprobación de reloj del servidor y política offline.
 IF NOT EXISTS(SELECT 1 FROM public.licencias_establecimientos l WHERE l.establecimiento_id=p_est AND l.estado='activa' AND p_fecha BETWEEN l.inicio AND l.fin)
 THEN RAISE EXCEPTION 'Licencia no vigente para la fecha' USING ERRCODE='42501'; END IF;
 INSERT INTO public.evaluaciones(id,establecimiento_id,curso_id,estudiante_id,evaluador_id,anio_escolar,periodo_id,instrumento_id,fecha,texto_lectura,duracion_segundos,palabras_leidas,errores,pcpm,precision_lectora,calidad_lectora,prosodia,observaciones,modalidad_audio,solicitud,marcas)
 VALUES(p_id,p_est,p_curso,p_estudiante,actor,c.anio,p_periodo,p_instrumento,p_fecha::timestamp AT TIME ZONE 'America/Santiago',ins.texto,p_segundos,p_ultima,(m->>'errores')::integer,(m->>'pcpm')::numeric,(m->>'precision')::numeric,p_calidad,p_prosodia,m->>'observaciones','sin_audio',req,ARRAY(SELECT v::integer FROM jsonb_array_elements_text(m->'marcas') v))
 ON CONFLICT(id) DO NOTHING;
 IF NOT FOUND THEN RAISE EXCEPTION 'Identificador no disponible' USING ERRCODE='22023'; END IF;
 INSERT INTO public.errores_lectura(evaluacion_id,establecimiento_id,posicion,tipo,secuencia)
 SELECT p_id,p_est,v::integer,'otro',ord::integer FROM jsonb_array_elements_text(m->'marcas') WITH ORDINALITY z(v,ord);
 RETURN p_id;
END $$;
CREATE FUNCTION privado.rectificar_institucional_i(p_id uuid,p_revision integer,p_motivo text,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); e public.evaluaciones%ROWTYPE; v integer; anterior_m jsonb; nuevo_m jsonb;
BEGIN
 IF actor IS NULL OR p_revision IS NULL OR p_revision<0 OR p_motivo IS NULL OR length(btrim(p_motivo)) NOT BETWEEN 8 AND 300 THEN RAISE EXCEPTION 'Rectificación inválida' USING ERRCODE='22023'; END IF;
 SELECT * INTO e FROM public.evaluaciones WHERE id=p_id AND evaluador_id=actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.establecimientos WHERE id=e.establecimiento_id AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Colegio no autorizado' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.usuarios_establecimientos WHERE establecimiento_id=e.establecimiento_id AND usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Membresía no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.matriculas WHERE establecimiento_id=e.establecimiento_id AND estudiante_id=e.estudiante_id AND curso_id=e.curso_id AND activo AND fecha_retiro IS NULL FOR UPDATE;
 IF NOT FOUND OR NOT privado.puede_registrar_evaluacion(e.establecimiento_id,e.curso_id,e.estudiante_id,actor) THEN RAISE EXCEPTION 'Rectificación fuera de alcance vigente' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones WHERE id=p_id AND evaluador_id=actor FOR UPDATE;
 IF NOT FOUND OR e.solicitud IS NULL THEN RAISE EXCEPTION 'Evaluación histórica requiere procedimiento de revisión' USING ERRCODE='22023'; END IF;
 SELECT r.revision,r.nuevo INTO v,anterior_m FROM public.rectificaciones_institucionales r WHERE r.evaluacion_id=e.id ORDER BY r.revision DESC LIMIT 1;
 IF NOT FOUND THEN v:=0; anterior_m:=e.solicitud->'medicion'; END IF;
 IF v<>p_revision THEN RAISE EXCEPTION 'Versión desactualizada' USING ERRCODE='40001'; END IF;
 nuevo_m:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(e.texto_lectura),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 IF nuevo_m=anterior_m THEN RAISE EXCEPTION 'Sin cambios' USING ERRCODE='22023'; END IF;
 INSERT INTO public.rectificaciones_institucionales(evaluacion_id,establecimiento_id,actor_id,revision,motivo,anterior,nuevo)
 VALUES(e.id,e.establecimiento_id,actor,v+1,btrim(p_motivo),anterior_m,nuevo_m);
 INSERT INTO public.auditoria_operaciones(establecimiento_id,actor_id,accion,objetivo_id) VALUES(e.establecimiento_id,actor,'evaluacion_corregida',e.id);
 RETURN v+1;
END $$;
REVOKE ALL ON FUNCTION privado.guardar_institucional_i(uuid,uuid,uuid,uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),
 privado.rectificar_institucional_i(uuid,integer,text,integer,integer[],numeric,text,jsonb,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION privado.guardar_institucional_i(uuid,uuid,uuid,uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),
 privado.rectificar_institucional_i(uuid,integer,text,integer,integer[],numeric,text,jsonb,text) TO authenticated;
CREATE VIEW public.evaluaciones_institucionales_vigentes WITH(security_invoker=true) AS
 SELECT e.id,e.establecimiento_id,e.estudiante_id,e.curso_id,e.evaluador_id,e.anio_escolar,e.periodo_id,e.instrumento_id,e.fecha,
 coalesce(r.revision,0) AS revision,coalesce((r.nuevo->>'pcpm')::numeric,e.pcpm) AS pcpm,
 CASE WHEN r.revision IS NOT NULL THEN (r.nuevo->>'precision')::numeric ELSE e.precision_lectora END AS precision_lectora,
 coalesce(r.nuevo->>'calidad',e.calidad_lectora) AS calidad_lectora,coalesce(r.nuevo,e.solicitud->'medicion') AS medicion
 FROM public.evaluaciones e LEFT JOIN LATERAL(
 SELECT x.revision,x.nuevo FROM public.rectificaciones_institucionales x WHERE x.evaluacion_id=e.id ORDER BY x.revision DESC LIMIT 1
 ) r ON true;
REVOKE ALL ON public.evaluaciones_institucionales_vigentes FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.evaluaciones_institucionales_vigentes TO authenticated;
-- Pendiente: rectificación excepcional por segunda autoridad, apoyos, audio, exportación, Auth y carreras de gestión.


-- Adaptado de propuesta J (rama de desarrollo).
-- Capa restrictiva adicional en tablas de laboratorio ya protegidas por RLS.
-- No convierte una sesión válida en autorización de datos: las políticas previas siguen siendo necesarias.
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['cuentas_profesionales','estudiantes_profesionales','evaluaciones_profesionales','planes_profesionales','rectificaciones_profesionales','anios_vigentes','asignaciones_pie','cursos','estudiantes','matriculas','evaluaciones','errores_lectura','rectificaciones_institucionales','periodos_evaluacion','instrumentos_lectores','autorizaciones_audio','identidad_establecimientos','licencias_establecimientos'] LOOP
 EXECUTE format('CREATE POLICY sesion_vigente_j ON public.%I AS RESTRICTIVE FOR SELECT TO authenticated USING(privado.sesion_vigente_j(false))',t);
 END LOOP;
END $$;
CREATE OR REPLACE FUNCTION privado.guardar_profesional_h(p_id uuid,p_estudiante uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); est public.estudiantes_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; old public.evaluaciones_profesionales%ROWTYPE; m jsonb; req jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 IF actor IS NULL OR p_id IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Solicitud inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO est FROM public.estudiantes_profesionales WHERE id=p_estudiante AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=p_instrumento;
 IF NOT FOUND OR ins.nivel<>est.nivel_escolar THEN RAISE EXCEPTION 'Instrumento no disponible para el nivel' USING ERRCODE='22023'; END IF;
 m:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 req:=jsonb_build_object('estudiante',p_estudiante,'instrumento',p_instrumento,'fecha',p_fecha,'medicion',m);
 SELECT * INTO old FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF FOUND THEN IF old.solicitud=req THEN RETURN p_id; ELSE RAISE EXCEPTION 'Identificador ya utilizado' USING ERRCODE='22023'; END IF; END IF;
 IF NOT ins.publicado THEN RAISE EXCEPTION 'Instrumento no publicado' USING ERRCODE='22023'; END IF;
 INSERT INTO public.evaluaciones_profesionales(id,propietario_id,estudiante_id,instrumento_id,nivel_escolar,fecha,duracion_segundos,palabras_leidas,errores,calidad_lectora,observaciones,marcas,prosodia,solicitud)
 VALUES(p_id,actor,p_estudiante,p_instrumento,est.nivel_escolar,p_fecha,p_segundos,p_ultima,(m->>'errores')::integer,p_calidad,m->>'observaciones',ARRAY(SELECT v::integer FROM jsonb_array_elements_text(m->'marcas') v),p_prosodia,req)
 ON CONFLICT(id) DO NOTHING;
 IF NOT FOUND THEN RAISE EXCEPTION 'Identificador no disponible' USING ERRCODE='22023'; END IF;
 RETURN p_id;
END $$;
CREATE OR REPLACE FUNCTION privado.rectificar_profesional_h(p_id uuid,p_revision integer,p_motivo text,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid(); e public.evaluaciones_profesionales%ROWTYPE; ins public.instrumentos_lectores%ROWTYPE; v integer; previo jsonb; nuevo jsonb;
BEGIN
 IF NOT privado.sesion_vigente_j(false) THEN RAISE EXCEPTION 'Sesión no autorizada' USING ERRCODE='42501'; END IF;
 IF actor IS NULL OR p_revision IS NULL OR p_revision<0 OR p_motivo IS NULL OR length(btrim(p_motivo)) NOT BETWEEN 8 AND 300 THEN RAISE EXCEPTION 'Rectificación inválida' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.cuentas_profesionales WHERE usuario_id=actor AND estado='activo' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Cuenta no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'Evaluación no autorizada' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.estudiantes_profesionales WHERE id=e.estudiante_id AND propietario_id=actor AND activo FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Ficha no autorizada' USING ERRCODE='42501'; END IF;
 SELECT * INTO e FROM public.evaluaciones_profesionales WHERE id=p_id AND propietario_id=actor FOR UPDATE;
 IF NOT FOUND OR e.solicitud IS NULL THEN RAISE EXCEPTION 'Evaluación histórica no rectificable por este procedimiento' USING ERRCODE='22023'; END IF;
 SELECT r.revision,r.nuevo INTO v,previo FROM public.rectificaciones_profesionales r WHERE r.evaluacion_id=e.id ORDER BY r.revision DESC LIMIT 1;
 IF NOT FOUND THEN v:=0; previo:=e.solicitud->'medicion'; END IF;
 IF v<>p_revision THEN RAISE EXCEPTION 'Versión desactualizada' USING ERRCODE='40001'; END IF;
 SELECT * INTO ins FROM public.instrumentos_lectores WHERE id=e.instrumento_id;
 nuevo:=privado.medicion_h(cardinality(regexp_split_to_array(btrim(ins.texto),'\s+')),p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 IF nuevo=previo THEN RAISE EXCEPTION 'Sin cambios' USING ERRCODE='22023'; END IF;
 INSERT INTO public.rectificaciones_profesionales(evaluacion_id,propietario_id,revision,motivo,anterior,nuevo) VALUES(e.id,actor,v+1,btrim(p_motivo),previo,nuevo);
 RETURN v+1;
END $$;


-- Adaptado de propuesta O (rama de desarrollo).
-- O: historial individual y revisión de mediciones sobre vistas vigentes. Solo laboratorio.
-- SECURITY INVOKER: RLS conserva el alcance. Permiso especial de informe institucional antes de extraer resultados.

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


CREATE FUNCTION public.lectovia_guardar_i_y(p_id uuid,p_est uuid,p_curso uuid,p_estudiante uuid,p_periodo uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE v jsonb;
BEGIN
 PERFORM privado.guardar_institucional_i(p_id,p_est,p_curso,p_estudiante,p_periodo,p_instrumento,p_fecha,p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 SELECT to_jsonb(e) INTO v FROM public.evaluaciones_institucionales_vigentes e WHERE e.id=p_id;
 IF v IS NULL THEN RAISE EXCEPTION 'Evaluación no verificable' USING ERRCODE='42501'; END IF;
 RETURN v;
END $$;
CREATE FUNCTION public.lectovia_guardar_p_y(p_id uuid,p_estudiante uuid,p_instrumento uuid,p_fecha date,p_ultima integer,p_marcas integer[],p_segundos numeric,p_calidad text,p_prosodia jsonb,p_notas text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE v jsonb;
BEGIN
 PERFORM privado.guardar_profesional_h(p_id,p_estudiante,p_instrumento,p_fecha,p_ultima,p_marcas,p_segundos,p_calidad,p_prosodia,p_notas);
 SELECT to_jsonb(e) INTO v FROM public.evaluaciones_profesionales_vigentes e WHERE e.id=p_id;
 IF v IS NULL THEN RAISE EXCEPTION 'Evaluación no verificable' USING ERRCODE='42501'; END IF;
 RETURN v;
END $$;
CREATE FUNCTION public.lectovia_historial_i_y(p_est uuid,p_estudiante uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT privado.historial_i_o(p_est,p_estudiante,false)
$$;
CREATE FUNCTION public.lectovia_historial_p_y(p_estudiante uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT privado.historial_p_o(p_estudiante,false)
$$;
REVOKE ALL ON FUNCTION public.lectovia_guardar_i_y(uuid,uuid,uuid,uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),public.lectovia_guardar_p_y(uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),public.lectovia_historial_i_y(uuid,uuid),public.lectovia_historial_p_y(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.lectovia_guardar_i_y(uuid,uuid,uuid,uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),public.lectovia_guardar_p_y(uuid,uuid,uuid,date,integer,integer[],numeric,text,jsonb,text),public.lectovia_historial_i_y(uuid,uuid),public.lectovia_historial_p_y(uuid) TO authenticated;
-- Ninguna escritura directa al cliente. Solo acceso SQL invoker a vistas y tablas RLS.
REVOKE INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER ON public.cursos,public.estudiantes,public.docentes_cursos,public.matriculas,public.evaluaciones,public.periodos_evaluacion,public.instrumentos_lectores,public.errores_lectura,public.autorizaciones_audio,public.licencias_establecimientos,public.identidad_establecimientos,public.auditoria_operaciones,public.estudiantes_profesionales,public.evaluaciones_profesionales,public.planes_profesionales,public.anios_vigentes,public.asignaciones_pie,public.rectificaciones_profesionales,public.rectificaciones_institucionales,public.evaluaciones_profesionales_vigentes,public.evaluaciones_institucionales_vigentes,public.cuentas_profesionales FROM PUBLIC,anon,authenticated;
-- Los usuarios sin rol no consultan catálogo aunque estén autenticados.
CREATE POLICY instrumento_contexto_y ON public.instrumentos_lectores AS RESTRICTIVE FOR SELECT TO authenticated
USING(EXISTS(SELECT 1 FROM jsonb_array_elements(privado.contextos_j()->'instituciones') r WHERE NOT (r->>'requiere_mfa')::boolean) OR (privado.contextos_j()->>'profesional')::boolean);

-- Comprobaciones dentro de la misma migración: si falla una, no debe promoverse.
DO $verify$
BEGIN
 IF (SELECT count(*) FROM pg_tables WHERE schemaname='public')<>24 OR EXISTS(
 SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname='public' AND c.relkind='r' AND NOT c.relrowsecurity
 ) OR EXISTS(
 SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname='public' AND c.relkind IN('r','v')
 AND (has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
 OR has_table_privilege('authenticated',c.oid,'INSERT,UPDATE,DELETE,TRUNCATE'))
 ) THEN RAISE EXCEPTION 'Validación final de RLS o privilegios falló'; END IF;
END $verify$;
