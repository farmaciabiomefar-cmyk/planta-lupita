// Prueba del trabajador sin conexión: instala, actualiza y abre sin internet.
// Uso: node tool/web/probar_sw.js
const fs = require('fs'); const vm = require('vm');
// --- Simulación de navegador ---
let online = true; let servidor = {}; const descargas = [];
class Resp { constructor(b, ok = true) { this.body = b; this.ok = ok; this.type = 'basic'; } clone() { return new Resp(this.body, this.ok); } }
const almacen = new Map();
const caches = {
  async open(n) { if (!almacen.has(n)) almacen.set(n, new Map()); const m = almacen.get(n);
    return { async match(k) { k = typeof k === 'string' ? k : k.url; return m.get(k); },
             async put(k, r) { m.set(typeof k === 'string' ? k : k.url, r); },
             async keys() { return [...m.keys()].map((url) => ({ url })); } }; },
  async keys() { return [...almacen.keys()]; },
  async delete(n) { return almacen.delete(n); },
};
async function fetchMock(req) { const url = typeof req === 'string' ? req : req.url; if (!online) throw new Error('offline');
  const u = new URL(url); const p = u.origin === 'https://app.test' ? u.pathname.slice(1) || 'index.html' : url; descargas.push(p);
  return p in servidor ? new Resp(servidor[p]) : new Resp('404', false); }
