import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const read=f=>readFile(new URL(f,import.meta.url),'utf8');
test('Cronómetro: CSS externo compatible con CSP, controles únicos antes del texto',async()=>{
 const [html,css,server]=await Promise.all([read('piloto.html'),read('piloto.css'),read('servidor.mjs')]);
 assert.match(server,/style-src 'self'/);
 assert.match(html,/<link rel="stylesheet" href="\.\/piloto\.css">/);
 assert.doesNotMatch(html,/<style\b|\sstyle=/i);
 assert.match(css,/\.reading-toolbar\{[^}]*position:sticky/);
 const toolbar=html.match(/<div class="reading-toolbar"[^>]*>[\s\S]*?<\/div><div id="words"/);
 assert.ok(toolbar);
 for(const id of ['seconds','last','timer','marks']){assert.equal(html.split('id="'+id+'"').length,2);assert.ok(toolbar[0].includes('id="'+id+'"'))}
 assert.match(css,/@media\(max-width:650px\)\{\.reading-toolbar\{grid-template-columns:repeat\(2,minmax\(0,1fr\)\)/);
});
