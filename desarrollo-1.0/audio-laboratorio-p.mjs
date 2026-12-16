// P: archivo WAV binario real de prueba, en directorio privado efímero. Emula Storage; no es el servicio Supabase.
import {mkdtempSync,readFileSync,writeFileSync,existsSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
const sha=b=>createHash('sha256').update(b).digest('hex');
const validId=x=>typeof x==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(x);
const settings={
 institucional:{s:'i',table:'public.audio_institucional_k',view:'public.evaluaciones_institucionales_vigentes',bucket:'lectovia-audio-institucional'},
 profesional:{s:'p',table:'public.audio_profesional_k',view:'public.evaluaciones_profesionales_vigentes',bucket:'lectovia-audio-profesional'}
};
const MAX=44+16000*2*60;
export function validarWavP(b){
 if(!Buffer.isBuffer(b)||b.length<46||b.length>MAX||b.toString('latin1',0,4)!=='RIFF'||b.readUInt32LE(4)!==b.length-8||b.toString('latin1',8,16)!=='WAVEfmt '||b.readUInt32LE(16)!==16||b.readUInt16LE(20)!==1||b.readUInt16LE(22)!==1||b.readUInt32LE(24)!==16000||b.readUInt32LE(28)!==32000||b.readUInt16LE(32)!==2||b.readUInt16LE(34)!==16||b.toString('latin1',36,40)!=='data'||b.readUInt32LE(40)!==b.length-44||(b.length-44)%2!==0)return false;
 return true;
}
export function crearStorageP({query,worker,fail,reply}){
 const dir=mkdtempSync(join(tmpdir(),'lectovia-audio-fixture-'));
 const file=(x,id)=>{if(!validId(id))throw fail('VALIDACION','Identificador inválido.',422);return join(dir,x.s+'-'+id.toLowerCase()+'.wav')};
 function estado(x,identity,ev){return query(identity,"SELECT jsonb_build_object('evaluacion_id',v.id,'puede_subir',privado.preparar_audio_"+x.s+"_p(v.id),'audio',(SELECT jsonb_build_object('id',a.id,'estado',a.estado,'formato',a.formato,'bytes',a.bytes) FROM "+x.table+" a WHERE evaluacion_id=v.id AND estado IN ('pendiente','confirmado'))) FROM "+x.view+" v WHERE id=:'ev'::uuid;",{ev})}
 function visible(x,identity,ev){return query(identity,"SELECT jsonb_build_object('id',a.id,'evaluacion_id',a.evaluacion_id,'bytes',a.bytes,'hash',o.metadata->>'sha256','formato',a.formato) FROM "+x.table+" a JOIN storage.objects o ON o.bucket_id=:'bucket' AND o.name=a.ruta WHERE a.evaluacion_id=:'ev'::uuid AND a.estado='confirmado';",{ev,bucket:x.bucket})}
 function leer(x,meta){
  const f=file(x,meta.id);if(!existsSync(f))throw fail('NO_VISIBLE','Archivo no disponible en este laboratorio.',404);
  const b=readFileSync(f);if(!validarWavP(b)||b.length!==meta.bytes||sha(b)!==meta.hash)throw fail('INTEGRIDAD','El archivo no coincide con la grabación confirmada.',409);
  return b;
 }
 async function cargar(req){
  if(req.headers['content-type']!=='audio/wav')throw fail('FORMATO','El piloto admite WAV PCM mono a 16 kHz.',415);
  const chunks=[];let n=0;
  for await(const c of req){n+=c.length;if(n>MAX)throw fail('VALIDACION','Audio demasiado grande.',413);chunks.push(c)}
  const b=Buffer.concat(chunks);if(!validarWavP(b))throw fail('FORMATO','Contenido WAV inválido.',422);return b;
 }
 function subir(x,identity,ev,b){
  const meta=query(identity,"SELECT privado.reservar_audio_"+x.s+"_l(:'ev'::uuid,'audio/wav',:'bytes'::bigint) AS reserva\n\\gset\nSELECT to_jsonb(a) FROM "+x.table+" a WHERE id=:'reserva'::uuid;",{ev,bytes:String(b.length)});
  const f=file(x,meta.id),hash=sha(b);
  if(meta.estado==='confirmado'){
   const m=visible(x,identity,ev);if(sha(leer(x,m))!==hash)throw fail('CONFLICTO','No se puede reemplazar una grabación confirmada.',409);
   return {...m,estado:'confirmado'};
  }
  if(meta.estado!=='pendiente')throw fail('CONFLICTO','Reserva no disponible.',409);
  if(existsSync(f)){if(sha(readFileSync(f))!==hash)throw fail('CONFLICTO','La reserva contiene otro audio.',409)}
  else writeFileSync(f,b,{flag:'wx',mode:0o600});
  // Catálogo simulado solo: verificar si un intento anterior dejó metadatos sin confirmar.
  const existing=worker("SELECT coalesce((SELECT metadata FROM storage.objects WHERE bucket_id=:'bucket' AND name=:'ruta'),'null'::jsonb);",{bucket:x.bucket,ruta:meta.ruta});
  if(existing===null){
   query(identity,"INSERT INTO storage.objects(bucket_id,name,metadata) VALUES (:'bucket',:'ruta',jsonb_build_object('size',:'bytes'::bigint,'mimetype','audio/wav','sha256',:'hash')); SELECT jsonb_build_object('ok',true);",{bucket:x.bucket,ruta:meta.ruta,bytes:String(b.length),hash});
  }else if(existing.sha256!==hash||existing.size!==b.length||existing.mimetype!=='audio/wav')throw fail('CONFLICTO','Metadatos de reserva no coinciden.',409);
  const verified=readFileSync(f);
  if(!validarWavP(verified)||sha(verified)!==hash)throw fail('INTEGRIDAD','Verificación de archivo fallida.',409);
  // El usuario no puede ejecutar confirmación. Se revalida consentimiento dentro de L.
  worker("SELECT to_jsonb(privado.confirmar_audio_"+x.s+"_l(:'id'::uuid,'audio/wav',:'bytes'::bigint));",{id:meta.id,bytes:String(verified.length)});
  const m=visible(x,identity,ev);leer(x,m);return {...m,estado:'confirmado'};
 }
 function eliminar(x,identity,id){
  query(identity,"SELECT to_jsonb(privado.solicitar_borrado_audio_"+x.s+"_l(:'id'::uuid));",{id});
  const meta=worker("SELECT to_jsonb(a) FROM "+x.table+" a WHERE id=:'id'::uuid AND estado IN ('eliminacion_pendiente','eliminado');",{id});
  const f=file(x,meta.id);rmSync(f,{force:true});if(existsSync(f))throw fail('SERVIDOR','Archivo aún no eliminado.',503);
  // DELETE exclusivamente sobre el catálogo de fixture. Producción deberá usar la API de Storage.
  worker("DELETE FROM storage.objects WHERE bucket_id=:'bucket' AND name=:'ruta'; SELECT to_jsonb(privado.cerrar_borrado_audio_"+x.s+"_l(:'id'::uuid));",{id,bucket:x.bucket,ruta:meta.ruta});
  return {id,estado:'eliminado'};
 }
 return {
  async handle(req,res,identity,path){
   const m=/^\/api\/audio\/(institucional|profesional)\/([0-9a-f-]+)(?:\/(estado|borrar))?$/.exec(path);
   if(!m||!validId(m[2]))return false;
   const x=settings[m[1]],id=m[2].toLowerCase();
   if(req.method==='GET'&&m[3]==='estado'){const d=estado(x,identity,id);if(d.audio)d.audio.archivo_disponible=d.audio.estado==='confirmado'&&existsSync(file(x,d.audio.id));reply(res,200,d);return true}
   if(req.method==='POST'&&!m[3]){const b=await cargar(req);reply(res,200,subir(x,identity,id,b));return true}
   if(req.method==='GET'&&!m[3]){const meta=visible(x,identity,id),b=leer(x,meta);res.writeHead(200,{'Content-Type':'audio/wav','Content-Length':b.length,'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});res.end(b);return true}
   if(req.method==='DELETE'&&m[3]==='borrar'){reply(res,200,eliminar(x,identity,id));return true}
   return false;
  },
  existe(ambito,id){return existsSync(file(settings[ambito],id))},
  cerrar(){rmSync(dir,{recursive:true,force:true})}
 };
}
