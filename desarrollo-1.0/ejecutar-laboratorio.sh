#!/usr/bin/env bash
# Laboratorio PostgreSQL desechable. Nunca conecta a Supabase remoto.
set -euo pipefail
cd "$(dirname "$0")"
command -v docker >/dev/null || { echo 'Docker requerido'; exit 1; }
name="lectovia-lab-$$-${RANDOM}"
docker run --detach --name "$name" --network none --env POSTGRES_HOST_AUTH_METHOD=trust postgres:17 >/dev/null
trap 'docker rm -f -v "$name" >/dev/null 2>&1 || true' EXIT
for i in $(seq 1 60); do
  if docker exec "$name" pg_isready -U postgres >/dev/null 2>&1 &&
     docker exec "$name" psql -X -U postgres -d postgres -Atc 'select 1' >/dev/null 2>&1; then break; fi
  sleep 1
done
run_sql() { docker exec -i "$name" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < "$1"; }
for file in fixture-laboratorio.sql propuesta-esquema-A.sql pruebas-catalogo-A.sql propuesta-esquema-B.sql pruebas-integracion-laboratorio.sql propuesta-esquema-C.sql pruebas-institucion-postgresql.sql fixture-escritura.sql propuesta-esquema-D.sql pruebas-escritura-postgresql.sql propuesta-esquema-E.sql pruebas-informes-postgresql.sql semilla-banco-2027.sql pruebas-banco-postgresql.sql propuesta-esquema-F.sql pruebas-profesional-postgresql.sql fixture-alcance.sql propuesta-esquema-G.sql pruebas-alcance-postgresql.sql propuesta-esquema-H.sql pruebas-persistencia-profesional.sql fixture-persistencia-institucional.sql propuesta-esquema-I.sql pruebas-persistencia-institucional.sql fixture-auth.sql propuesta-esquema-J.sql pruebas-sesion-postgresql.sql fixture-storage.sql propuesta-esquema-K.sql pruebas-audio-postgresql.sql propuesta-esquema-L.sql pruebas-ciclo-audio-postgresql.sql; do
  echo "Ejecutando $file"
  run_sql "$file"
done
echo 'Laboratorio sintético completado. No certifica Supabase ni Storage.'
