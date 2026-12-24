import {test} from 'node:test';
import assert from 'node:assert/strict';
import {controlAcceso} from './control-acceso.mjs';
const a={tipo:'institucional', colegio:'colegio-a', rol:'docente'};
const b={tipo:'institucional', colegio:'colegio-b', rol:'administrador'};
const espera=()=>{let resolver; const p=new Promise(r=>resolver=r); return {p,resolver}};
function preparar() {
  const eventos=[];
  const simulador={ perfiles:{disponibles:[a],pendientes:[b]}, cierres:0,
    async entrar(){if(this.fallaIngreso)throw Error('falló')},
    async accesos(){if(this.fallaAccesos)throw Error('falló');return this.perfiles},
    async cerrar(){this.cierres++;if(this.fallaCierre)throw Error('falló')}
  };
  const c=controlAcceso({crearSesion:()=>simulador,notificar:s=>eventos.push(s)});
  return {c,simulador,eventos};
}
test('requiere autenticación; solo permite el contexto devuelto por el servidor',async()=>{
  const {c}=preparar();
  assert.throws(()=>c.seleccionar(a));
  await c.entrar('docente@example.invalid','ficticia');
  assert.equal(c.estado().fase,'disponible');
  assert.deepEqual(c.seleccionar(a).seleccionado,a);
  assert.throws(()=>c.seleccionar(b),/no autorizado/);
  assert.throws(()=>c.seleccionar({...a,rol:'administrador'}),/no autorizado/);
});
test('MFA pendiente no habilita panel; sin perfil tampoco',async()=>{
  const {c,simulador}=preparar();
  simulador.perfiles={disponibles:[],pendientes:[b,{tipo:'central'}]};
  await c.entrar('admin@example.invalid','ficticia');
  assert.equal(c.estado().fase,'mfa_pendiente');
  assert.throws(()=>c.seleccionar(b));
  simulador.perfiles={disponibles:[],pendientes:[]};
  await c.actualizar();
  assert.equal(c.estado().fase,'sin_perfil');
});
test('actualización oculta de inmediato el panel anterior y elimina acceso revocado',async()=>{
  const {c,simulador}=preparar();
  await c.entrar('docente@example.invalid','ficticia');
  c.seleccionar(a);
  const d=espera(); simulador.accesos=()=>d.p;
  const p=c.actualizar();
  assert.equal(c.estado().fase,'verificando');
  assert.equal(c.estado().seleccionado,null);
  assert.throws(()=>c.seleccionar(a));
  d.resolver({disponibles:[],pendientes:[]}); await p;
  assert.equal(c.estado().fase,'sin_perfil');
});
test('fallo de carga borra selección y fuerza cierre',async()=>{
  const {c,simulador}=preparar();
  await c.entrar('docente@example.invalid','ficticia');c.seleccionar(a);
  simulador.fallaAccesos=true;await c.actualizar();
  assert.equal(c.estado().fase,'error');
  assert.equal(c.estado().seleccionado,null);
  assert.equal(c.estado().disponibles.length,0);
  assert.equal(simulador.cierres,1);
});
test('una respuesta tardía después de cerrar nunca recupera acceso',async()=>{
  const {c,simulador}=preparar(); const d=espera();
  simulador.accesos=()=>d.p;
  const p=c.entrar('docente@example.invalid','ficticia');
  await Promise.resolve();
  await c.cerrar();
  d.resolver({disponibles:[a],pendientes:[]}); await p;
  assert.equal(c.estado().fase,'cerrado');
  assert.equal(c.estado().disponibles.length,0);
});
test('cierre fallido conserva bloqueo local y avisa que no se confirmó el remoto',async()=>{
  const {c,simulador}=preparar();await c.entrar('docente@example.invalid','ficticia');c.seleccionar(a);
  simulador.fallaCierre=true;await c.cerrar();
  assert.equal(c.estado().fase,'error');
  assert.equal(c.estado().seleccionado,null);
  assert.match(c.estado().aviso,/no se confirmó/);
});
test('fallo de ingreso no expone credenciales y admite un nuevo intento',async()=>{
  const {c,simulador}=preparar();simulador.fallaIngreso=true;
  await c.entrar('docente@example.invalid','ficticia');
  assert.equal(c.estado().fase,'error');
  assert.equal(JSON.stringify(c.estado()).includes('ficticia'),false);
  simulador.fallaIngreso=false;await c.entrar('docente@example.invalid','ficticia');
  assert.equal(c.estado().fase,'disponible');
});
