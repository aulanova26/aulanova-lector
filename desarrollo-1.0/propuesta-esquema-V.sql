-- Laboratorio después de J. No concede permisos sobre tablas ni toma una identidad del cliente.
BEGIN;
CREATE FUNCTION public.lectovia_contextos_v() RETURNS jsonb
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT privado.contextos_j()
$$;
REVOKE ALL ON FUNCTION public.lectovia_contextos_v() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.lectovia_contextos_v() TO authenticated;
COMMIT;
