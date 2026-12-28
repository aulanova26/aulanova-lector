import {test} from 'node:test';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {randomUUID} from 'node:crypto';
import {chromium} from 'playwright';
import {muestraWavP} from '../audio-cliente-p.mjs';
const url='https://abcdefghijklmnopqrst.supabase.co',port=18981;
test('Interfaz de piloto: navegador Chromium, escritorio y móvil emulado, HTTP Supabase simulado',async()=>{
 const server=spawn(process.execPath,['servidor.mjs'],{cwd:new URL('.',import.meta.url),env:{...process.env,PORT:String(port),LECTOVIA_PRUEBAS_REF:'abcdefghijklmnopqrst',LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_CLAVE:'sb_publishable_fixture'},stdio:'ignore'});
 let browser;
 try{
 for(let i=0;i<60;i++){try{if((await fetch('http://127.0.0.1:'+port+'/config.json')).ok)break}catch{}await new Promise(r=>setTimeout(r,100))}
 browser=await chromium.launch({...(process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{}),headless:true,args:['--no-sandbox']});
 const page=await browser.newPage({viewport:{width:1250,height:900}}),errors=[];page.on('pageerror',e=>errors.push(e.message));
 const user=randomUUID(),colegio=randomUUID(),curso=randomUUID(),est=randomUUID(),inst=randomUUID(),periodo=randomUUID();let saved,signouts=0, uploads=0,confirms=0,downloads=0;const audioId=randomUUID(),wav=Buffer.from(await muestraWavP().arrayBuffer());
 await page.route(url+'/**',async route=>{
 const req=route.request(),path=new URL(req.url()).pathname;const send=(body,status=200)=>route.fulfill({status,headers:{'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*','Access-Control-Allow-Methods':'GET,POST,OPTIONS','Content-Type':'application/json'},body:body===null?'':JSON.stringify(body)});
 if(req.method()==='OPTIONS')return send(null,204);
 if(path==='/auth/v1/token')return send({user:{id:user},access_token:'fake',refresh_token:'fixture',expires_in:3600,token_type:'bearer'});
 if(path==='/auth/v1/user')return send({id:user});
 if(path==='/auth/v1/logout'){signouts++;return send(null,204)}
 if(path==='/rest/v1/rpc/lectovia_contextos_v')return send({usuario_id:user,instituciones:[{establecimiento_id:colegio,rol:'docente',requiere_mfa:false}],profesional:false,central:null,central_requiere_mfa:false});
 if(path==='/rest/v1/instrumentos_lectores')return send([{id:inst,nivel:4,titulo:'Texto de prueba',texto:('El huerto crece con agua sol y cuidado de todos. ').repeat(18).trim(),version:1}]);
 if(path==='/rest/v1/identidad_establecimientos')return send([{nombre_visible:'Colegio ficticio A'}]);
 if(path==='/rest/v1/cursos')return send([{id:curso,nombre:'4° A ficticio',nivel:4,anio:2027}]);
 if(path==='/rest/v1/estudiantes')return send([{id:est,nombre:'Estudiante ficticio A-01'}]);
 if(path==='/rest/v1/matriculas')return send([{curso_id:curso,estudiante_id:est}]);
 if(path==='/rest/v1/periodos_evaluacion')return send([{id:periodo,nombre:'Marzo',inicio:'2027-03-01',fin:'2027-03-31',anio:2027}]);
 if(path==='/rest/v1/rpc/lectovia_guardar_i_y'){const d=req.postDataJSON();assert.equal(d.p_est,colegio);assert.equal(d.p_ultima,10);assert.deepEqual(d.p_marcas,[2]);assert.equal(d.p_segundos,30);saved={id:d.p_id,estudiante_id:est,establecimiento_id:colegio,fecha:d.p_fecha,pcpm:18,precision_lectora:90,calidad_lectora:d.p_calidad,revision:0,medicion:{errores:1}};return send(saved)}
 if(path==='/rest/v1/rpc/lectovia_historial_i_y')return send({estudiante_id:est,total:saved?1:0,evaluaciones:saved?[saved]:[]});
 if(path==='/rest/v1/rpc/lectovia_reservar_audio_t'){const d=req.postDataJSON();assert.equal(d.p_evaluacion,saved.id);assert.equal(d.p_ambito,'institucional');assert.equal(d.p_bytes,11244);return send({id:audioId,ambito:'institucional',evaluacion_id:saved.id,establecimiento_id:colegio,ruta:colegio+'/'+saved.id+'/'+audioId+'.wav',estado:'pendiente',bytes:d.p_bytes,formato:'audio/wav'})}
 if(path==='/rest/v1/audio_institucional_k')return send(confirms>=2&&saved?[{id:audioId,evaluacion_id:saved.id,establecimiento_id:colegio,ruta:colegio+'/'+saved.id+'/'+audioId+'.wav',bytes:wav.length,formato:'audio/wav',estado:'confirmado'}]:[]);
 if(saved&&req.method()==='GET'&&path.endsWith('/lectovia-audio-institucional/'+colegio+'/'+saved.id+'/'+audioId+'.wav')){downloads++;assert.match(req.headers().authorization,/^Bearer /);return route.fulfill({status:200,headers:{'Access-Control-Allow-Origin':'*','Content-Type':'audio/wav','Cache-Control':'no-store'},body:wav})}
 if(saved&&path==='/storage/v1/object/lectovia-audio-institucional/'+colegio+'/'+saved.id+'/'+audioId+'.wav'){uploads++;assert.equal(req.headers()['x-upsert'],'false');return uploads===1?send({Key:'fixture'}):send({message:'Already exists',statusCode:'409'},409)}
 if(path==='/functions/v1/lectovia-confirmar-audio-z'){confirms++;const d=req.postDataJSON();assert.equal(d.id,audioId);assert.equal(d.ambito,'institucional');assert.match(d.sha256,/^[0-9a-f]{64}$/);return confirms===1?send({codigo:'NO_CONFIRMADO'},409):send({id:audioId,evaluacion_id:saved.id,estado:'confirmado',bytes:11244,sha256:d.sha256})}
 return send({message:'Endpoint no simulado'},404)
 });
 await page.goto('http://127.0.0.1:'+port+'/');await page.locator('#email').fill('docente.a@lectovia.invalid');await page.locator('#password').fill('contraseña-sintética');await page.getByRole('button',{name:'Ingresar',exact:true}).click();
 await page.getByRole('button',{name:'Docente · Colegio autorizado'}).click();await page.getByRole('heading',{name:'Colegio ficticio A'}).waitFor();
 // El cronómetro debe seguir visible al bajar por un instrumento largo.
 await page.setViewportSize({width:390,height:844});
 const toolbar=page.locator('.reading-toolbar');
 assert.equal(await toolbar.evaluate(e=>getComputedStyle(e).position),'sticky');
 await page.evaluate(()=>{const e=document.querySelector('.reading-toolbar');window.scrollTo(0,window.scrollY+e.getBoundingClientRect().top+170)});
 const rect=await toolbar.boundingBox();assert.ok(rect&&rect.y>=-2&&rect.y<12);assert.ok(rect.y+rect.height<844);
 const timerRect=await page.locator('#timer').boundingBox();assert.ok(timerRect&&timerRect.y>=0&&timerRect.y+timerRect.height<844);
 await page.setViewportSize({width:1250,height:900});
 await page.locator('#last').fill('10');await page.locator('#seconds').fill('30');await page.locator('#words button').nth(1).click();assert.equal(await page.locator('#pcpm').textContent(),'18');
 await page.getByRole('button',{name:'Guardar evaluación'}).click();await page.getByText('Guardado · 18 PCPM · 90 %').waitFor();await page.getByText('1 evaluaciones registradas').waitFor();assert.ok(saved);
  await page.locator('#upload').click();
  await page.getByText('No se completó el proceso. Audio no confirmado.').waitFor({timeout:5000});
  await page.locator('#upload').click();await page.getByText('Audio confirmado por el servicio.').waitFor({timeout:5000});assert.equal(uploads,2);assert.equal(confirms,2);
 await page.getByRole('button',{name:/Escuchar evaluación/}).click();await page.locator('#history-player').waitFor({state:'visible'});assert.match(await page.locator('#history-player').getAttribute('src'),/^blob:/);assert.equal(downloads,1);
 await page.locator('#close-history-audio').click();assert.equal(await page.locator('#history-player').getAttribute('src'),null);
 await page.setViewportSize({width:390,height:844});await page.waitForTimeout(150);assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth),true);
 await page.getByRole('button',{name:'Salir',exact:true}).click();await page.getByRole('button',{name:'Ingresar',exact:true}).waitFor();assert.equal(await page.locator('#history').textContent(),'');assert.equal(signouts,1);assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();server.kill()}
});

