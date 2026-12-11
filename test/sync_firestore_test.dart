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
}
