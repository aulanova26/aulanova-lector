-- Diferencia explícita de la fixture mínima frente al esquema real auditado.
ALTER TABLE public.estudiantes ADD COLUMN activo boolean NOT NULL DEFAULT true;
