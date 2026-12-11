import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:planta_lupita/data/pendientes.dart';

void eq(Object? a, Object? b, String m) => expect(a, b, reason: m);
Map<String, dynamic> j(Map<String, Object?> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

void main() {
  test('Sincronización: reinicios, conflictos, semilla y pendientes', () {
    // Equipo A crea un pedido y lo "sube".
    final a = Negocio.inicial();
    final pa = Pendientes();
    final d = a.usuarios.first.id;
    var antes = a.documentos();
    final c = a.agregarCliente(d, nombre: 'Lupe');
    final p = a.crearPedido(d, clienteId: c.id, pollos: 5);
    a.repartir(d, p, pollos: 5, librasPollo: 18, librasMenudencia: 0);
    pa.marcar(antes, a.documentos());
    eq(
      pa.campos['pedidos/${p.id}']!.contains(todoElDocumento),
      true,
      'pedido nuevo = completo',
    );
    final servidor = <String, Map<String, dynamic>>{};
    for (final k in List.of(pa.campos.keys)) {
      final env = pa.porEnviar(k, a.documento(k)!);
      servidor[k] = {...?servidor[k], ...j(env)};
      pa.confirmar(k, env, a.documento(k));
    }
    eq(pa.vacio, true, 'todo confirmado');

    // 1) Reinicio con copia vieja: el servidor cambió el pedido (entregado por B).
    servidor['pedidos/${p.id}'] = {
      ...servidor['pedidos/${p.id}']!,
      'entregado': true,
      'entregadoPor': 'B',
    };
    final unido = pa.fusionar(
      'pedidos/${p.id}',
      servidor['pedidos/${p.id}']!,
      a.documento('pedidos/${p.id}'),
    );
    final ref = a.pedido(p.id)!;
    a.aplicarRemoto('pedidos', p.id, unido);
    eq(a.pedido(p.id)!.entregado, true, 'copia vieja no pisa al servidor');
    eq(pa.vacio, true, 'nada que reenviar tras reinicio');
    eq(
      identical(ref, a.pedido(p.id)),
      true,
      'misma instancia (pantallas abiertas siguen válidas)',
    );

    // 2) Conflicto: A corrige peso sin conexión mientras B ya marcó entregado.
    a.pedido(p.id)!.entregado = false; // A tenía la versión sin entregar
    antes = a.documentos();
    a.pedido(p.id)!.librasPollo = 19;
    pa.marcar(antes, a.documentos());
    final env = pa.porEnviar(
      'pedidos/${p.id}',
      a.documento('pedidos/${p.id}')!,
    );
    eq(
      env.keys.toList().join(','),
      'librasPollo',
      'solo se envía el campo cambiado',
    );
    final server2 = {...servidor['pedidos/${p.id}']!, ...j(env)};
    eq(
      server2['entregado'],
      true,
      'la entrega de B se conserva en el servidor',
    );
    eq(server2['librasPollo'], 19.0, 'el peso de A también');
    final u2 = pa.fusionar(
      'pedidos/${p.id}',
      server2,
      a.documento('pedidos/${p.id}'),
    );
    a.aplicarRemoto('pedidos', p.id, u2);
    eq(a.pedido(p.id)!.entregado, true, 'A recibe la entrega de B');
    eq(a.pedido(p.id)!.librasPollo, 19.0, 'A conserva su peso');
    pa.confirmar('pedidos/${p.id}', env, a.documento('pedidos/${p.id}'));
    eq(pa.vacio, true, 'confirmado');

    // 3) Semilla: equipo nuevo con dueño semilla; la planta ya tiene dueño.
    final b = Negocio.inicial();
    eq(b.semillaId != null, true, 'semilla marcada');
    final q = b.quitarSemilla();
    eq(b.usuarios.isEmpty && q != null, true, 'semilla quitada');
    // semilla persiste en JSON
    final c2 = Negocio.inicial();
    final c3 = Negocio.desdeJson(c2.serializar());
    eq(c3.semillaId, c2.usuarios.first.id, 'semilla persiste');
    // 4) Pendientes persisten
    antes = a.documentos();
    a.cambiarPrecios(d, polloGuayzimi: 1.6, polloFuera: 1.6, menudencia: 1.5);
    pa.marcar(antes, a.documentos());
    final pr = Pendientes.fromJson(j(pa.toJson()));
    eq(
      pr.campos['config/precios']!.contains('polloGuayzimi'),
      true,
      'pendientes sobreviven reinicio',
    );
  });

  test(
    'Cobro doble sin conexión: el exceso se ve y se puede devolver o aplicar',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      final p1 = n.crearPedido(d, clienteId: c.id, pollos: 5);
      n.repartir(d, p1, pollos: 5, librasPollo: 20, librasMenudencia: 0);
      n.marcarEntregado(d, p1);
      final p2 = n.crearPedido(d, clienteId: c.id, pollos: 5);
      n.repartir(d, p2, pollos: 5, librasPollo: 20, librasMenudencia: 0);
      n.marcarEntregado(d, p2);
      // Dos equipos registran el mismo cobro de $30 sin conexión.
      for (final id in ['a', 'b']) {
        n.aplicarRemoto('pagos', id, {
          'id': id,
          'pedidoId': p1.id,
          'monto': 30.0,
          'forma': 'efectivo',
          'usuarioId': d,
          'fecha': p1.fecha,
        });
      }
      expect(n.excedenteDe(p1), 30);
      expect(n.pedidosConExcedente(), [p1]);
      n.devolverExcedente(d, p1, FormaPago.efectivo);
      // Otro equipo con el mismo estado registra la misma devolución.
      final copia = n.pagos.last;
      n.aplicarRemoto('pagos', copia.id, copia.toJson());
      n.devolverExcedente(d, p1, FormaPago.efectivo);
      expect(n.excedenteDe(p1), 0);
      expect(n.saldoDe(p1), 0);
      expect(
        n.pagosDe(p1).length,
        3,
        reason: 'cobros originales + una sola devolución',
      );
      expect(n.saldoDe(p2), 30);
    },
  );

  test('Fecha y autor del último cambio se sincronizan juntos', () {
    final a = Negocio.inicial();
    final d = a.usuarios.first.id;
    final c = a.agregarCliente(d, nombre: 'Lupe');
    final pa = Pendientes();
    final antes = a.documentos();
    // El mismo autor vuelve a editar: igual se envía fecha+autor juntos.
    a.editarCliente(
      d,
      c,
      nombre: 'Lupe M',
      telefono: '',
      zona: c.zona,
      notas: '',
      activo: true,
    );
    final campos = pa..marcar(antes, a.documentos());
    expect(campos.campos['clientes/${c.id}'], contains('ultimoCambio'));
    final doc = a.documento('clientes/${c.id}')!;
    expect(doc['ultimoCambio'], endsWith('|$d'));
    expect(doc.containsKey('modificadoPor'), isFalse);
  });

  test(
    'Saldo a favor usado en dos equipos sin conexión no se gasta dos veces',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      Pedido entregado(double libras) {
        final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
        n.repartir(d, p, pollos: 1, librasPollo: libras, librasMenudencia: 0);
        n.marcarEntregado(d, p);
        return p;
      }

      final a = entregado(4); // vale 6, paga 11 y quedan 5 a favor
      n.registrarPago(d, a, 11, FormaPago.efectivo, vueltoPendiente: 5);
      final b = entregado(4); // vale 6
      final cc = entregado(4); // vale 6
      expect(n.saldoAFavorDe(c.id), 5);
      final uno = Negocio.desdeJson(n.serializar());
      final dos = Negocio.desdeJson(n.serializar());
      expect(uno.aplicarSaldoAFavor(d, uno.pedido(b.id)!), 5);
      expect(dos.aplicarSaldoAFavor(d, dos.pedido(cc.id)!), 5);
      // Se sincronizan los cobros de los dos equipos.
      for (final x in dos.pagos) {
        if (!uno.pagos.any((y) => y.id == x.id)) {
          uno.pagos.add(Pago.fromJson(x.toJson()));
        }
      }
      final a1 = uno.pedido(a.id)!;
      expect(uno.saldoDe(a1), 0, reason: 'la entrega pagada sigue pagada');
      expect(uno.excedenteDe(a1), 0);
      expect(uno.saldoAFavorDe(c.id), 0);
      // Solo existían 5 a favor: entre las dos entregas deben 6 + 6 - 5.
      expect(
        uno.saldoDe(uno.pedido(b.id)!) + uno.saldoDe(uno.pedido(cc.id)!),
        7,
      );
      expect(uno.deudaDe(c.id), 7);
    },
  );

  test('Un saldo a favor repartido en muchas entregas se calcula rápido', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final a = n.crearPedido(d, clienteId: c.id, pollos: 1);
    n.repartir(d, a, pollos: 1, librasPollo: 4, librasMenudencia: 0);
    n.registrarPago(d, a, 106, FormaPago.efectivo, vueltoPendiente: 100);
    for (var i = 0; i < 40; i++) {
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: 1, librasMenudencia: 0);
      n.aplicarSaldoAFavor(d, p);
    }
    final reloj = Stopwatch()..start();
    expect(n.saldoAFavorDe(c.id), 40);
    expect(n.excedenteDe(a), 40);
    expect(reloj.elapsedMilliseconds, lessThan(2000));
  });

  test(
    'Dos devoluciones reales del mismo vuelto en dos equipos se conservan',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: 4, librasMenudencia: 0);
      n.registrarPago(d, p, 11, FormaPago.efectivo, vueltoPendiente: 5);
      final uno = Negocio.desdeJson(n.serializar());
      final dos = Negocio.desdeJson(n.serializar());
      uno.devolverExcedente(d, uno.pedido(p.id)!, FormaPago.efectivo);
      dos.devolverExcedente(d, dos.pedido(p.id)!, FormaPago.efectivo);
      for (final x in dos.pagos) {
        if (!uno.pagos.any((y) => y.id == x.id)) {
          uno.pagos.add(Pago.fromJson(x.toJson()));
        }
      }
      final f = hoy();
      // Salieron 10 de la caja: el efectivo lo refleja y el cliente queda
      // debiendo los 5 que recibió de más.
      expect(uno.ventas(desde: f, hasta: f).cobradoEfectivo, 1);
      expect(uno.saldoDe(uno.pedido(p.id)!), 5);
    },
  );

  test(
    'Devolución doble de un anulado: lo recibido de más queda como deuda',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: 4, librasMenudencia: 0);
      n.marcarEntregado(d, p);
      n.registrarPago(d, p, 6, FormaPago.efectivo);
      p
        ..anulado = true
        ..motivoAnulacion = 'prueba';
      final uno = Negocio.desdeJson(n.serializar());
      final dos = Negocio.desdeJson(n.serializar());
      uno.devolverExcedente(d, uno.pedido(p.id)!, FormaPago.efectivo);
      dos.devolverExcedente(d, dos.pedido(p.id)!, FormaPago.efectivo);
      for (final x in dos.pagos) {
        if (!uno.pagos.any((y) => y.id == x.id)) {
          uno.pagos.add(Pago.fromJson(x.toJson()));
        }
      }
      final pa = uno.pedido(p.id)!;
      expect(uno.saldoDe(pa), 6);
      expect(uno.deudaDe(c.id), 6);
      expect(uno.cobranza().single.value, [pa]);
      uno.registrarPago(d, pa, 6, FormaPago.efectivo);
      expect(uno.deudaDe(c.id), 0);
    },
  );

  test('El saldo a favor no vuelve en círculo al pedido de donde salió', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final m = n.agregarUsuario(
      d,
      nombre: 'M',
      rol: Rol.mantenimiento,
      pin: '1234',
    );
    final c = n.agregarCliente(d, nombre: 'Lupe');
    Pedido pedido(double libras) {
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: libras, librasMenudencia: 0);
      // El cliente entrega 20 y lo que pasa del valor queda a favor.
      n.registrarPago(
        d,
        p,
        20,
        FormaPago.efectivo,
        vueltoPendiente: p.valor < 20 ? 20 - p.valor : 0,
      );
      return p;
    }

    void valor(Pedido p, double libras) => n.corregirPedido(
      m.id,
      p,
      pollos: 1,
      librasPollo: libras,
      librasMenudencia: 0,
      precioPollo: 1,
      precioMenudencia: 1,
      motivo: 'prueba',
    );

    final a = pedido(10);
    final b = pedido(30);
    valor(a, 10);
    valor(b, 30);
    expect(n.aplicarSaldoAFavor(d, b), 10); // de A a B
    valor(a, 30);
    valor(b, 10);
    // B no puede devolverle a A el saldo que salió de A.
    expect(n.aplicarSaldoAFavor(d, a), 0);
    valor(a, 20);
    // Las cuentas siempre cuadran: dinero recibido − valor de los pedidos =
    // saldo a favor − lo que se debe en esos pedidos.
    final dinero = n.pagos
        .where((x) => x.forma != FormaPago.saldoFavor)
        .fold(0.0, (t, x) => t + x.monto);
    expect(
      n.saldoAFavorDe(c.id) - n.saldoDe(a) - n.saldoDe(b),
      closeTo(dinero - a.valor - b.valor, 0.001),
    );
  });
}
