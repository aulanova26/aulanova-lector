#!/usr/bin/env bash
# Laboratorio PostgreSQL desechable. Nunca conecta a Supabase remoto.
set -euo pipefail
cd "$(dirname "$0")"
node --test audio-binario-p.test.mjs captura-wav-q.test.mjs
command -v docker >/dev/null || { echo 'Docker requerido'; exit 1; }
name="lectovia-lab-$$-${RANDOM}"
recovery="lectovia-recuperacion-$$-$RANDOM"
umask 077
backup_dir="$(mktemp -d)"
cleanup() {
  docker rm -f -v "$name" "$recovery" >/dev/null 2>&1 || true
  rm -rf -- "$backup_dir"
}
trap cleanup EXIT
docker run --detach --name "$name" --label lectovia.lab=synthetic --network none --env POSTGRES_HOST_AUTH_METHOD=trust postgres:17 >/dev/null
for i in $(seq 1 60); do
  if docker exec "$name" pg_isready -U postgres >/dev/null 2>&1 &&
     docker exec "$name" psql -X -U postgres -d postgres -Atc 'select 1' >/dev/null 2>&1; then break; fi
  sleep 1
done
run_sql() { docker exec -i "$name" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < "$1"; }
for file in fixture-laboratorio.sql propuesta-esquema-A.sql pruebas-catalogo-A.sql propuesta-esquema-B.sql pruebas-integracion-laboratorio.sql propuesta-esquema-C.sql pruebas-institucion-postgresql.sql fixture-escritura.sql propuesta-esquema-D.sql pruebas-escritura-postgresql.sql propuesta-esquema-E.sql pruebas-informes-postgresql.sql semilla-banco-2027.sql pruebas-banco-postgresql.sql propuesta-esquema-F.sql pruebas-profesional-postgresql.sql fixture-alcance.sql propuesta-esquema-G.sql pruebas-alcance-postgresql.sql propuesta-esquema-H.sql pruebas-persistencia-profesional.sql fixture-persistencia-institucional.sql propuesta-esquema-I.sql pruebas-persistencia-institucional.sql fixture-auth.sql propuesta-esquema-J.sql propuesta-esquema-V.sql pruebas-sesion-postgresql.sql fixture-storage.sql propuesta-esquema-K.sql pruebas-audio-postgresql.sql propuesta-esquema-L.sql pruebas-ciclo-audio-postgresql.sql propuesta-esquema-O.sql propuesta-esquema-P.sql propuesta-esquema-T.sql pruebas-reserva-T.sql etapa-u/ensayo.sql; do
  echo "Ejecutando $file"
  run_sql "$file"
done
# Repetir las pruebas de sesión contra la función pública. La prueba revierte sus datos.
sed "s/privado.contextos_j()/public.lectovia_contextos_v()/g" pruebas-sesion-postgresql.sql > "$backup_dir/contextos-v.sql"
run_sql "$backup_dir/contextos-v.sql"
# M: snapshot consistente de datos sintéticos y recuperación en otro contenedor.
# No conecta a redes ni exporta datos de producción, no conserva ni publica el archivo.
echo 'M: preparando instantánea de recuperación'
run_sql semilla-recuperacion-M.sql
docker exec "$name" pg_dump -U postgres -d postgres --format=custom > "$backup_dir/lectovia.dump"
test -s "$backup_dir/lectovia.dump"
# Capturar esquema y huellas en origen para detectar cambios de filas, ACL, RLS y secuencias.
capture() {
  local container="$1" prefix="$2"
  docker exec -i "$container" psql -X -q -v ON_ERROR_STOP=1 -U postgres -d postgres < huella-recuperacion-M.sql > "$backup_dir/$prefix.rows"
  docker exec "$container" pg_dump -U postgres -d postgres --schema-only | sed -E '/^\\(un)?restrict /d' > "$backup_dir/$prefix.schema"
}
capture "$name" origen
docker run --detach --name "$recovery" --network none --env POSTGRES_HOST_AUTH_METHOD=trust postgres:17 >/dev/null
ready=0
for i in $(seq 1 60); do
  if docker exec "$recovery" pg_isready -U postgres >/dev/null 2>&1 &&
     docker exec "$recovery" psql -X -U postgres -d postgres -Atc 'select 1' >/dev/null 2>&1; then ready=1; break; fi
  sleep 1
done
test "$ready" = 1
# pg_dump no contiene roles globales; reconstruir solamente los dos roles NOLOGIN del fixture.
docker exec "$recovery" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c 'CREATE ROLE anon NOLOGIN; CREATE ROLE authenticated NOLOGIN;'
docker exec -i "$recovery" pg_restore -U postgres -d postgres --exit-on-error --single-transaction < "$backup_dir/lectovia.dump"
capture "$recovery" recuperado
cmp -s "$backup_dir/origen.rows" "$backup_dir/recuperado.rows" || { echo 'ERROR M: huellas de datos/roles/secuencias distintas'; exit 1; }
cmp -s "$backup_dir/origen.schema" "$backup_dir/recuperado.schema" || { echo 'ERROR M: esquema, permisos o políticas distintos'; exit 1; }
echo 'M: coincidencia de todas las huellas y del esquema'
# La copia sigue sin red; estos accesos autenticados son exclusivamente fixture.
docker exec -i "$recovery" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < pruebas-recuperacion-M.sql
# Reaplicar una revocación posterior a la copia antes de reabrir cualquier acceso real.
docker exec -i "$recovery" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < revocacion-posterior-M.sql
# N: el cliente y servidor HTTP se comunican con PostgreSQL usando solo el fixture.
if [[ "${1:-}" == "--pilot" ]]; then
  # Autorización ficticia adicional para probar ambas modalidades en --pilot.
  docker exec "$name" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres -c "INSERT INTO public.autorizaciones_audio_profesional(propietario_id,estudiante_id,estado,fecha_decision) VALUES ('10000000-0000-0000-0000-000000000003','d2000000-0000-0000-0000-000000000001','autorizado',now())"
  node servidor-laboratorio-n.mjs "$name"
else
  node persistencia-http-n.test.mjs "$name"
fi
echo 'Laboratorio sintético completado. No certifica Supabase ni copias de archivos Storage.'
