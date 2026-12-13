# Lectovía Admin — prototipo local 0.1

Abrir admin-prototipo.html en un navegador. Archivo autónomo, sin llamadas de red, dependencias ni credenciales. Los datos se reinician al recargar. Fecha de simulación inicial 15 de marzo de 2027. Se incluyen tres colegios ficticios y sus licencias; las acciones afectan solo memoria de sesión. Crear colegios, editar borradores, activar/suspender/cerrar, ajustar matrícula, asignar roles ficticios, filtrar y revisar eventos. No registra cuentas reales ni impone seguridad o cupos del servidor.

El HTML incorpora copias del núcleo administracion.mjs y panel-dominio.mjs para permitir apertura local sin servidor. Si cambian los módulos, regenerar el HTML. Pruebas: node desarrollo-1.0/panel-dominio.test.mjs. Pendientes: pruebas reales de navegador y accesibilidad, persistencia, Auth/MFA, endpoints, autorización, concurrencia y auditoría en Supabase. No publicar en main ni en la demo.
