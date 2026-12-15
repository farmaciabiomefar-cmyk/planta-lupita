// Deja la planta en cero para empezar a trabajar de verdad.
//
// Conserva: usuarios (con su PIN y puesto), clientes (menos los eliminados),
// precios y ajustes. Borra: pedidos, cobros, movimientos (pollos vivos,
// faenamiento, cargas, sobrantes), historial y proveedores.
//
// ANTES de borrar guarda una copia completa de todo en la colección
// "respaldos" de la misma base de datos (privada de la planta). Después
// marca config/reinicio para que cada equipo se limpie solo y no vuelva a
// subir lo borrado. Solo corre con CONFIRMAR=BORRAR.

const admin = require('firebase-admin');

const BORRAR_TODO = ['pedidos', 'pagos', 'movimientos', 'historial', 'proveedores'];
const TODAS = ['usuarios', 'clientes', 'proveedores', 'movimientos', 'pedidos', 'pagos', 'historial', 'config'];

async function main() {
  const modo = process.env.CONFIRMAR;
  if (modo !== 'BORRAR' && modo !== 'PROBAR') {
    console.log('No se hizo nada: escribe BORRAR para confirmar (o PROBAR para solo contar).');
    process.exit(1);
  }
  const cuenta = JSON.parse(process.env.SA);
  admin.initializeApp({ credential: admin.credential.cert(cuenta) });
  const db = admin.firestore();

  if (modo === 'PROBAR') {
    // Solo cuenta y prueba que se puede escribir una copia. No borra nada.
    for (const col of TODAS) {
      const q = await db.collection(col).get();
      const extra = col === 'clientes'
        ? ` (eliminados: ${q.docs.filter((d) => d.data().eliminado === true).length})`
        : '';
      console.log(`${col}: ${q.size}${extra}`);
    }
    const r = await db.collection('config').doc('reinicio').get();
    console.log(`config/reinicio: ${r.exists ? JSON.stringify(r.data().id) : 'no existe'}`);
    await db.collection('respaldos').doc('prueba').set({ creado: new Date().toISOString() });
    console.log('Escritura de prueba en respaldos: OK. No se borró nada.');
    return;
  }

  // 1. Copia completa (Timestamps como texto ISO).
  const copia = {};
  const versiones = {};
  for (const col of TODAS) {
    const q = await db.collection(col).get();
    copia[col] = q.docs.map((d) => {
      const datos = {};
      for (const [k, v] of Object.entries(d.data())) {
        datos[k] = v && typeof v.toDate === 'function' ? v.toDate().toISOString() : v;
      }
      return { id: d.id, ...datos };
    });
    // Versión exacta copiada de cada documento: solo se borra esa versión.
    versiones[col] = q.docs.map((d) => ({ ref: d.ref, cuando: d.updateTime, datos: d.data() }));
    console.log(`Copia: ${col} = ${q.size} documentos`);
  }
  const texto = JSON.stringify(copia);
  const idCopia = new Date().toISOString().replace(/[:.]/g, '-');
  // Firestore admite hasta ~1 MB por documento: se parte en pedazos.
  const pedazo = 900000;
  const partes = Math.ceil(texto.length / pedazo);
  for (let i = 0; i < partes; i++) {
    await db.collection('respaldos').doc(`${idCopia}_${i + 1}de${partes}`).set({
      creado: new Date().toISOString(),
      parte: i + 1,
      partes,
      datos: texto.slice(i * pedazo, (i + 1) * pedazo),
    });
  }
  // Se comprueba que la copia quedó completa antes de borrar nada.
  let leido = '';
  for (let i = 0; i < partes; i++) {
    const d = await db.collection('respaldos').doc(`${idCopia}_${i + 1}de${partes}`).get();
    leido += d.data().datos;
  }
  if (leido !== texto) {
    console.log('La copia no quedó igual: no se borra nada.');
    process.exit(1);
  }
  console.log(`Copia guardada en respaldos/${idCopia} (${partes} parte(s), ${texto.length} caracteres)`);

  // 2. Borrado. Solo se borra lo que está en la copia y SIN cambios desde
  // entonces: si un celular guardó algo mientras se copiaba, eso se queda
  // (nada que no esté respaldado se pierde).
  const conservadosTodos = [];
  const borradosRutas = new Set();
  async function borrar(lista) {
    let borrados = 0;
    let conservados = 0;
    for (const v of lista) {
      try {
        await v.ref.delete({ lastUpdateTime: v.cuando });
        borrados++;
        borradosRutas.add(v.ref.path);
      } catch (e) {
        conservados++;
        conservadosTodos.push(v.ref.path);
        console.log(`Se conserva ${v.ref.path}: cambió después de la copia`);
      }
    }
    return `${borrados} (conservados por cambios recientes: ${conservados})`;
  }
  for (const col of BORRAR_TODO) {
    let lista = versiones[col];
    if (col === 'pagos') {
      // Un cobro solo se borra si su pedido se borró. Si el pedido sigue
      // (cambió o se creó durante la copia), el cobro se queda con él: si no,
      // el pedido aparecería como debido y se cobraría dos veces.
      lista = lista.filter((v) => {
        if (borradosRutas.has(`pedidos/${v.datos.pedidoId}`)) return true;
        conservadosTodos.push(v.ref.path);
        return false;
      });
    }
    console.log(`Borrados: ${col} = ${await borrar(lista)}`);
  }
  const eliminados = versiones.clientes.filter((v) => v.datos.eliminado === true);
  console.log(`Borrados: clientes eliminados = ${await borrar(eliminados)}`);

  // Lo conservado se agrega a la copia (con su versión nueva), un documento
  // por registro, y se avisa a los equipos para que lo sigan mostrando. Si
  // esto falla, igual se publica el aviso de reinicio (paso 3).
  for (const ruta of conservadosTodos) {
    try {
      const datos = (await db.doc(ruta).get()).data() || {};
      await db.collection('respaldos').doc(`${idCopia}_conservado_${ruta.replace('/', '_')}`).set({
        creado: new Date().toISOString(),
        ruta,
        datos: JSON.stringify(datos, (k, v) =>
          v && typeof v.toDate === 'function' ? v.toDate().toISOString() : v),
      });
    } catch (e) {
      console.log(`No se pudo copiar ${ruta} (sigue en la planta): ${e.message}`);
    }
  }

  // 3. Aviso a los equipos: se limpian solos y bajan todo de nuevo.
  // Se reintenta: sin este aviso, un celular viejo volvería a subir lo borrado.
  const id = String(Date.now());
  for (let intento = 1; ; intento++) {
    try {
      await db.collection('config').doc('reinicio').set({
        id,
        cuando: new Date().toISOString(),
        respaldo: idCopia,
        conservados: conservadosTodos,
        _mod: admin.firestore.FieldValue.serverTimestamp(),
      });
      break;
    } catch (e) {
      console.log(`Aviso de reinicio, intento ${intento} falló: ${e.message}`);
      if (intento >= 10) throw e;
      await new Promise((r) => setTimeout(r, 3000 * intento));
    }
  }
  console.log(`Reinicio marcado (${id}). Listo.`);
}

main().catch((e) => {
  console.error('Error:', e.message);
  process.exit(1);
});
