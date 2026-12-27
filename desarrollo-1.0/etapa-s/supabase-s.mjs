// Cliente aislado para una sesión. La reserva y la confirmación pertenecen al servidor.
import {createClient} from '@supabase/supabase-js';
const uuid=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/;
function destino(r){
 if(!r||!['institucional','profesional'].includes(r.ambito))throw Error('Modalidad inválida');
 const ids=[r.ambito==='institucional'?r.establecimiento_id:r.propietario_id,r.evaluacion_id,r.id];
 if(!ids.every(x=>typeof x==='string'&&uuid.test(x))||r.formato!=='audio/wav'||r.ruta!==ids.join('/')+'.wav')throw Error('Reserva inválida');
 return ['lectovia-audio-'+r.ambito,r.ruta];
}
export function sesionS({url,clavePublicable,fetch=globalThis.fetch,crearCliente=createClient}){
 if(!/^https:\/\/[a-z0-9]{20}\.supabase\.co$/.test(url)||!/^sb_publishable_[\w-]+$/.test(clavePublicable))throw Error('Configuración inválida');
 const client=crearCliente(url,clavePublicable,{global:{fetch},auth:{persistSession:false,detectSessionInUrl:false,autoRefreshToken:false}});
 let estado='inicio',uid;
 async function verificar(inicial=false){
  const {data,error}=await client.auth.getUser();
  if(error||!uid||data?.user?.id!==uid||estado!==(inicial?'validando':'activo'))throw Error('Sesión no válida');
  return uid;
 }
 async function cerrar(){
  estado='cerrado';uid=null;
  const {error}=await client.auth.signOut({scope:'local'});
  if(error)throw Error('No se pudo confirmar el cierre remoto');
 }
 async function archivo(reserva,blob,subir){
  if(estado!=='activo')throw Error('Acceso denegado');
  const r={...reserva},[bucket,path]=destino(r);
  if(r.estado!==(subir?'pendiente':'confirmado')||!Number.isInteger(r.bytes)||r.bytes<46||r.bytes>1920044||r.bytes%2)throw Error('Reserva incompatible');
  if(subir&&(!(blob instanceof Blob)||blob.type!==r.formato||blob.size!==r.bytes))throw Error('Archivo incompatible');
  await verificar();
  if(r.ambito==='profesional'&&r.propietario_id!==uid)throw Error('Acceso denegado');
  const storage=client.storage.from(bucket);
  const {data,error}=subir?await storage.upload(path,blob,{contentType:r.formato,cacheControl:'0',upsert:false}):await storage.download(path,{},{cache:'no-store'});
  if(error||estado!=='activo')throw Error('Operación de audio no confirmada');
  if(subir){
   if(data?.path!==path)throw Error('Ruta inesperada');
   return {id:r.id,requiereConfirmacion:true};
  }
  if(!(data instanceof Blob)||data.size!==r.bytes||data.type!==r.formato)throw Error('Descarga incompatible');
  return data;
 }
 return Object.freeze({
  async entrar(email,password){
   if(estado!=='inicio')throw Error('Crea otra sesión');
   estado='validando';
   try{
    const {data,error}=await client.auth.signInWithPassword({email,password});
    if(error||!data.session||!uuid.test(data.user?.id)||estado!=='validando')throw Error();
    uid=data.user.id;
    await verificar(true);estado="activo";return uid;
   }catch{await cerrar().catch(()=>{});throw Error('No se pudo iniciar sesión')}
  },
  async accesos(){
   if(estado!=='activo')throw Error('Sesión no válida');
   await verificar();
   const {data:c,error}=await client.rpc('lectovia_contextos_v',{});
   if(error||estado!=='activo'||c?.usuario_id!==uid||!Array.isArray(c.instituciones)||
      typeof c.profesional!=='boolean'||typeof c.central_requiere_mfa!=='boolean'||
      (c.central!==null&&(!['administrador','soporte','finanzas','desarrollo'].includes(c.central)||c.central_requiere_mfa)))
     throw Error('Accesos no verificables');
   const disponibles=[],pendientes=[];
   for(const i of c.instituciones){
    if(!uuid.test(i?.establecimiento_id)||!['administrador','coordinador','docente','evaluador'].includes(i.rol)||
       typeof i.requiere_mfa!=='boolean')throw Error('Perfil no verificable');
    const perfil=Object.freeze({tipo:'institucional',colegio:i.establecimiento_id,rol:i.rol});
    (i.requiere_mfa?pendientes:disponibles).push(perfil);
   }
   if(c.profesional)disponibles.push(Object.freeze({tipo:'profesional'}));
   if(c.central)disponibles.push(Object.freeze({tipo:'central',rol:c.central}));
   if(c.central_requiere_mfa)pendientes.push(Object.freeze({tipo:'central'}));
   return Object.freeze({disponibles:Object.freeze(disponibles),pendientes:Object.freeze(pendientes)});
  },
  async reservar(ambito,evaluacion,blob){
   if(estado!=='activo'||!['institucional','profesional'].includes(ambito)||!uuid.test(evaluacion)||
     !(blob instanceof Blob)||blob.type!=='audio/wav'||blob.size<46||blob.size>1920044||blob.size%2)
    throw Error('Solicitud de reserva inválida');
   await verificar();
   const {data:r,error}=await client.rpc('lectovia_reservar_audio_t',{
    p_ambito:ambito,p_evaluacion:evaluacion,p_bytes:blob.size
   });
   if(error||estado!=='activo'||r?.ambito!==ambito||r.evaluacion_id!==evaluacion||
      !['pendiente','confirmado'].includes(r.estado)||r.bytes!==blob.size||
      (ambito==='profesional'&&r.propietario_id!==uid))throw Error('Reserva no confirmada');
   destino(r);
   return Object.freeze({...r});
  },
  cerrar,subir:(r,b)=>archivo(r,b,true),descargar:r=>archivo(r,null,false)
 });
}
