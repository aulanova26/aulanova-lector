import {build} from 'esbuild';
import {mkdir,copyFile} from 'node:fs/promises';
await mkdir('dist',{recursive:true});
await build({entryPoints:['app.mjs'],bundle:true,format:'esm',platform:'browser',target:'es2022',outfile:'dist/app.js',minify:true});
for(const f of ['piloto.html','piloto.css'])await copyFile(f,'dist/'+f);
