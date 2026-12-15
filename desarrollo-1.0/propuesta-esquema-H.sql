-- Propuesta H: persistencia profesional y rectificación autónoma, exclusivamente laboratorio.
-- A-F/G requeridos. No expone un RPC público ni modifica Supabase remoto.
BEGIN;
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
 IF NOT FOUND THEN RAISE EXCEPTION 'Instrumento no disponible' USING ERRCODE='22023'; END IF;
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
COMMIT;
