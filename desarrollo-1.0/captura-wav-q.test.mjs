import test from 'node:test';
import assert from 'node:assert/strict';
import {convertirWav,grabadorWav} from './captura-wav-q.mjs';
import {validarWavP} from './audio-laboratorio-p.mjs';

test('Conversión PCM mono compatible con el servidor',async t=>{
 const samples=[[1,-1,0],[0,0,0]];
 const audio={length:3,sampleRate:16000,numberOfChannels:2,getChannelData:i=>samples[i]};
 globalThis.OfflineAudioContext=class{async decodeAudioData(){return audio}};
 t.after(()=>delete globalThis.OfflineAudioContext);
 const blob=new Blob();
 const wav=await convertirWav(blob);
 const bytes=Buffer.from(await wav.arrayBuffer());
 assert.equal(wav.type,'audio/wav');
 assert.ok(validarWavP(bytes));
 assert.deepEqual([44,46,48].map(i=>bytes.readInt16LE(i)),[16384,-16383,0]);
 for(const n of [0,960001]){
  audio.length=n;
  await assert.rejects(convertirWav(blob));
 }
 audio.length=3;
 audio.sampleRate=44100;
 await assert.rejects(convertirWav(blob));
});
test('Cancelar antes de recibir el permiso libera la fuente tardía',async t=>{
 globalThis.MediaRecorder=class{};
 t.after(()=>delete globalThis.MediaRecorder);
 let accept,closed=false;
 const rec=grabadorWav({getUserMedia:()=>new Promise(r=>accept=r)});
 const starting=rec.iniciar();
 rec.cancelar();
 accept({getTracks:()=>[{stop:()=>{closed=true}}]});
 await assert.rejects(starting,/cancelada/);
 assert.ok(closed);
});
