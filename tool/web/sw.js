// Trabajador sin conexión de Planta Lupita (versión web).
// Guarda la app en el equipo para que abra aunque no haya internet:
// - Los archivos de la app se guardan por versión (__VERSION__).
// - Lo que se baja de Google (motor gráfico, letras, Firebase) se guarda
//   aparte y se reutiliza entre versiones.
// - Las conexiones con la base de datos nunca pasan por aquí.
const VERSION = '__VERSION__';
const ARCHIVOS = __ARCHIVOS__; // ruta -> huella del contenido
const PRECARGA = __PRECARGA__; // rutas que se guardan al instalar
const CACHE = 'lupita-app-' + VERSION;
const EXTERNOS = 'lupita-externos';
const BASE = new URL(self.registration.scope);

const clave = (ruta) => new URL(ruta + '?h=' + ARCHIVOS[ruta], BASE).href;

async function copiarODescargar(cache, ruta, viejas, descargar) {
  const k = clave(ruta);
  if (await cache.match(k)) return;
  for (const v of viejas) {
    const r = await (await caches.open(v)).match(k);
    if (r) return cache.put(k, r);
  }
  if (!descargar) return;
  const r = await fetch(new Request(new URL(ruta, BASE).href, { cache: 'reload' }));
  if (!r.ok) throw new Error('No se pudo guardar ' + ruta);
  await cache.put(k, r);
}

self.addEventListener('install', (e) => {
  e.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    const viejas = (await caches.keys()).filter(
      (k) => k.startsWith('lupita-app-') && k !== CACHE,
    );
    // Variantes del motor gráfico que este equipo ya usaba (con cualquier
    // versión): se guardan también, para que la versión nueva abra sin
    // internet. Las que nunca usó no se descargan.
    const usadas = new Set();
    for (const v of viejas) {
      for (const req of await (await caches.open(v)).keys()) {
        usadas.add(rutaDe(new URL(req.url)));
      }
    }
    // Lo esencial y lo que el equipo usaba se descarga (o se copia si una
    // versión anterior ya lo tenía con el mismo contenido) ANTES de activar.
    const necesarias = Object.keys(ARCHIVOS).filter(
      (r) => PRECARGA.includes(r) || usadas.has(r),
    );
    await Promise.all(necesarias.map((r) => copiarODescargar(cache, r, viejas, true)));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    for (const k of await caches.keys()) {
      if (k.startsWith('lupita-app-') && k !== CACHE) await caches.delete(k);
    }
    await self.clients.claim();
  })());
});

function rutaDe(url) {
  let r = decodeURIComponent(url.pathname.slice(BASE.pathname.length));
  if (r === '') r = 'index.html';
  return r;
}

const esExterno = (u) =>
  u.hostname === 'www.gstatic.com' || u.hostname === 'fonts.gstatic.com';

async function guardarExterno(url) {
  const cache = await caches.open(EXTERNOS);
  if (await cache.match(url)) return;
  let r = await fetch(url).catch(() => null);
  if (!r || !(r.ok || r.type === 'opaque')) return;
  await cache.put(url, r);
}

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin === BASE.origin) {
    let ruta = rutaDe(url);
    if (ruta === 'app_version.txt' || ruta.startsWith('flutter_service_worker')) {
      return; // siempre de internet
    }
    if (!(ruta in ARCHIVOS)) {
      if (req.mode !== 'navigate') return;
      ruta = 'index.html';
    }
    e.respondWith((async () => {
      const cache = await caches.open(CACHE);
      const guardado = await cache.match(clave(ruta));
      if (guardado) return guardado;
      const r = await fetch(req);
      if (r.ok && url.search === '') cache.put(clave(ruta), r.clone());
      return r;
    })());
    return;
  }
  if (esExterno(url)) {
    e.respondWith((async () => {
      const cache = await caches.open(EXTERNOS);
      const guardado = await cache.match(req.url);
      if (guardado) return guardado;
      const r = await fetch(req);
      if (r.ok || r.type === 'opaque') cache.put(req.url, r.clone());
      return r;
    })());
  }
  // Base de datos, inicio de sesión, etc.: directo a internet.
});

// La página pregunta si ya está todo guardado para abrir sin internet.
// Responde cuántos archivos necesarios ya están guardados y cuántos son.
async function estado(urls) {
  const cache = await caches.open(CACHE);
  const ext = await caches.open(EXTERNOS);
  const necesarios = new Set(PRECARGA.map(clave));
  const externos = new Set();
  for (const u of urls) {
    try {
      const url = new URL(u);
      if (url.origin === BASE.origin) {
        const ruta = rutaDe(url);
        if (ruta in ARCHIVOS) necesarios.add(clave(ruta));
      } else if (esExterno(url)) {
        externos.add(u);
      }
    } catch (_) {}
  }
  let guardados = 0;
  for (const k of necesarios) if (await cache.match(k)) guardados++;
  for (const u of externos) if (await ext.match(u)) guardados++;
  const total = necesarios.size + externos.size;
  return { listo: guardados === total, guardados, total, version: VERSION };
}

// La página avisa qué archivos usó (la primera vez todavía no pasaban por
// aquí) para guardarlos también.
self.addEventListener('message', (e) => {
  if (e.data && e.data.estado && e.ports && e.ports[0]) {
    const puerto = e.ports[0];
    e.waitUntil(
      estado(e.data.estado)
        .then((r) => puerto.postMessage(r))
        .catch(() => puerto.postMessage({ listo: false, guardados: 0, total: 0 })),
    );
    return;
  }
  const urls = (e.data && e.data.guardar) || [];
  e.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    for (const u of urls) {
      try {
        const url = new URL(u);
        if (url.origin === BASE.origin) {
          const ruta = rutaDe(url);
          if (ruta in ARCHIVOS) await copiarODescargar(cache, ruta, [], true);
        } else if (esExterno(url)) {
          await guardarExterno(u);
        }
      } catch (_) {}
    }
  })());
});
