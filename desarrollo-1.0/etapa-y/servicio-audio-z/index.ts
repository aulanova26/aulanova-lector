import {createHandler} from './handler.mjs';
const url=Deno.env.get('SUPABASE_URL');
const service=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const anon=Deno.env.get('SUPABASE_ANON_KEY');
// Las claves solo existen en el entorno de servidor; ni se registran ni retornan.
if(!url||!service||!anon)throw Error('Entorno Edge incompleto');
const admin={apikey:service,Authorization:'Bearer '+service};
const rpc=async(params:Record<string,unknown>)=>{
 const r=await fetch(url+'/rest/v1/rpc/lectovia_audio_servicio_z',{method:'POST',headers:{...admin,'Content-Type':'application/json'},body:JSON.stringify(params),signal:AbortSignal.timeout(12000)});
 if(r.status===401||r.status===403||r.status===400)return null;
 if(!r.ok)throw Error('RPC no disponible');
 return await r.json();
};
Deno.serve(createHandler({
 async verifyUser(token:string){
  const r=await fetch(url+'/auth/v1/user',{headers:{apikey:anon,Authorization:'Bearer '+token},signal:AbortSignal.timeout(10000)});
  if(r.status===401||r.status===403)return null;
  if(!r.ok)throw Error('Auth no disponible');
  return await r.json();
 },
 lookup:rpc,confirm:rpc,
 async download(bucket:string,path:string){
  return await fetch(url+'/storage/v1/object/authenticated/'+encodeURIComponent(bucket)+'/'+path.split('/').map(encodeURIComponent).join('/'),{headers:admin,signal:AbortSignal.timeout(15000)});
 }
}));
