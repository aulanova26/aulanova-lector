// Prueba manual contra un proyecto Supabase aislado, con un usuario ficticio.
import {sesionS} from '../etapa-s/supabase-s.mjs';
import {controlAcceso} from './control-acceso.mjs';

async function main() {
  const {LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_REF:ref,
    LECTOVIA_PRUEBAS_CLAVE:clavePublicable,LECTOVIA_PRUEBAS_EMAIL:email,
    LECTOVIA_PRUEBAS_PASSWORD:password,LECTOVIA_PRUEBAS_PERFIL:esperado}=process.env;
  if(!/^[a-z0-9]{20}$/.test(ref??'')||url!==`https://${ref}.supabase.co`||
     !/^sb_publishable_[\w-]+$/.test(clavePublicable??'')||
     !/^[^@\s]+@[^@\s]+\.invalid$/.test(email??'')||!password||
     !['docente','evaluador','coordinador','administrador_mfa','profesional','central_mfa','sin_perfil'].includes(esperado))
    throw Error('Configuración de prueba incompleta o no ficticia.');
  const p=controlAcceso({crearSesion:()=>sesionS({url,clavePublicable})});
  try{
    const estado=await p.entrar(email,password);
    const d=estado.disponibles, m=estado.pendientes;
    const ok=esperado==='sin_perfil'?estado.fase==='sin_perfil':
      esperado==='profesional'?d.some(x=>x.tipo==='profesional'):
      esperado==='central_mfa'?m.some(x=>x.tipo==='central'):
      esperado==='administrador_mfa'?m.some(x=>x.tipo==='institucional'&&x.rol==='administrador'):
      d.some(x=>x.tipo==='institucional'&&x.rol===esperado);
    if(!ok)throw Error('No coincide el perfil esperado.');
    // No se muestran identificadores, correos, tokens ni credenciales.
    console.log('Autenticación y contexto esperado: APROBADO');
    if(d.length){
      p.seleccionar(d[0]);
      await p.actualizar();
      if(p.estado().seleccionado!==null||p.estado().fase!=='disponible')throw Error('Actualización incorrecta.');
      console.log('Actualización de contexto: APROBADA');
    }
  }finally{
    const s=await p.cerrar();
    if(s.fase!=='cerrado')throw Error('Cierre remoto no confirmado.');
  }
  console.log('Cierre de sesión: APROBADO');
}
main().catch(()=>{console.error('Validación no aprobada; revisar configuración, cuenta y permisos de laboratorio.'); process.exitCode=1});
