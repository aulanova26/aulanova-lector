-- Solo laboratorio aislado lectovia-pruebas. Nunca ejecutar en producción.
-- Crear previamente las ocho cuentas sintéticas mediante Auth; no crea usuarios ni contraseñas.
BEGIN;
DO $seed$
DECLARE colegio_a uuid; colegio_b uuid;
BEGIN
  IF (SELECT count(*) FROM auth.users)<>8 OR (SELECT count(*) FROM auth.users WHERE email IN ('admin.a@lectovia.invalid','coordinador.a@lectovia.invalid','docente.a@lectovia.invalid','evaluador.a@lectovia.invalid','docente.b@lectovia.invalid','profesional@lectovia.invalid','central@lectovia.invalid','sinperfil@lectovia.invalid') AND email_confirmed_at IS NOT NULL AND is_anonymous IS FALSE)<>8 THEN RAISE EXCEPTION 'No se detecta el conjunto exclusivo de ocho cuentas ficticias confirmadas'; END IF;
  IF EXISTS(SELECT 1 FROM public.perfiles) OR EXISTS(SELECT 1 FROM public.establecimientos) OR EXISTS(SELECT 1 FROM public.usuarios_establecimientos) OR EXISTS(SELECT 1 FROM public.cuentas_profesionales) OR EXISTS(SELECT 1 FROM public.cuentas_centrales) THEN RAISE EXCEPTION 'El entorno no está vacío; se cancela sin alterar datos'; END IF;
  INSERT INTO public.perfiles(id,nombre) SELECT u.id,v.nombre FROM auth.users u
  JOIN (VALUES ('admin.a@lectovia.invalid','Administrador ficticio A'),('coordinador.a@lectovia.invalid','Coordinador ficticio A'),('docente.a@lectovia.invalid','Docente ficticio A'),('evaluador.a@lectovia.invalid','Evaluador ficticio A'),('docente.b@lectovia.invalid','Docente ficticio B'),('profesional@lectovia.invalid','Profesional ficticio'),('central@lectovia.invalid','Administrador central ficticio'),('sinperfil@lectovia.invalid','Cuenta sin rol ficticia')) v(email,nombre) ON u.email=v.email;
  INSERT INTO public.establecimientos(nombre,activo) VALUES ('COLEGIO FICTICIO A - LABORATORIO',true) RETURNING id INTO colegio_a;
  INSERT INTO public.establecimientos(nombre,activo) VALUES ('COLEGIO FICTICIO B - LABORATORIO',true) RETURNING id INTO colegio_b;
  INSERT INTO public.usuarios_establecimientos(usuario_id,establecimiento_id,rol,estado)
  SELECT u.id,CASE WHEN v.colegio='A' THEN colegio_a ELSE colegio_b END,v.rol,'activo'
  FROM auth.users u JOIN (VALUES ('admin.a@lectovia.invalid','A','administrador'),('coordinador.a@lectovia.invalid','A','coordinador'),('docente.a@lectovia.invalid','A','docente'),('evaluador.a@lectovia.invalid','A','evaluador'),('docente.b@lectovia.invalid','B','docente')) v(email,colegio,rol) ON v.email=u.email;
  INSERT INTO public.cuentas_profesionales(usuario_id,estado,cupo) SELECT id,'activo',1 FROM auth.users WHERE email='profesional@lectovia.invalid';
  INSERT INTO public.cuentas_centrales(usuario_id,rol,estado) SELECT id,'administrador','activo' FROM auth.users WHERE email='central@lectovia.invalid';
END $seed$;
COMMIT;
SELECT (SELECT count(*) FROM public.perfiles) AS perfiles, (SELECT count(*) FROM public.establecimientos) AS colegios_ficticios, (SELECT count(*) FROM public.usuarios_establecimientos WHERE estado='activo') AS membresias_activas, (SELECT count(*) FROM public.cuentas_profesionales WHERE estado='activo') AS profesionales, (SELECT count(*) FROM public.cuentas_centrales WHERE estado='activo') AS centrales;
