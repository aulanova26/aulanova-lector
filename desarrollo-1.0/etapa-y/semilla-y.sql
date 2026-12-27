-- Solo datos ficticios, nunca producción. Requiere X e Y.
DO $seed$
DECLARE a uuid;b uuid;ca uuid;cb uuid;ea uuid;ea2 uuid;eb uuid;ma uuid;pr uuid;usr uuid;
BEGIN
 IF (SELECT count(*) FROM auth.users)<>8 OR (SELECT count(*) FROM auth.users WHERE email LIKE '%@lectovia.invalid')<>8 OR
 (SELECT count(*) FROM public.establecimientos WHERE nombre LIKE 'COLEGIO FICTICIO % - LABORATORIO')<>2 OR
 EXISTS(SELECT 1 FROM public.estudiantes) OR EXISTS(SELECT 1 FROM public.estudiantes_profesionales) OR EXISTS(SELECT 1 FROM public.instrumentos_lectores)
 THEN RAISE EXCEPTION 'Semilla solo para laboratorio X/Y vacío'; END IF;
 SELECT id INTO STRICT a FROM public.establecimientos WHERE nombre='COLEGIO FICTICIO A - LABORATORIO';
 SELECT id INTO STRICT b FROM public.establecimientos WHERE nombre='COLEGIO FICTICIO B - LABORATORIO';
 INSERT INTO public.cursos(establecimiento_id,anio,nivel,nombre) VALUES(a,2027,4,'4° A ficticio') RETURNING id INTO ca;
 INSERT INTO public.cursos(establecimiento_id,anio,nivel,nombre) VALUES(b,2027,4,'4° B ficticio') RETURNING id INTO cb;
 INSERT INTO public.estudiantes(establecimiento_id,nombre) VALUES(a,'Estudiante ficticio A-01') RETURNING id INTO ea;
 INSERT INTO public.estudiantes(establecimiento_id,nombre) VALUES(a,'Estudiante ficticio A-02') RETURNING id INTO ea2;
 INSERT INTO public.estudiantes(establecimiento_id,nombre) VALUES(b,'Estudiante ficticio B-01') RETURNING id INTO eb;
 INSERT INTO public.matriculas(establecimiento_id,curso_id,estudiante_id) VALUES(a,ca,ea) RETURNING id INTO ma;
 INSERT INTO public.matriculas(establecimiento_id,curso_id,estudiante_id) VALUES(a,ca,ea2),(b,cb,eb);
 INSERT INTO public.anios_vigentes VALUES(a,2027),(b,2027);
 INSERT INTO public.docentes_cursos(usuario_id,establecimiento_id,curso_id)
 SELECT usuario_id,establecimiento_id,CASE WHEN establecimiento_id=a THEN ca ELSE cb END FROM public.usuarios_establecimientos WHERE rol IN ('docente','coordinador','evaluador');
 INSERT INTO public.asignaciones_pie(usuario_id,establecimiento_id,matricula_id)
 SELECT id,a,ma FROM auth.users WHERE email='evaluador.a@lectovia.invalid';
 INSERT INTO public.periodos_evaluacion(establecimiento_id,anio,codigo,nombre,inicio,fin)
 VALUES(a,2027,'marzo','Marzo de laboratorio','2027-03-01','2027-03-31'),(b,2027,'marzo','Marzo de laboratorio','2027-03-01','2027-03-31');
 INSERT INTO public.licencias_establecimientos(establecimiento_id,inicio,fin,cupos,tarifa_clp,estado)
 VALUES(a,'2027-01-01','2027-12-31',10,0,'activa'),(b,'2027-01-01','2027-12-31',10,0,'activa');
 INSERT INTO public.identidad_establecimientos(establecimiento_id,nombre_visible)
 VALUES(a,'Colegio ficticio A'),(b,'Colegio ficticio B');
 INSERT INTO public.instrumentos_lectores(codigo,version,nivel,titulo,texto,publicado)
 VALUES('LAB-Y-4',1,4,'Un paseo por el huerto','En el huerto crecen tomates y zanahorias. Cada mañana los niños riegan las plantas y observan pequeños insectos. Al llegar la primavera comparten una cosecha con sus familias.',true);
 SELECT id INTO STRICT pr FROM auth.users WHERE email='profesional@lectovia.invalid';
 INSERT INTO public.estudiantes_profesionales(propietario_id,codigo,nombre,nivel_escolar) VALUES(pr,'LAB-P-01','Estudiante profesional ficticio',4);
 SELECT id INTO STRICT usr FROM auth.users WHERE email='admin.a@lectovia.invalid';
 INSERT INTO public.autorizaciones_audio(establecimiento_id,estudiante_id,estado,fecha_decision,registrado_por)
 VALUES(a,ea,'autorizado',now(),usr),(a,ea2,'denegado',now(),usr);
END $seed$;
