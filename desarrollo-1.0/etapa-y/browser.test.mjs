import {test} from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {randomUUID} from 'node:crypto';
import {chromium} from 'playwright';
const url='https://abcdefghijklmnopqrst.supabase.co',port=18981;
test('Interfaz de piloto: navegador Chromium, escritorio y móvil emulado, HTTP Supabase simulado',async()=>{
 const server=spawn(process.execPath,['servidor.mjs'],{cwd:new URL('.',import.meta.url),env:{...process.env,PORT:String(port),LECTOVIA_PRUEBAS_REF:'abcdefghijklmnopqrst',LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_CLAVE:'sb_publishable_fixture'},stdio:'ignore'});
 let browser;
 try{
 for(let i=0;i<60;i++){try{if((await fetch('http://127.0.0.1:'+port+'/config.json')).ok)break}catch{}await new Promise(r=>setTimeout(r,100))}
 browser=await chromium.launch({...(process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{}),headless:true,args:['--no-sandbox']});
 const page=await browser.newPage({viewport:{width:1250,height:900}}),errors=[];page.on('pageerror',e=>errors.push(e.message));
 const user=randomUUID(),colegio=randomUUID(),curso=randomUUID(),est=randomUUID(),inst=randomUUID(),periodo=randomUUID();let saved,signouts=0;
 await page.route(url+'/**',async route=>{
 const req=route.request(),path=new URL(req.url()).pathname;const send=(body,status=200)=>route.fulfill({status,headers:{'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*','Access-Control-Allow-Methods':'GET,POST,OPTIONS','Content-Type':'application/json'},body:body===null?'':JSON.stringify(body)});
 if(req.method()==='OPTIONS')return send(null,204);
 if(path==='/auth/v1/token')return send({user:{id:user},access_token:'fake',refresh_token:'fixture',expires_in:3600,token_type:'bearer'});
 if(path==='/auth/v1/user')return send({id:user});
 if(path==='/auth/v1/logout'){signouts++;return send(null,204)}
 if(path==='/rest/v1/rpc/lectovia_contextos_v')return send({usuario_id:user,instituciones:[{establecimiento_id:colegio,rol:'docente',requiere_mfa:false}],profesional:false,central:null,central_requiere_mfa:false});
 if(path==='/rest/v1/instrumentos_lectores')return send([{id:inst,nivel:4,titulo:'Texto de prueba',texto:'El huerto crece con agua sol y cuidado de todos.',version:1}]);
 if(path==='/rest/v1/identidad_establecimientos')return send([{nombre_visible:'Colegio ficticio A'}]);
 if(path==='/rest/v1/cursos')return send([{id:curso,nombre:'4° A ficticio',nivel:4,anio:2027}]);
 if(path==='/rest/v1/estudiantes')return send([{id:est,nombre:'Estudiante ficticio A-01'}]);
 if(path==='/rest/v1/matriculas')return send([{curso_id:curso,estudiante_id:est}]);
 if(path==='/rest/v1/periodos_evaluacion')return send([{id:periodo,nombre:'Marzo',inicio:'2027-03-01',fin:'2027-03-31',anio:2027}]);
 if(path==='/rest/v1/rpc/lectovia_guardar_i_y'){const d=req.postDataJSON();assert.equal(d.p_est,colegio);assert.equal(d.p_ultima,10);assert.deepEqual(d.p_marcas,[2]);assert.equal(d.p_segundos,30);saved={id:d.p_id,estudiante_id:est,establecimiento_id:colegio,fecha:d.p_fecha,pcpm:18,precision_lectora:90,calidad_lectora:d.p_calidad,revision:0,medicion:{errores:1}};return send(saved)}
 if(path==='/rest/v1/rpc/lectovia_historial_i_y')return send({estudiante_id:est,total:saved?1:0,evaluaciones:saved?[saved]:[]});
 return send({message:'Endpoint no simulado'},404)
 });
 await page.goto('http://127.0.0.1:'+port+'/');await page.locator('#email').fill('docente.a@lectovia.invalid');await page.locator('#password').fill('contraseña-sintética');await page.getByRole('button',{name:'Ingresar',exact:true}).click();
 await page.getByRole('button',{name:'Docente · Colegio autorizado'}).click();await page.getByRole('heading',{name:'Colegio ficticio A'}).waitFor();
 await page.locator('#last').fill('10');await page.locator('#seconds').fill('30');await page.locator('#words button').nth(1).click();assert.equal(await page.locator('#pcpm').textContent(),'18');
 await page.getByRole('button',{name:'Guardar evaluación'}).click();await page.getByText('Guardado · 18 PCPM · 90 %').waitFor();await page.getByText('1 evaluaciones registradas').waitFor();assert.ok(saved);
  await page.locator('#upload').click();
  await page.getByText('No se completó el proceso. Audio no confirmado.').waitFor({timeout:3000});
 await page.setViewportSize({width:390,height:844});await page.waitForTimeout(150);assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth),true);
 await page.getByRole('button',{name:'Salir',exact:true}).click();await page.getByRole('button',{name:'Ingresar',exact:true}).waitFor();assert.equal(await page.locator('#history').textContent(),'');assert.equal(signouts,1);assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();server.kill()}
});
