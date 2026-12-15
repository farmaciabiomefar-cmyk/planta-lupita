// La sincronización completa contra una base de datos simulada: dos equipos
// se pasan los datos y, después de la primera vez, solo se baja lo nuevo.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/sync.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:planta_lupita/data/pendientes.dart';

class _Equipo {
  _Equipo(this.db, Negocio base)
    : negocio = Negocio.desdeJson(base.serializar());

  final FirebaseFirestore db;
  Negocio negocio;
  final pendientes = Pendientes();
  late final Sincronizador sync = Sincronizador(
    negocio: () => negocio,
    pendientes: pendientes,
    guardar: () {},
    avisar: () {},
    alQuitarSemilla: (_) {},
    alReiniciar: (_) => negocio = Negocio(),
    db: db,
  );

  void hacer(void Function(Negocio n) accion) {
    final antes = negocio.documentos();
    accion(negocio);
    pendientes.marcar(antes, negocio.documentos());
    sync.enviar();
  }
}

Future<void> _esperar() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  test('Dos equipos se sincronizan y luego solo bajan lo nuevo', () async {
    final db = FakeFirebaseFirestore();
    final base = Negocio.inicial();
    final d = base.usuarios.first.id;

    // El primer equipo sube la planta.
    final a = _Equipo(db, base);
    await a.sync.empezar();
    await _esperar();
    expect(a.pendientes.vacio, isTrue, reason: 'todo enviado');
    final usuarios = await db.collection('usuarios').get();
    expect(
      usuarios.docs.single.data()[Sincronizador.campoMarca],
      isA<Timestamp>(),
    );

    // El segundo equipo (vacío) se conecta y baja todo una vez.
    final b = _Equipo(db, Negocio.inicial());
    await b.sync.empezar();
    await _esperar();
    expect(b.negocio.usuarios.map((u) => u.id), contains(d));
    expect(b.pendientes.marcas.keys, containsAll(Negocio.colecciones));

    // A crea un cliente y un pedido: B los recibe por la escucha.
    late Cliente c;
    a.hacer((n) {
      c = n.agregarCliente(d, nombre: 'Doña Lupe');
      n.crearPedido(d, clienteId: c.id, pollos: 7);
    });
    await _esperar();
    expect(b.negocio.cliente(c.id)?.nombre, 'Doña Lupe');
    expect(b.negocio.pedidos, hasLength(1));

    // B cobra; A lo recibe.
    final pB = b.negocio.pedidos.single;
    b.hacer((n) {
      n.repartir(d, pB, pollos: 7, librasPollo: 24, librasMenudencia: 0);
      n.marcarEntregado(d, pB);
      n.registrarPago(d, pB, 36, FormaPago.efectivo);
    });
    await _esperar();
    final pA = a.negocio.pedido(pB.id)!;
    expect(pA.valor, 36);
    expect(a.negocio.saldoDe(pA), 0);

    // Lo que el tercer equipo tenía guardado antes del documento viejo.
    final guardadoC3 = a.negocio.serializar();
    final marcasC3 = Map.of(a.pendientes.marcas);

    // Un documento viejo que nadie tocó en mucho tiempo (marca de 2025).
    await db.collection('clientes').doc('viejo').set({
      'id': 'viejo',
      'nombre': 'Cliente viejo',
      'zona': 'guayzimi',
      Sincronizador.campoMarca: Timestamp.fromDate(DateTime(2025)),
    });

    final consultaA = await db
        .collection('clientes')
        .where(
          Sincronizador.campoMarca,
          isGreaterThan: Timestamp.fromDate(DateTime(2026)),
        )
        .get();
    expect(
      consultaA.docs.map((x) => x.id),
      isNot(contains('viejo')),
      reason: 'la base simulada filtra por la marca',
    );

    // Un tercer equipo que ya se había sincronizado reanuda: solo pide lo
    // que cambió desde su marca, no los documentos viejos sin cambios.
    await a.sync.detener();
    final c3 = _Equipo(db, Negocio.desdeJson(guardadoC3))
      ..pendientes.yaSincronizo = true;
    // Su última sincronización fue después de que existiera ese documento.
    final ahora = DateTime.now().millisecondsSinceEpoch;
    for (final col in Negocio.colecciones) {
      c3.pendientes.marcas[col] = ahora;
    }
    expect(marcasC3.keys, containsAll(Negocio.colecciones));
    await c3.sync.empezar();
    await _esperar();
    expect(
      c3.negocio.cliente('viejo'),
      isNull,
      reason: 'no vuelve a bajar lo viejo',
    );
    // Un cambio nuevo de B sí le llega.
    b.hacer((n) => n.agregarCliente(d, nombre: 'Rosa'));
    await _esperar();
    expect(c3.negocio.clientes.map((x) => x.nombre), contains('Rosa'));
    // Y un equipo nuevo (sin marcas) sí baja todo, incluido lo viejo.
    final nuevo = _Equipo(db, Negocio.inicial());
    await nuevo.sync.empezar();
    await _esperar();
    expect(nuevo.negocio.cliente('viejo')?.nombre, 'Cliente viejo');
    await nuevo.sync.detener();
    await b.sync.detener();
    await c3.sync.detener();
  });

  test('Reinicio de la planta: los equipos se limpian y no resucitan '
      'los datos borrados', () async {
    final db = FakeFirebaseFirestore();
    final base = Negocio.inicial();
    final d = base.usuarios.first.id;
    final c = base.agregarCliente(d, nombre: 'Doña Lupe');
    base.crearPedido(d, clienteId: c.id, pollos: 7);

    // Equipo A sube todo y queda escuchando.
    final a = _Equipo(db, base);
    await a.sync.empezar();
    await _esperar();
    expect((await db.collection('pedidos').get()).docs, hasLength(1));

    // Equipo B tiene una copia vieja con el pedido y nunca bajó marcas
    // (el caso peligroso: subiría "lo que solo existe en este equipo").
    final b = _Equipo(db, base)..pendientes.yaSincronizo = true;
    // Sin señal, corrige el teléfono de un cliente (los clientes se conservan).
    b.hacer((n) {
      final cl = n.clientes.firstWhere((x) => x.id == c.id);
      n.editarCliente(
        d,
        cl,
        nombre: cl.nombre,
        telefono: '0991234567',
        zona: cl.zona,
        notas: cl.notas,
        activo: cl.activo,
      );
    });

    // En la planta se borran los pedidos y se marca el reinicio.
    for (final doc in (await db.collection('pedidos').get()).docs) {
      await doc.reference.delete();
    }
    await db.collection('config').doc('reinicio').set({
      'id': 'r1',
      Sincronizador.campoMarca: FieldValue.serverTimestamp(),
    });
    await _esperar();

    // A, que estaba abierto, se limpia solo y conserva clientes y usuarios.
    await _esperar();
    expect(a.negocio.pedidos, isEmpty);
    expect(a.negocio.cliente(c.id)?.nombre, 'Doña Lupe');
    expect(a.negocio.usuario(d), isNotNull);
    expect(a.pendientes.reinicio, 'r1');

    // B se abre después: se limpia antes de subir nada.
    await b.sync.empezar();
    await _esperar();
    expect(b.negocio.pedidos, isEmpty);
    expect(b.negocio.cliente(c.id)?.nombre, 'Doña Lupe');
    expect(b.pendientes.reinicio, 'r1');
    expect(
      (await db.collection('pedidos').get()).docs,
      isEmpty,
      reason: 'ningún equipo vuelve a subir lo borrado',
    );

    // Lo nuevo después del reinicio sí se sincroniza normal.
    b.hacer((n) => n.crearPedido(d, clienteId: c.id, pollos: 3));
    await _esperar();
    expect((await db.collection('pedidos').get()).docs, hasLength(1));
    expect(a.negocio.pedidos.single.pollos, 3);
  });

  test('Lo registrado sin señal después del reinicio no se pierde', () async {
    final db = FakeFirebaseFirestore();
    final base = Negocio.inicial();
    final d = base.usuarios.first.id;
    final c = base.agregarCliente(d, nombre: 'Doña Lupe');
    final c2 = base.agregarCliente(d, nombre: 'Cliente que se da de baja');
    final viejo = base.crearPedido(d, clienteId: c.id, pollos: 7)
      ..creado = DateTime.now().subtract(const Duration(days: 3));
    // Un pedido viejo que se corrigió mientras se hacía la copia: el
    // reinicio lo conserva a propósito y se sigue viendo.
    final guardado = base.crearPedido(d, clienteId: c.id, pollos: 2)
      ..creado = DateTime.now().subtract(const Duration(days: 3));
    final a = _Equipo(db, base);
    await a.sync.empezar();
    await _esperar();

    // Celular B: tenía los datos viejos y se quedó sin señal.
    final b = _Equipo(db, base)..pendientes.yaSincronizo = true;
    // Sin señal, corrige el teléfono de un cliente (los clientes se conservan).
    b.hacer((n) {
      final cl = n.clientes.firstWhere((x) => x.id == c.id);
      n.editarCliente(
        d,
        cl,
        nombre: cl.nombre,
        telefono: '0991234567',
        zona: cl.zona,
        notas: cl.notas,
        activo: cl.activo,
      );
      // Y da de baja a otro cliente.
      n.eliminarCliente(d, n.clientes.firstWhere((x) => x.id == c2.id));
    });

    // Reinicio en la planta.
    for (final doc in (await db.collection('pedidos').get()).docs) {
      if (doc.id != guardado.id) await doc.reference.delete();
    }
    final cuando = DateTime.now();
    await db.collection('config').doc('reinicio').set({
      'id': 'r2',
      'cuando': cuando.toUtc().toIso8601String(),
      'conservados': ['pedidos/${guardado.id}'],
      Sincronizador.campoMarca: FieldValue.serverTimestamp(),
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Sin señal, B registra una venta real (después del reinicio).
    late Pedido nuevo;
    b.hacer((n) => nuevo = n.crearPedido(d, clienteId: c.id, pollos: 4));

    // Vuelve la señal: B se limpia de lo viejo pero conserva la venta nueva.
    await b.sync.empezar();
    await _esperar();
    expect(b.negocio.pedido(viejo.id), isNull);
    expect(b.negocio.pedido(nuevo.id)?.pollos, 4);
    final enPlanta = (await db.collection('pedidos').get()).docs;
    expect(enPlanta.map((x) => x.id).toSet(), {nuevo.id, guardado.id});
    expect(b.negocio.pedido(guardado.id)?.pollos, 2);
    final cl = (await db.collection('clientes').doc(c.id).get()).data()!;
    expect(cl['telefono'], '0991234567');
    final baja = (await db.collection('clientes').doc(c2.id).get()).data()!;
    expect(baja['eliminado'], true);
    expect(
      b.negocio.clientes.firstWhere((x) => x.id == c.id).nombre,
      'Doña Lupe',
    );

    // Un celular con la app vieja vuelve a subir un pedido borrado: se ignora.
    final reSubido = Map<String, dynamic>.from(viejo.toJson())
      ..[Sincronizador.campoMarca] = FieldValue.serverTimestamp();
    await db.collection('pedidos').doc(viejo.id).set(reSubido);
    await _esperar();
    expect(b.negocio.pedido(viejo.id), isNull);
    expect(b.negocio.pedido(nuevo.id)?.pollos, 4);

    // Un celular nuevo (nunca conectado) no sube su usuario de ejemplo.
    final antes = (await db.collection('usuarios').get()).size;
    final nuevoCel = _Equipo(db, Negocio.inicial());
    await nuevoCel.sync.empezar();
    await _esperar();
    expect((await db.collection('usuarios').get()).size, antes);
  });
}
