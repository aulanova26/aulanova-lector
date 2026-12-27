import {sesionY} from './sesion-y.mjs';
import {controlAcceso} from '../etapa-x/control-acceso.mjs';
import {prepararEnvio} from '../persistencia-evaluacion.mjs';
import {calcularMetricas,PROSODIA} from '../evaluacion.mjs';
import {muestraWavP} from '../audio-cliente-p.mjs';
const $=id=>document.getElementById(id),show=(id,on)=>$(id).hidden=!on;
const label={administrador:'Administrador institucional',coordinador:'Coordinador',docente:'Docente',evaluador:'Evaluador',profesional:'Profesional independiente',central:'Administración central'};
let api,guard,ctx,options,words=[],marks=new Set(),pending=null,saved=null,turn=0,busy=false,timer=null,start=0,factorId=null,contextVersion=0,historyVersion=0,playingUrl=null,playVersion=0,playingTimer=null;
const config=await fetch('/config.json',{cache:'no-store'}).then(r=>r.json());
const message=s=>$('status').textContent=s;
function select(id,arr,key='id',title='nombre'){const e=$(id);e.replaceChildren();for(const a of arr){const o=document.createElement('option');o.value=a[key];o.textContent=a[title];e.append(o)}}
function stopHistoryAudio(){playVersion++;if(playingTimer){clearTimeout(playingTimer);playingTimer=null;}const player=$('history-player');player.pause();player.removeAttribute('src');player.load();if(playingUrl){URL.revokeObjectURL(playingUrl);playingUrl=null;}$('history-audio-label').textContent='';show('history-audio',false)}
function clear(){stopHistoryAudio();options=null;ctx=null;pending=null;saved=null;marks.clear();words=[];factorId=null;historyVersion++;contextVersion++;stopTimer();for(const n of ['course','student','period','instrument','words','history','profile-list','factors'])$(n).replaceChildren();$('secret').textContent='';$('code').value='';$('password').value='';$('notes').value='';$('audio-state').textContent='';$('save-state').textContent='';show('audio-panel',false)}
function pane(name){for(const p of ['login','factor','contexts','denied','workspace'])show(p,p===name);show('logout',name!=='login')}
function makeGuard(){return controlAcceso({crearSesion:()=>api=sesionY(config)})}
function on(id,event,handler){$(id).addEventListener(event,handler)}
async function action(handler){if(busy)return;busy=true;const own=turn;message('');try{await handler(()=>own===turn)}catch(e){if(own===turn)message(e?.message??'No se pudo completar la operación.')}finally{busy=false}}
function profiles(s){if(s.fase==='mfa_pendiente'){pane('factor');return setupFactor()}if(s.fase==='sin_perfil'){pane('denied');return}if(s.fase!=='disponible'){pane('login');message(s.aviso||'No se pudo iniciar sesión.');return}pane('contexts');$('profile-list').replaceChildren();for(const c of s.disponibles){const b=document.createElement('button');b.textContent=c.tipo==='institucional'?label[c.rol]+' · Colegio autorizado':c.tipo==='profesional'?label.profesional:label.central+' · '+c.rol;b.addEventListener('click',()=>action(ok=>openPanel(c,ok)));$('profile-list').append(b)}if(s.pendientes.length){const b=document.createElement('button');b.textContent='Verificar perfiles administrativos';b.addEventListener('click',()=>action(async()=>{pane('factor');await setupFactor()}));$('profile-list').append(b)}}
async function setupFactor(){const version=turn;const list=await api.factores();if(version!==turn)return;select('factors',list,'id','nombre');factorId=list[0]?.id??null;show('enroll',!list.length);show('secret',false)}
on('factors','change',()=>factorId=$('factors').value);
on('enroll','click',()=>action(async ok=>{const f=await api.enrolar();if(!ok())return;factorId=f.id;$('secret').textContent='Agregue esta clave TOTP en su aplicación autenticadora: '+f.secreto;show('secret',true);show('enroll',false)}));
on('check-factor','click',()=>action(async ok=>{await api.verificarMfa(factorId,$('code').value);if(!ok())return;$('secret').textContent='';$('code').value='';factorId=null;await profiles(await guard.actualizar())}));
on('form-login','submit',e=>{e.preventDefault();action(async ok=>{guard=makeGuard();const email=$('email').value,pass=$('password').value;$('password').value='';if(!/^[^@]+@lectovia\.invalid$/i.test(email))throw Error('Solo cuentas ficticias de Lectovía.');const s=await guard.entrar(email,pass);if(ok())await profiles(s)})});
on('logout','click',async()=>{turn++;clear();pane('login');message('Sesión cerrada localmente.');const g=guard;guard=null;api=null;if(g){const s=await g.cerrar();if(s.fase==='cerrado')message('Sesión cerrada.');else message(s.aviso)}});
on('back-context','click',()=>action(async ok=>{clear();const s=await guard.actualizar();if(ok())await profiles(s)}));
async function openPanel(c,ok){guard.seleccionar(c);ctx=c;let data=await api.opciones(c);if(!ok())return;options=data;pane('workspace');$('role-label').textContent=c.tipo==='institucional'?label[c.rol]:label[c.tipo];$('panel-title').textContent=data.colegio??(c.tipo==='profesional'?'Panel profesional':'Panel central');$('panel-description').textContent='Acceso verificado · datos de laboratorio';show('central',c.tipo==='central');show('reading-panel',c.tipo!=='central');if(c.tipo==='central')return;const institutional=c.tipo==='institucional';show('course-label',institutional);show('period-label',institutional);if(institutional)select('course',data.cursos);$('date').value='2027-03-10';resetAttempt();filterCourse();await history()}
function filterCourse(){if(!options)return;const c=options.cursos?.find(c=>c.id===$('course').value);if(ctx.tipo==='institucional'){const ids=new Set(options.matriculas.filter(m=>m.curso_id===c?.id).map(m=>m.estudiante_id));select('student',options.estudiantes.filter(s=>ids.has(s.id)));select('period',options.periodos.filter(p=>p.anio===c?.anio))}else select('student',options.estudiantes);filterInstrument()}
function filterInstrument(){const level=ctx.tipo==='institucional'?options.cursos.find(c=>c.id===$('course').value)?.nivel:options.estudiantes.find(s=>s.id===$('student').value)?.nivel_escolar;select('instrument',options.instrumentos.filter(i=>i.nivel===level),'id','titulo');renderWords()}
function renderWords(){const i=options.instrumentos.find(t=>t.id===$('instrument').value);words=i?i.texto.trim().split(/\s+/):[];marks.clear();$('last').max=words.length;$('last').value=0;$('quality').value='No lector';$('word-count').textContent=words.length+' palabras';drawWords()}
function drawWords(){const last=Number($('last').value);for(const m of marks)if(m>last)marks.delete(m);$('words').replaceChildren();words.forEach((w,i)=>{const b=document.createElement('button');b.textContent=w;b.type='button';b.setAttribute('aria-pressed',marks.has(i+1));b.disabled=i+1>last||!!pending||!!saved;b.onclick=()=>{marks.has(i+1)?marks.delete(i+1):marks.add(i+1);drawWords()};$('words').append(b)});metrics()}
function metrics(){$('marks').textContent=marks.size+' errores';try{const m=calcularMetricas({palabras:Number($('last').value),errores:marks.size,segundos:Number($('seconds').value)});$('pcpm').textContent=m.pcpm;$('precision').textContent=m.precision===null?'—':m.precision+' %'}catch{$('pcpm').textContent='—';$('precision').textContent='—'}}
function lock(on){for(const id of ['course','student','period','date','instrument','last','seconds','quality','notes','timer'])$(id).disabled=on;for(const e of $('prosody').querySelectorAll('select'))e.disabled=on}
function stopTimer(){if(timer){clearInterval(timer);timer=null;$('timer').textContent='Iniciar cronómetro'}}
function resetAttempt(){stopTimer();pending=null;saved=null;marks.clear();$('seconds').value=60;$('notes').value='';$('save-state').textContent='';$('audio-state').textContent='';show('audio-panel',false);$('save').disabled=false;lock(false);for(const e of $('prosody').querySelectorAll('select'))e.value='';if(options)renderWords()}
on('timer','click',()=>{if(timer){stopTimer();return}start=performance.now();$('timer').textContent='Detener';timer=setInterval(()=>{const elapsed=Math.min(60,Math.max(.1,Math.round((performance.now()-start)/100)/10));$('seconds').value=elapsed;metrics();if(elapsed===60)stopTimer()},100)});
for(const [id,fn] of [['course',filterCourse],['student',filterInstrument],['instrument',renderWords]])on(id,'change',()=>{stopHistoryAudio();historyVersion++;$('history').replaceChildren();resetAttempt();fn();action(()=>history())});
on('last','input',()=>{if(Number($('last').value)>0&&$('quality').value==='No lector')$('quality').value='Fluida';if(Number($('last').value)===0)$('quality').value='No lector';drawWords()});
on('seconds','input',metrics);on('new-attempt','click',()=>{if(busy)return;if(pending&&!saved){message('Reintente el envío original antes de crear otro registro.');return}resetAttempt()});
for(const k of PROSODIA){const l=document.createElement('label');l.textContent=k[0].toUpperCase()+k.slice(1);const s=document.createElement('select');s.id='p-'+k;for(const [v,n] of [['','Sin evaluar'],['1','1 · Inicial'],['2','2 · En desarrollo'],['3','3 · Logrado']]){const o=document.createElement('option');o.value=v;o.textContent=n;s.append(o)}l.append(s);$('prosody').append(l)}
on('save','click',()=>action(async ok=>{if(saved)return;stopTimer();if(!pending){const d={estudiante:$('student').value,instrumento:$('instrument').value,fecha:$('date').value,ultima:Number($('last').value),marcas:[...marks],segundos:Number($('seconds').value),calidad:$('quality').value,prosodia:Object.fromEntries(PROSODIA.map(k=>[k,$('p-'+k).value?Number($('p-'+k).value):null])),observaciones:$('notes').value};if(ctx.tipo==='institucional')Object.assign(d,{colegio:ctx.colegio,curso:$('course').value,periodo:$('period').value});pending=prepararEnvio(ctx.tipo,d);lock(true);drawWords()}$('save-state').textContent='Confirmando en servidor…';try{const r=await api.guardar(ctx,pending);if(!ok())return;saved=r;$('save').disabled=true;$('save-state').textContent='Guardado · '+r.pcpm+' PCPM · '+(r.precision_lectora??'—')+' %';show('audio-panel',true);await history()}catch(e){if(ok())$('save-state').textContent='No confirmado. Reintente el mismo registro.';throw e}}));
on('upload','click',()=>action(async ok=>{if(!saved)return;try{const wav=muestraWavP();$('audio-state').textContent='Reservando muestra privada…';const r=await api.reservar(ctx,saved.id,wav);if(!ok())return;if(r.estado==='pendiente'){try{await api.subir(ctx,r,wav)}catch{/* Un reintento puede encontrar el archivo previo; solo el servidor puede confirmarlo mediante su hash. */}}if(!ok())return;$('audio-state').textContent='Validando contenido y consentimiento…';await api.confirmar(ctx,r,wav);if(ok()){$('audio-state').textContent='Audio confirmado por el servicio.';try{await history()}catch{if(ok())message('Audio confirmado; actualice el historial.')}}}catch(e){if(ok())$('audio-state').textContent='No se completó el proceso. Audio no confirmado.';throw e}}));
async function history(){
 stopHistoryAudio();const who=$('student').value,c=ctx;if(!who||!c||c.tipo==='central')return;
 const v=++historyVersion,own=turn,r=await api.historial(c,who);
 const vigente=()=>v===historyVersion&&own===turn&&who===$('student').value&&ctx===c;
 if(!vigente())return;let available=new Set(),audioError=false;
 try{available=await api.audiosDisponibles(c,r.evaluaciones.map(e=>e.id))}catch{audioError=true}
 if(!vigente())return;const box=$('history');box.replaceChildren();
 const p=document.createElement('p');p.textContent=r.total+' evaluaciones registradas';box.append(p);
 if(audioError){const w=document.createElement('p');w.className='muted';w.textContent='No fue posible verificar las grabaciones. Actualice el historial.';box.append(w)}
 if(!r.evaluaciones.length)return;const tab=document.createElement('table'),head=tab.createTHead().insertRow();
 for(const x of ['Fecha','PCPM','Precisión','Calidad','Revisión','Audio']){const h=document.createElement('th');h.textContent=x;head.append(h)}
 const body=tab.createTBody();
 for(const e of r.evaluaciones){const tr=body.insertRow();for(const x of [e.fecha,e.pcpm,e.precision_lectora===null?'—':e.precision_lectora+' %',e.calidad_lectora,e.revision])tr.insertCell().textContent=x??'—';
  const cell=tr.insertCell();
  if(!available.has(e.id)){cell.textContent=audioError?'Sin verificar':'No disponible';continue}
  const b=document.createElement('button');b.type='button';b.textContent='Escuchar';b.setAttribute('aria-label','Escuchar evaluación del '+e.fecha);
  b.onclick=()=>action(async ok=>{stopHistoryAudio();const seq=playVersion;const audio=await api.recuperar(c,e.id);
   if(!ok()||!vigente()||seq!==playVersion)return;
   playingUrl=URL.createObjectURL(audio);$('history-player').src=playingUrl;$('history-audio-label').textContent='Grabación del '+e.fecha;show('history-audio',true);playingTimer=setTimeout(stopHistoryAudio,120000);
  });cell.append(b)
 }box.append(tab);
}
on('close-history-audio','click',stopHistoryAudio);
document.addEventListener('visibilitychange',()=>{if(document.hidden)stopHistoryAudio()});
window.addEventListener('pagehide',stopHistoryAudio);
on('refresh-history','click',()=>action(history));

