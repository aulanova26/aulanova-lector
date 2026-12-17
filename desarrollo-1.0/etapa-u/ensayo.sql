-- Solo psql. Ensayo de transición con tablas temporales y filas inventadas.
-- Se conserva la forma de las columnas relevantes, sin políticas ni claves externas.
\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE evaluaciones (
 id uuid PRIMARY KEY, establecimiento_id uuid NOT NULL, curso_id uuid NOT NULL,
 estudiante_id uuid NOT NULL, evaluador_id uuid, fecha timestamptz, texto_lectura text,
 duracion_segundos numeric, palabras_leidas integer, errores integer, pcpm numeric,
 precision_lectora numeric, calidad_lectora text, observaciones text, actividades jsonb, nivel_desempeno text
);
CREATE TEMP TABLE usuarios_establecimientos (
 usuario_id uuid NOT NULL, establecimiento_id uuid NOT NULL, rol text NOT NULL,
 PRIMARY KEY(usuario_id,establecimiento_id)
);
INSERT INTO pg_temp.usuarios_establecimientos
 SELECT gen_random_uuid(),gen_random_uuid(),r FROM unnest(ARRAY['administrador','coordinador','docente','evaluador']) r;
INSERT INTO pg_temp.evaluaciones
 SELECT gen_random_uuid(),establecimiento_id,gen_random_uuid(),gen_random_uuid(),usuario_id,
 now(),'Texto de prueba',60,80,2,78,97.5,'Fluida','Ejemplo','["L01"]','Ejemplo'
 FROM pg_temp.usuarios_establecimientos;
CREATE TEMP TABLE previas AS SELECT id,to_jsonb(e) AS fila FROM pg_temp.evaluaciones e;
CREATE TEMP TABLE miembros AS SELECT usuario_id,to_jsonb(u) AS fila FROM pg_temp.usuarios_establecimientos u;
SAVEPOINT previo;
ALTER TABLE pg_temp.evaluaciones
 ADD COLUMN anio_escolar integer, ADD COLUMN periodo_id uuid, ADD COLUMN instrumento_id uuid,
 ADD COLUMN prosodia jsonb, ADD COLUMN solicitud jsonb, ADD COLUMN marcas integer[],
 ADD COLUMN modalidad_audio text NOT NULL DEFAULT 'historica'
 CHECK(modalidad_audio IN ('historica','con_audio','sin_audio'));
-- El ensayo bloquea el acceso heredado hasta validar cada asignación.
ALTER TABLE pg_temp.usuarios_establecimientos
 ADD COLUMN estado text NOT NULL DEFAULT 'revocado' CHECK(estado IN ('activo','revocado')),
 ADD COLUMN gestion_delegada boolean NOT NULL DEFAULT false CHECK(NOT gestion_delegada OR rol='coordinador'),
 ADD COLUMN informes_autorizados boolean NOT NULL DEFAULT false CHECK(NOT informes_autorizados OR rol='evaluador');
DO $$
BEGIN
 IF (SELECT count(*) FROM pg_temp.evaluaciones e JOIN pg_temp.previas p USING(id)
     WHERE to_jsonb(e) @> p.fila AND modalidad_audio='historica' AND prosodia IS NULL AND marcas IS NULL)<>4
 THEN RAISE EXCEPTION 'Cambió el historial'; END IF;
 IF (SELECT count(*) FROM pg_temp.usuarios_establecimientos u JOIN pg_temp.miembros m USING(usuario_id)
     WHERE to_jsonb(u) @> m.fila AND estado='revocado' AND NOT gestion_delegada AND NOT informes_autorizados)<>4
 THEN RAISE EXCEPTION 'Acceso heredado sin revisar'; END IF;
 BEGIN
  UPDATE pg_temp.usuarios_establecimientos SET gestion_delegada=true WHERE rol='docente';
  RAISE EXCEPTION 'Delegación incorrecta';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
  UPDATE pg_temp.usuarios_establecimientos SET informes_autorizados=true WHERE rol='coordinador';
  RAISE EXCEPTION 'Informes incorrectos';
 EXCEPTION WHEN check_violation THEN NULL; END;
 UPDATE pg_temp.usuarios_establecimientos SET gestion_delegada=true WHERE rol='coordinador';
 UPDATE pg_temp.usuarios_establecimientos SET informes_autorizados=true WHERE rol='evaluador';
 INSERT INTO pg_temp.evaluaciones(id,establecimiento_id,curso_id,estudiante_id,anio_escolar,modalidad_audio,marcas)
 VALUES(gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),2027,'sin_audio',ARRAY[4]);
END $$;
ROLLBACK TO previo;
DO $$
BEGIN
 IF (SELECT count(*) FROM pg_temp.evaluaciones)<>4 OR
 EXISTS(SELECT fila FROM pg_temp.previas EXCEPT SELECT to_jsonb(e) FROM pg_temp.evaluaciones e)
 OR EXISTS(SELECT fila FROM pg_temp.miembros EXCEPT SELECT to_jsonb(u) FROM pg_temp.usuarios_establecimientos u)
 THEN RAISE EXCEPTION 'Reversión incompleta'; END IF;
END $$;
ROLLBACK;
\echo U: transición temporal y reversión aprobadas
