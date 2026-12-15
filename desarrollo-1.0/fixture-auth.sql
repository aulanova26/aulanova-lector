-- Simulación de metadatos Auth, no almacena credenciales ni es un servidor de autenticación.
CREATE TABLE auth.users(id uuid PRIMARY KEY,email_confirmed_at timestamptz,banned_until timestamptz,deleted_at timestamptz,is_anonymous boolean NOT NULL DEFAULT false);
CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid NOT NULL REFERENCES auth.users(id),aal text,not_after timestamptz);
CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT coalesce(nullif(current_setting('lectovia.test_jwt',true),'')::jsonb,'{}'::jsonb) $$;
REVOKE ALL ON auth.users,auth.sessions FROM PUBLIC,anon,authenticated;
