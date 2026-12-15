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

  // Hasta 3 intentos: si un celular guarda algo mientras se copia, el
  // borrado no se aplica (nada) y se vuelve a copiar todo.
  for (let intento = 1; intento <= 3; intento++) {
    if (await copiarYBorrar(db, intento)) return;
    await new Promise((r) => setTimeout(r, 5000));
  }
  console.log('Hubo cambios en cada intento: NO se borró nada. Vuelve a correrlo más tarde.');
  process.exit(1);
}

async function copiarYBorrar(db, intento) {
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
    versiones[col] = q.docs.map((d) => ({ ref: d.ref, cuando: d.updateTime, datos: d.data() }));
    console.log(`Intento ${intento} · copia: ${col} = ${q.size} documentos`);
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

  // 2. Borrado y aviso, TODO JUNTO en una sola operación: o se hace completo
  // o no se hace nada. Cada documento se borra solo si sigue igual a su
  // copia; si un celular cambió o agregó algo mientras tanto, no se borra
  // nada y se vuelve a empezar (así nada sin respaldo se pierde y no quedan
  // pedidos sin sus cobros).
  const aBorrar = [];
  for (const col of BORRAR_TODO) aBorrar.push(...versiones[col]);
  aBorrar.push(...versiones.clientes.filter((v) => v.datos.eliminado === true));
  // ¿Apareció algo nuevo después de la copia? Entonces tampoco se borra.
  for (const col of BORRAR_TODO) {
    const ahora = await db.collection(col).get();
    if (ahora.size !== versiones[col].length) {
      console.log(`Intento ${intento}: ${col} cambió durante la copia; se repite.`);
      return false;
    }
  }
  if (aBorrar.length + 1 > 500) {
    console.log(`Son ${aBorrar.length} documentos: más de lo que se borra de una vez. No se borró nada.`);
    process.exit(1);
  }
  const lote = db.batch();
  for (const v of aBorrar) lote.delete(v.ref, { lastUpdateTime: v.cuando });
  const id = String(Date.now());
  lote.set(db.collection('config').doc('reinicio'), {
    id,
    cuando: new Date().toISOString(),
    respaldo: idCopia,
    conservados: [],
    _mod: admin.firestore.FieldValue.serverTimestamp(),
  });
  try {
    await lote.commit();
  } catch (e) {
    console.log(`Intento ${intento}: algo cambió al borrar (${e.message}); no se borró nada, se repite.`);
    return false;
  }
  for (const col of BORRAR_TODO) console.log(`Borrados: ${col} = ${versiones[col].length}`);
  console.log(`Borrados: clientes eliminados = ${aBorrar.length - BORRAR_TODO.reduce((t, c) => t + versiones[c].length, 0)}`);
  console.log(`Reinicio marcado (${id}). Listo.`);
  return true;
}

main().catch((e) => {
  console.error('Error:', e.message);
  process.exit(1);
});
