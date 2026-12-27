// Solo para ambiente de laboratorio y cuentas ficticias. No almacenar credenciales.
// Entrada estándar: arreglo JSON de exactamente ocho objetos {email,pass}.
// Variables LECTOVIA_PRUEBAS_REF, LECTOVIA_PRUEBAS_URL, LECTOVIA_PRUEBAS_CLAVE.
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const {LECTOVIA_PRUEBAS_REF:ref,LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_CLAVE:clavePublicable}=process.env;
const cfg={url,clavePublicable};
const names=['admin.a','coordinador.a','docente.a','evaluador.a','docente.b','profesional','central','sinperfil'];
if(!/^[a-z0-9]{20}$/.test(ref??'')||url!==`https://${ref}.supabase.co`||!/^sb_publishable_[\w-]+$/.test(clavePublicable??''))throw Error('Destino de laboratorio inválido');
const accounts=JSON.parse(readFileSync(0,'utf8'));
if(!Array.isArray(accounts)||accounts.length!==8||new Set(accounts.map(a=>a.email)).size!==8||!accounts.every(a=>names.includes(a.email.split('@')[0])&&a.email.endsWith('@lectovia.invalid')&&typeof a.pass==='string'&&a.pass.length>=12))throw Error('Se requieren las ocho cuentas ficticias');
import {sesionS} from '../etapa-s/supabase-s.mjs';
import {controlAcceso} from './control-acceso.mjs';
const roles={'admin.a':'administrador','coordinador.a':'coordinador','docente.a':'docente','evaluador.a':'evaluador','docente.b':'docente'};
const results=[];
for(const a of accounts){
  const short=a.email.split('@')[0];if(process.argv[2]&&process.argv[2]!=='all'&&process.argv[2]!==short)continue;
  let bearer, trace=[],stage='inicio',p,school=null,ok=false,revoked=false;
  const traceFetch=async(input,init)=>{
    const pathname=new URL(typeof input==='string'||input instanceof URL?input:input.url).pathname;
    const h=new Headers(init?.headers??(input instanceof Request?input.headers:undefined));
    if(pathname==='/rest/v1/rpc/lectovia_contextos_v')bearer=h.get('Authorization');
    try{const res=await fetch(input,{...init,signal:AbortSignal.timeout(12000)});trace.push([pathname,res.status]);return res;}
    catch(e){trace.push([pathname,'red']);throw e}
  };
  try{
    p=controlAcceso({crearSesion:()=>sesionS({...cfg,fetch:traceFetch})});
    stage='autenticación y contexto';
    let s=await p.entrar(a.email,a.pass);
    const d=s.disponibles,m=s.pendientes;
    if(short==='admin.a'){assert.equal(s.fase,'mfa_pendiente');assert.equal(d.length,0);assert.equal(m.length,1);assert.equal(m[0].rol,'administrador');school=m[0].colegio}
    else if(short==='central'){assert.equal(s.fase,'mfa_pendiente');assert.deepEqual(d,[]);assert.deepEqual(m,[{tipo:'central'}])}
    else if(short==='profesional'){assert.equal(s.fase,'disponible');assert.deepEqual(d,[{tipo:'profesional'}]);assert.equal(m.length,0)}
    else if(short==='sinperfil'){assert.equal(s.fase,'sin_perfil');assert.deepEqual(d,[]);assert.deepEqual(m,[])}
    else {assert.equal(s.fase,'disponible');assert.equal(d.length,1);assert.equal(m.length,0);assert.equal(d[0].tipo,'institucional');assert.equal(d[0].rol,roles[short]);school=d[0].colegio}
    stage='selección y actualización';assert.throws(()=>p.seleccionar({tipo:'central',rol:'administrador'}));
    if(d.length)p.seleccionar(d[0]);s=await p.actualizar();assert.equal(s.seleccionado,null);assert.notEqual(s.fase,'error');
    stage='cierre de sesión';s=await p.cerrar();assert.equal(s.fase,'cerrado');assert.equal(s.disponibles.length,0);assert.ok(bearer?.startsWith('Bearer '));
    stage='revocación remota';const denied=await fetch(cfg.url+'/rest/v1/rpc/lectovia_contextos_v',{method:'POST',headers:{apikey:cfg.clavePublicable,Authorization:bearer,'Content-Type':'application/json'},body:'{}',signal:AbortSignal.timeout(12000)});
    revoked=[401,403].includes(denied.status);assert.ok(revoked,'La sesión debe dejar de autorizar');ok=true;
  }catch(e){if(p)try{await p.cerrar()}catch{};console.log(JSON.stringify({cuenta:short,aprobado:false,etapa:stage,trazas:trace}));}
  if(ok)console.log(JSON.stringify({cuenta:short,aprobado:true,contexto:short==='admin.a'||short==='central'?'MFA pendiente':short==='sinperfil'?'sin perfil':roles[short]??short,cierre_revocado:revoked}));
  results.push({short,ok,school,revoked});
}
if(results.length===8 && results.every(x=>x.ok)){
 const a=results.find(x=>x.short==='docente.a').school,b=results.find(x=>x.short==='docente.b').school;
 assert.ok(a&&b&&a!==b);for(const n of ['admin.a','coordinador.a','evaluador.a'])assert.equal(results.find(x=>x.short===n).school,a);
 console.log('AISLAMIENTO DE CONTEXTOS A/B: APROBADO');
}
console.log('Resultado: '+results.filter(r=>r.ok).length+'/'+results.length);
if(results.some(x=>!x.ok))process.exitCode=1;
