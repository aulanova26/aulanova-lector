-- M: huella de filas y secuencias del fixture, no guarda datos sensibles.
\pset tuples_only on
\pset format unaligned
\pset footer off
SET timezone='UTC';
SELECT format('SELECT %L || ''|'' || count(*) || ''|'' || encode(sha256(convert_to(coalesce(string_agg(h, '''' ORDER BY h), ''''), ''UTF8'')), ''hex'') FROM (SELECT encode(sha256(convert_to(to_jsonb(t)::text, ''UTF8'')), ''hex'') AS h FROM %I.%I t) q;', n.nspname||'.'||c.relname,n.nspname,c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('public','privado','auth','storage') AND c.relkind IN ('r','p')
ORDER BY n.nspname,c.relname
\gexec
SELECT format('SELECT %L || ''|'' || last_value || ''|'' || is_called FROM %I.%I;',n.nspname||'.'||c.relname,n.nspname,c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('public','privado','auth','storage') AND c.relkind='S'
ORDER BY n.nspname,c.relname
\gexec
SELECT rolname||'|'||rolsuper||'|'||rolinherit||'|'||rolcreaterole||'|'||rolcreatedb||'|'||rolcanlogin||'|'||rolreplication||'|'||rolbypassrls
FROM pg_roles WHERE rolname IN ('anon','authenticated') ORDER BY rolname;
