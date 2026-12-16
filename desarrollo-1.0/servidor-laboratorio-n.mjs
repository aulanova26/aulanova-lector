// SOLO laboratorio: HTTP loopback sobre PostgreSQL sintético, no Auth real, no servidor de producción.
import {createServer} from 'node:http';
import {randomBytes} from 'node:crypto';
import {spawnSync} from 'node:child_process';
import {readFile} from 'node:fs/promises';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {resolve} from 'node:path';
import {crearStorageP} from './audio-laboratorio-p.mjs';
const idRe=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const isId=x=>typeof x==='string'&&idRe.test(x);
const common=['id','estudiante','instrumento','fecha','ultima','marcas','segundos','calidad','prosodia','observaciones'];
const obj=(a)=>a&&typeof a==='object'&&!Array.isArray(a);
const views={institucional:'public.evaluaciones_institucionales_vigentes',profesional:'public.evaluaciones_profesionales_vigentes'};
const fields='id uuid,estudiante uuid,instrumento uuid,fecha date,ultima integer,marcas integer[],segundos numeric,calidad text,prosodia jsonb,observaciones text';
const calls={
 institucional:"SELECT privado.guardar_institucional_i(r.id,r.colegio,r.curso,r.estudiante,r.periodo,r.instrumento,r.fecha,r.ultima,r.marcas,r.segundos,r.calidad,r.prosodia,r.observaciones) AS guardado FROM jsonb_to_record(:'sol'::jsonb) AS r("+fields+",colegio uuid,curso uuid,periodo uuid)",
 profesional:"SELECT privado.guardar_profesional_h(r.id,r.estudiante,r.instrumento,r.fecha,r.ultima,r.marcas,r.segundos,r.calidad,r.prosodia,r.observaciones) AS guardado FROM jsonb_to_record(:'sol'::jsonb) AS r("+fields+")"
};
const rectFields='revision integer,motivo text,ultima integer,marcas integer[],segundos numeric,calidad text,prosodia jsonb,observaciones text';
const rectKeys=['revision','motivo','ultima','marcas','segundos','calidad','prosodia','observaciones'];
const rectCalls={institucional:'privado.rectificar_institucional_i',profesional:'privado.rectificar_profesional_h'};
const staticFiles={'/audio-captura.mjs':'audio-captura.mjs','/captura-wav-q.mjs':'captura-wav-q.mjs','/':'evaluacion-piloto-n.html','/persistencia-evaluacion.mjs':'persistencia-evaluacion.mjs','/evaluacion.mjs':'evaluacion.mjs','/audio-cliente-p.mjs':'audio-cliente-p.mjs'};
const fail=(code,msg,status)=>Object.assign(Error(msg),{code,status});
function reply(res,status,data){res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});res.end(JSON.stringify(data))}
function checkContainer(name){
 if(!/^lectovia-lab-\d+-\d+$/.test(name??''))throw Error('Solo contenedor sintético del runner');
 const p=spawnSync('docker',['inspect','--format','{{.HostConfig.NetworkMode}}|{{index .Config.Labels "lectovia.lab"}}',name],{encoding:'utf8',timeout:10000});
 if(p.status!==0||p.stdout.trim()!=='none|synthetic')throw Error('Contenedor no aislado o sin etiqueta de laboratorio');
}
function query(name,identity,sql,vars={}){
 const args=['exec','-i',name,'psql','-X','-qAt','-v','ON_ERROR_STOP=1','-v','VERBOSITY=verbose','-U','postgres','-d','postgres'];
 for(const [k,v] of Object.entries({...(identity?{uid:identity.uid,jwt:identity.jwt}:{}),...vars}))args.push('-v',k+'='+v);
 const prefix=identity?"BEGIN;\nSET LOCAL ROLE authenticated;\nSELECT set_config('lectovia.test_uid', :'uid', true) AS uid, set_config('lectovia.test_jwt', :'jwt', true) AS jwt\n\\gset\n":"BEGIN;\n";
 const p=spawnSync('docker',args,{input:prefix+sql+'\nCOMMIT;\n',encoding:'utf8',timeout:15000,maxBuffer:1024*1024});
 if(p.status!==0){
  const state=p.stderr?.match(/ERROR:\s+([0-9A-Z]{5}):/)?.[1];
  if(state==='42501')throw fail('PERMISO','Operación no autorizada.',403);
  if(['22023','22P02','22007','22003','23502','23514','23505','23503'].includes(state))throw fail('VALIDACION','Solicitud inválida o distinta de la reserva original.',422);
  if(state==='40001')throw fail('CONFLICTO','La versión cambió. Consulta las revisiones antes de guardar.',409);
  throw fail('SERVIDOR','No se pudo confirmar la operación.',503);
 }
 const out=p.stdout.trim();if(!out)throw fail('NO_VISIBLE','Evaluación no disponible.',404);
 try{return JSON.parse(out)}catch{throw fail('SERVIDOR','Respuesta no verificable.',503)}
}
async function body(req){
 const ct=req.headers['content-type']??'';if(!ct.startsWith('application/json'))throw fail('VALIDACION','Formato inválido.',415);
 let data='';for await(const x of req){data+=x.toString();if(Buffer.byteLength(data)>16384)throw fail('VALIDACION','Solicitud demasiado grande.',413)}
 try{return JSON.parse(data)}catch{throw fail('VALIDACION','JSON inválido.',400)}
}
export async function abrirLaboratorio(name,{port=0}={}){
 checkContainer(name);
 const identities=new Map();
 const personas=[3,2,1].map(n=>{
  const token=randomBytes(32).toString('hex'),uid='10000000-0000-0000-0000-00000000000'+n;
  const jwt=JSON.stringify({session_id:'d9000000-0000-0000-0000-00000000000'+n,aal:n===3?'aal1':'aal2'});
  identities.set(token,{uid,jwt});
  return {n,token,etiqueta:n===3?'Docente y profesional ficticio A':n===2?'Administrador ficticio B':'Administrador ficticio A'};
 });
 const fixtures={institucional:{colegio:'00000000-0000-0000-0000-000000000001',curso:'20000000-0000-0000-0000-000000000001',estudiante:'30000000-0000-0000-0000-000000000001',periodo:'50000000-0000-0000-0000-000000000001'},profesional:{estudiante:'d2000000-0000-0000-0000-000000000001'},instrumento:'d3000000-0000-0000-0000-000000000001',fecha:'2027-03-15'};
 const audio=crearStorageP({query:(identity,sql,vars)=>query(name,identity,sql,vars),worker:(sql,vars)=>query(name,null,sql,vars),fail,reply});
 let address;
 const server=createServer(async(req,res)=>{
  try{
   if(req.headers.host!==new URL(address).host||req.headers.origin&&req.headers.origin!==address)throw fail('ORIGEN','Origen no autorizado.',403);
   const path=req.url;
   if(req.method==='GET'&&Object.hasOwn(staticFiles,path)){const f=staticFiles[path];const data=await readFile(new URL('./'+f,import.meta.url));res.writeHead(200,{'Content-Type':f.endsWith('html')?'text/html; charset=utf-8':'text/javascript; charset=utf-8','Cache-Control':'no-store','X-Content-Type-Options':'nosniff','Content-Security-Policy':"default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; connect-src 'self'; media-src blob:; base-uri 'none'; frame-ancestors 'none'"});res.end(data);return}
   if(req.method==='GET'&&path==='/api/piloto'){reply(res,200,{personas,fixtures});return}
   const identity=identities.get((req.headers.authorization??'').replace(/^Bearer /,''));
   if(!identity)throw fail('SESION','Sesión de laboratorio requerida.',401);
   if(await audio.handle(req,res,identity,path))return;
   if(req.method==='GET'&&path==='/api/contexto'){
    const sql="SELECT jsonb_build_object('contextos',privado.contextos_j(),'instrumento',(SELECT jsonb_build_object('id',id,'titulo',titulo,'texto',texto,'nivel',nivel,'version',version) FROM public.instrumentos_lectores WHERE id=:'instrumento'::uuid AND publicado));";
    reply(res,200,query(name,identity,sql,{instrumento:fixtures.instrumento}));return;
   }
   const h=/^\/api\/(historial|informe)\/(institucional|profesional)\/([0-9a-f-]+)(?:\/([0-9a-f-]+))?$/.exec(path);
   if(req.method==='GET'&&h&&isId(h[3])){
    const i=h[2]==='institucional';
    if(i?!isId(h[4]):h[4]!==undefined)throw fail('VALIDACION','Contexto inválido.',422);
    const sql="SELECT privado.historial_"+(i?"i_o(:'colegio'::uuid,":"p_o(")+":'estudiante'::uuid,"+(h[1]==='informe'?'true':'false')+");";
    reply(res,200,query(name,identity,sql,{estudiante:h[3],...(i?{colegio:h[4]}:{})}));return;
   }
   const rev=/^\/api\/evaluaciones\/(institucional|profesional)\/([0-9a-f-]+)\/(rectificaciones|revisiones)$/.exec(path);
   if(rev&&isId(rev[2])){
    const ambito=rev[1],view=views[ambito],identifier=rev[2];
    if(req.method==='GET'&&rev[3]==='revisiones'){
     reply(res,200,query(name,identity,"SELECT privado.revisiones_"+(ambito==='institucional'?'i':'p')+"_o(:'id'::uuid);",{id:identifier}));return;
    }
    if(req.method==='POST'&&rev[3]==='rectificaciones'){
     const d=await body(req);
     if(!obj(d)||Object.keys(d).length!==rectKeys.length||rectKeys.some(k=>!Object.hasOwn(d,k))||!Number.isSafeInteger(d.revision)||d.revision<0||typeof d.motivo!=='string'||!Array.isArray(d.marcas)||d.marcas.some(x=>!Number.isSafeInteger(x))||!Number.isSafeInteger(d.ultima)||!Number.isFinite(d.segundos)||typeof d.calidad!=='string'||typeof d.observaciones!=='string'||(d.prosodia!==null&&!obj(d.prosodia)))throw fail('VALIDACION','Campos inválidos.',422);
     const sql="SELECT "+rectCalls[ambito]+"(:'id'::uuid,r.revision,r.motivo,r.ultima,r.marcas,r.segundos,r.calidad,r.prosodia,r.observaciones) AS revision FROM jsonb_to_record(:'sol'::jsonb) AS r("+rectFields+")\n\\gset\nSELECT to_jsonb(v) FROM "+view+" v WHERE id=:'id'::uuid AND revision=:'revision'::integer;";
     reply(res,200,query(name,identity,sql,{id:identifier,sol:JSON.stringify(d)}));return;
    }
    throw fail('RUTA','Ruta no disponible.',404);
   }
   const m=/^\/api\/evaluaciones\/(institucional|profesional)(?:\/([0-9a-f-]+))?$/i.exec(path);
   if(!m||!Object.hasOwn(views,m[1]))throw fail('RUTA','Ruta no disponible.',404);
   const ambito=m[1],view=views[ambito];
   if(req.method==='POST'&&!m[2]){
    const d=await body(req),keys=ambito==='institucional'?[...common,'colegio','curso','periodo']:common;
    if(!obj(d)||Object.keys(d).length!==keys.length||keys.some(k=>!Object.hasOwn(d,k))||!isId(d.id)||!isId(d.estudiante)||!isId(d.instrumento)||!Array.isArray(d.marcas)||d.marcas.some(x=>!Number.isSafeInteger(x))||!Number.isSafeInteger(d.ultima)||!Number.isFinite(d.segundos)||typeof d.observaciones!=='string'||typeof d.fecha!=='string'||typeof d.calidad!=='string'||(d.prosodia!==null&&!obj(d.prosodia))||ambito==='institucional'&&['colegio','curso','periodo'].some(k=>!isId(d[k])))throw fail('VALIDACION','Campos inválidos.',422);
    const result=query(name,identity,calls[ambito]+"\n\\gset\nSELECT to_jsonb(v) FROM "+view+" v WHERE id=:'guardado'::uuid;",{sol:JSON.stringify(d)});
    reply(res,200,result);return;
   }
   if(req.method==='GET'&&m[2]&&idRe.test(m[2])){reply(res,200,query(name,identity,"SELECT to_jsonb(v) FROM "+view+" v WHERE id=:'id'::uuid;",{id:m[2]}));return}
   throw fail('RUTA','Ruta no disponible.',404);
  }catch(e){if(!res.headersSent)reply(res,e.status??503,{codigo:e.code??'SERVIDOR',mensaje:e.status?e.message:'No se pudo confirmar la operación.'});else res.end()}
 });
 await new Promise((ok,err)=>{server.once('error',err);server.listen(port,'127.0.0.1',ok)});
 address='http://127.0.0.1:'+server.address().port;
 return {address,audioExiste:(ambito,id)=>audio.existe(ambito,id),close:()=>new Promise((ok,err)=>server.close(e=>{try{audio.cerrar()}catch(ex){err(ex);return}e?err(e):ok()}))};
}
if(process.argv[1]&&pathToFileURL(resolve(process.argv[1])).href===import.meta.url){
 const lab=await abrirLaboratorio(process.argv[2],{port:8787});
 console.log('Piloto ficticio local: '+lab.address+' (Ctrl+C para cerrar)');
 for(const sig of ['SIGINT','SIGTERM'])process.once(sig,async()=>{await lab.close();process.exit(0)});
}
