// Loopback, sin despliegue ni secretos. Configuración con URL y clave PUBLICABLE exclusivamente.
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
const {LECTOVIA_PRUEBAS_REF:ref,LECTOVIA_PRUEBAS_URL:url,LECTOVIA_PRUEBAS_CLAVE:clavePublicable}=process.env;
if(!/^[a-z0-9]{20}$/.test(ref??'')||url!==`https://${ref}.supabase.co`||!/^sb_publishable_[\w-]+$/.test(clavePublicable??'')||ref==='ipjqtofzyvhccjkglsuc')throw Error('Configure exclusivamente el laboratorio de pruebas, no producción.');
const allowed={'/':['piloto.html','text/html; charset=utf-8'],'/piloto.css':['piloto.css','text/css; charset=utf-8'],'/app.js':['app.js','text/javascript; charset=utf-8']};
createServer(async(req,res)=>{
 res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');res.setHeader('Referrer-Policy','no-referrer');res.setHeader('Content-Security-Policy',`default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self' ${url}; img-src 'self' data:; media-src blob:; base-uri 'none'; frame-ancestors 'none'; form-action 'none'`);
 if(req.method!=='GET'){res.writeHead(405).end();return}
 if(req.url==='/config.json'){res.setHeader('Content-Type','application/json');res.end(JSON.stringify({url,clavePublicable}));return}
 const a=allowed[req.url];if(!a){res.writeHead(404).end();return}
 try{res.setHeader('Content-Type',a[1]);res.end(await readFile(new URL('dist/'+a[0],import.meta.url)))}catch{res.writeHead(503).end('Ejecute npm run build')}
}).listen(Number(process.env.PORT??8788),'127.0.0.1',()=>console.log('Piloto de laboratorio escuchando en loopback.'));
