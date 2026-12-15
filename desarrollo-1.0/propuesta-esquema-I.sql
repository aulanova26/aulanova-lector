-- Propuesta I: persistencia institucional. SOLO PostgreSQL desechable después de H.
-- No publicar RPC, no habilitar audio, no ejecutar contra Supabase remoto.
BEGIN;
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
COMMIT;