function cargarSW(codigo) {
  const handlers = {};
  const self = { registration: { scope: 'https://app.test/' }, addEventListener: (t, f) => (handlers[t] = f), skipWaiting: async () => {}, clients: { claim: async () => {} } };
  vm.runInNewContext(codigo, { self, caches, fetch: fetchMock, URL, Request: class { constructor(u) { this.url = u; } }, Promise, Set, JSON, decodeURIComponent, Error, console });
  const evento = (extra = {}) => { let p = Promise.resolve(); return Object.assign({ waitUntil: (x) => (p = x), respondWith: (x) => (p = x), get promesa() { return p; } }, extra); };
  return {
    async instalar() { const e = evento(); handlers.install(e); await e.promesa; const a = evento(); handlers.activate(a); await a.promesa; },
    async mensaje(urls) { const e = evento({ data: { guardar: urls } }); handlers.message(e); await e.promesa; },
    async estado(urls) { let r = null; const e = evento({ data: { estado: urls }, ports: [{ postMessage: (x) => (r = x) }] }); handlers.message(e); await e.promesa; return r; },
    async pedir(url, mode = 'no-cors') { const e = evento({ request: { method: 'GET', url, mode } }); let r = null; e.respondWith = (x) => (r = x); handlers.fetch(e); return r ? await r : 'NO-INTERCEPTADO'; },
  };
}
function construir(version, archivos) {
  const d = require('path').join(require('os').tmpdir(), 'lupita-sw-build'); fs.rmSync(d, { recursive: true, force: true });
  for (const [p, c] of Object.entries(archivos)) { fs.mkdirSync(require('path').dirname(`${d}/${p}`), { recursive: true }); fs.writeFileSync(`${d}/${p}`, c); }
  require('child_process').execSync(`bash tool/web_sin_conexion.sh ${d} ${version}`);
  servidor = {}; for (const p of Object.keys(archivos)) servidor[p] = fs.readFileSync(`${d}/${p}`, 'utf8');
  return fs.readFileSync(`${d}/flutter_service_worker.js`, 'utf8');
}
let fallas = 0; const ver = (msg, ok) => { console.log((ok ? 'OK  ' : 'MAL ') + msg); if (!ok) fallas++; };
(async () => {
  const base = { 'index.html': '<html><body></body></html>', 'flutter_bootstrap.js': 'boot1', 'main.dart.js': 'app1', 'assets/fonts/MaterialIcons-Regular.otf': 'iconos',
    'canvaskit/chromium/canvaskit.wasm': 'motorA1', 'canvaskit/chromium/canvaskit.js': 'motorAjs1', 'canvaskit/skwasm.wasm': 'motorB1' };
  // 1. Primera vez con internet
  let sw = cargarSW(construir('v1', base));
  await sw.instalar();
  ver('v1: no descarga motores al instalar', !descargas.includes('canvaskit/skwasm.wasm') && !descargas.includes('canvaskit/chromium/canvaskit.wasm'));
  const usadas = ['https://app.test/canvaskit/chromium/canvaskit.wasm', 'https://app.test/canvaskit/chromium/canvaskit.js', 'https://fonts.gstatic.com/s/roboto/v32/x.woff2', 'https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js'];
  let est = await sw.estado(usadas);
  ver(`Antes de guardar lo usado: no está lista (${est.guardados} de ${est.total})`, est.listo === false && est.total === 8 && est.guardados === 4);
  // La página avisa qué usó (motor chromium + letras y Firebase de Google)
  servidor['https://fonts.gstatic.com/s/roboto/v32/x.woff2'] = 'roboto'; servidor['https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js'] = 'fb';
  await sw.mensaje(['https://app.test/canvaskit/chromium/canvaskit.wasm', 'https://app.test/canvaskit/chromium/canvaskit.js', 'https://fonts.gstatic.com/s/roboto/v32/x.woff2', 'https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js']);
  est = await sw.estado(usadas);
  ver(`Después de guardar: lista para usar sin internet (${est.guardados} de ${est.total})`, est.listo === true && est.guardados === 8);
  // 2. Sin internet: cerrar y abrir
  online = false;
  for (const [u, esperado] of [['https://app.test/', 'html'], ['https://app.test/main.dart.js', 'app1'], ['https://app.test/canvaskit/chromium/canvaskit.wasm', 'motorA1'], ['https://fonts.gstatic.com/s/roboto/v32/x.woff2', 'roboto'], ['https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js', 'fb']]) {
    const r = await sw.pedir(u, u.endsWith('/') ? 'navigate' : 'cors').catch((e) => 'ERROR ' + e.message);
    ver(`v1 sin internet abre ${u}`, r && r.body && r.body.includes(esperado));
  }
  ver('Base de datos no pasa por el trabajador', (await sw.pedir('https://firestore.googleapis.com/x')) === 'NO-INTERCEPTADO');
  // 3. Nueva versión con el motor cambiado; instala con internet
  online = true; descargas.length = 0;
  sw = cargarSW(construir('v2', { ...base, 'main.dart.js': 'app2', 'canvaskit/chromium/canvaskit.wasm': 'motorA2', 'canvaskit/chromium/canvaskit.js': 'motorAjs2', 'canvaskit/skwasm.wasm': 'motorB2' }));
  await sw.instalar();
  ver('v2: descarga el motor que el equipo usa', descargas.includes('canvaskit/chromium/canvaskit.wasm'));
  ver('v2: no descarga el motor que nunca usó', !descargas.includes('canvaskit/skwasm.wasm'));
  ver('v2: no vuelve a bajar lo que no cambió', !descargas.includes('assets/fonts/MaterialIcons-Regular.otf'));
  ver('v2: borra la versión anterior', !(await caches.keys()).includes('lupita-app-v1'));
  // 4. Sin internet con la versión nueva
  online = false;
  for (const [u, esperado] of [['https://app.test/', 'html'], ['https://app.test/main.dart.js', 'app2'], ['https://app.test/canvaskit/chromium/canvaskit.wasm', 'motorA2'], ['https://fonts.gstatic.com/s/roboto/v32/x.woff2', 'roboto']]) {
    const r = await sw.pedir(u, u.endsWith('/') ? 'navigate' : 'cors').catch((e) => 'ERROR ' + e.message);
    ver(`v2 sin internet abre ${u}`, r && r.body && r.body.includes(esperado));
  }
  console.log(fallas ? `\n${fallas} FALLAS` : '\nTODO BIEN'); process.exit(fallas ? 1 : 0);
})();
