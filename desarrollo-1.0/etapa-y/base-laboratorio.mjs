// PGlite desechable. No acceso a Supabase, no contraseñas, no sesiones reales.
import {PGlite} from '@electric-sql/pglite';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
export const read=f=>readFile(new URL(f,import.meta.url),'utf8');
export async function laboratorio(){
 const db=new PGlite();
 await db.exec(`CREATE ROLE anon NOLOGIN; CREATE ROLE authenticated NOLOGIN; CREATE SCHEMA auth;
 CREATE TABLE auth.users(id uuid PRIMARY KEY,email text UNIQUE NOT NULL,email_confirmed_at timestamptz,banned_until timestamptz,deleted_at timestamptz,is_anonymous boolean NOT NULL DEFAULT false);
 CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid NOT NULL REFERENCES auth.users(id),aal text,not_after timestamptz);
 CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$SELECT coalesce(nullif(current_setting('lectovia.jwt',true),'')::jsonb,'{}'::jsonb)$$;
 CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(auth.jwt()->>'sub','')::uuid$$;
 GRANT USAGE ON SCHEMA auth TO authenticated,anon;
 REVOKE ALL ON auth.users,auth.sessions FROM PUBLIC,anon,authenticated;
 `);
 const cuentas={};for(const n of ['admin.a','coordinador.a','docente.a','evaluador.a','docente.b','profesional','central','sinperfil']){
  const u=randomUUID(),s=randomUUID();cuentas[n]={u,s};
  await db.query('INSERT INTO auth.users(id,email,email_confirmed_at) VALUES ($1,$2,now())',[u,n+'@lectovia.invalid']);
  await db.query("INSERT INTO auth.sessions(id,user_id,aal) VALUES ($1,$2,'aal1')",[s,u]);
 }
 await db.exec(await read('../etapa-w/acceso.sql'));
 await db.exec(await read('../etapa-x/datos-ficticios-x.sql'));
 await db.exec(await read('esquema-y.sql'));
 await db.exec(await read('semilla-y.sql'));
 return {db,cuentas,async actor(n,aal='aal1',fake=false){await db.exec('RESET ROLE');const c=cuentas[n];if(aal==='aal2'&&!fake)await db.query("UPDATE auth.sessions SET aal='aal2' WHERE id=$1",[c.s]);await db.query("SELECT set_config('lectovia.jwt',$1,false)",[JSON.stringify({sub:c.u,session_id:fake?randomUUID():c.s,aal,user_metadata:{rol:'administrador'}})]);await db.exec('SET ROLE authenticated');},async anon(){await db.exec('RESET ROLE');await db.query("SELECT set_config('lectovia.jwt','{}',false)");await db.exec('SET ROLE anon')}};
}
