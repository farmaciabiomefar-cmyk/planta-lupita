import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/formato.dart';
import 'package:planta_lupita/core/calculos.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';

void eq(Object? a, Object? b, String m) => expect(a, b, reason: m);

void main() {
  test('Cálculos y reglas de cobro de la Planta Lupita', () {
    eq(
      valorPedido(
        librasPollo: 24,
        librasMenudencia: 0,
        precioPollo: 1.55,
        precioMenudencia: 1.5,
      ),
      37.2,
      '24 lb fuera',
    );
    eq(
      valorPedido(
        librasPollo: 24,
        librasMenudencia: 2,
        precioPollo: 1.50,
        precioMenudencia: 1.5,
      ),
      39.0,
      'guayzimi + menudencia',
    );
    eq(vuelto(40, 26.40), 13.6, 'vuelto');
    eq(saldoTrasPago(40.50, 20), 20.5, 'abono');
    eq(saldoTrasPago(10, 20), 0.0, 'saldo no negativo');
    eq(stockVivo(ingresados: 200, faenados: 86, bajas: 2), 112, 'stock vivo');

    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final r1 = n.agregarUsuario(
      d,
      nombre: 'Rep 1',
      rol: Rol.repartidor,
      pin: '1111',
      zona: Zona.guayzimi,
    );
    final lupe = n.agregarCliente(d, nombre: 'Doña Lupe', zona: Zona.guayzimi);
    final mina = n.agregarCliente(d, nombre: 'Mina Armendi', zona: Zona.fuera);
    n.registrarMovimiento(d, TipoMovimiento.carga, 86);
    final lunes = n.crearPedido(
      d,
      clienteId: lupe.id,
      pollos: 10,
      fecha: '2026-12-07',
    );
    n.repartir(
      d,
      lunes,
      pollos: 10,
      librasPollo: 27,
      librasMenudencia: 0,
      repartidorId: r1.id,
    );
    eq(lunes.valor, 40.5, 'lunes 27 lb x 1.50');
    n.registrarPago(r1.id, lunes, 20, FormaPago.efectivo);
    n.marcarEntregado(r1.id, lunes);
    eq(n.estadoDe(lunes), EstadoCobro.abono, 'lunes abono');
    eq(n.saldoDe(lunes), 20.5, 'lunes saldo');
    final martes = n.crearPedido(d, clienteId: lupe.id, pollos: 10);
    n.repartir(
      d,
      martes,
      pollos: 10,
      librasPollo: 30,
      librasMenudencia: 0,
      repartidorId: r1.id,
    );
    eq(
      n.registrarPago(r1.id, martes, 100, FormaPago.transferencia),
      45.0,
      'aplica solo saldo',
    );
    eq(n.estadoDe(martes), EstadoCobro.pagado, 'martes pagado');
    eq(n.deudaDe(lupe.id), 20.5, 'sigue debiendo lunes');
    // Transferencia de más: la diferencia queda a favor del cliente.
    eq(n.saldoAFavorDe(lupe.id), 55.0, 'transferido de más a favor');
    final m = n.crearPedido(d, clienteId: mina.id, pollos: 15);
    n.repartir(
      d,
      m,
      pollos: 15,
      librasPollo: 24,
      librasMenudencia: 0,
      repartidorId: r1.id,
    );
    eq(m.precioPollo, 1.55, 'precio fuera');
    n.corregirPeso(r1.id, m, 25);
    eq(m.librasOriginales, 24.0, 'peso original guardado');
    eq(m.valor, 38.75, 'valor recalculado');
    eq(n.diferenciaDelDia(hoy()), 86 - 25, 'sobrantes');
    final n2 = Negocio.desdeJson(n.serializar());
    eq(n2.deudaDe(lupe.id), 20.5, 'persistencia deuda');
    eq(n2.pedidos.length, 3, 'persistencia pedidos');
    eq(
      n.importarClientes(
        d,
        'Tienda Juan; 0991; fuera\nDoña Lupe;;\n\nPollos Ana,0987,guayzimi',
      ),
      2,
      'importar clientes',
    );
    eq(n.cliente(n.clientes.last.id)!.nombre, 'Pollos Ana', 'importado');
    final v = n.ventas(desde: '2026-12-01', hasta: '2026-12-31');
    // 20 en efectivo + los 100 que llegaron por transferencia.
    eq(v.cobrado, 120.0, 'cobrado total');
    expect(n.historial, isNotEmpty);
    final prov = n.agregarProveedor(d, nombre: 'Granja Uno', telefono: '0991');
    final antes = n.historial.length;
    n.editarProveedor(d, prov, nombre: 'Granja 1', telefono: '0992');
    eq(prov.nombre, 'Granja 1', 'proveedor editado');
    eq(n.historial.length, antes + 1, 'edición de proveedor en historial');
    eq(n.historial.last.antes, 'Granja Uno, 0991', 'valor anterior guardado');

    // Sobrantes: 86 cargados, 25 asignados hoy -> 61 sobran.
    final so = n.sobrantesDe(hoy());
    eq(so.disponibles, 61, 'sobrantes disponibles');
    n.registrarSobrante(d, 6, destinoFrio);
    eq(n.sobrantesDe(hoy()).disponibles, 55, 'refrigerados salen del camión');
    n.registrarSobrante(d, 55, destinoVenta);
    eq(n.sobrantesDe(hoy()).sinDestino, 0, 'sin destino agotado');
    expect(() => n.registrarSobrante(d, 1, destinoVenta), throwsArgumentError);
    expect(() => n.registrarSobrante(d, 56, destinoFrio), throwsArgumentError);

    // Historial de cliente guarda todos los campos.
    final juan = n.clientes.firstWhere((c) => c.nombre == 'Tienda Juan');
    n.editarCliente(
      d,
      juan,
      nombre: 'Tienda Juan',
      telefono: '0999',
      zona: Zona.fuera,
      notas: '',
      activo: false,
    );
    expect(n.historial.last.antes, contains('teléfono: 0991'));
    expect(n.historial.last.despues, contains('desactivado'));

    // Refrigerados también se descuentan en el reparto del distribuidor.
    eq(n.diferenciaDelDia(hoy()), 55, 'diferencia descuenta refrigerados');

    // Ajustes: el historial guarda impresora y campos de etiqueta.
    n.guardarAjustes(
      d,
      Ajustes(impresoraModelo: 'Modelo X', etiqueta: {'qr': false}),
    );
    expect(n.historial.last.antes, contains('impresora: —'));
    expect(n.historial.last.despues, contains('impresora: Modelo X'));
    expect(n.historial.last.despues, isNot(contains('Código QR')));
  });

  test('El peso se muestra con todos sus decimales', () {
    expect(lb(24), '24 lb');
    expect(lb(24.5), '24.5 lb');
    expect(lb(24.25), '24.25 lb');
  });

  test('PIN temporal: se exige cambiarlo y el dueño puede resetearlo', () {
    final n = Negocio.inicial();
    final dueno = n.usuarios.first;
    expect(n.debeCambiarPin(dueno), isTrue, reason: 'PIN 1234 inicial');
    final r = n.agregarUsuario(
      dueno.id,
      nombre: 'Rep',
      rol: Rol.repartidor,
      pin: '4455',
    );
    expect(n.debeCambiarPin(r), isTrue, reason: 'PIN puesto por el dueño');
    expect(n.errorPinNuevo(r, '1234'), isNotNull);
    expect(n.errorPinNuevo(r, '4455'), isNotNull);
    expect(n.errorPinNuevo(r, '12a4'), isNotNull);
    n.cambiarMiPin(r, '7788');
    expect(n.debeCambiarPin(r), isFalse);
    expect(n.historial.last.antes, isEmpty, reason: 'el PIN no se guarda');
    n.editarUsuario(
      dueno.id,
      r,
      nombre: 'Rep',
      rol: Rol.repartidor,
      pin: '1111',
      zona: null,
      activo: true,
    );
    expect(n.debeCambiarPin(r), isTrue, reason: 'reseteo por el dueño');
    n.cambiarMiPin(dueno, '9090');
    n.editarUsuario(
      dueno.id,
      dueno,
      nombre: 'Jefe',
      rol: Rol.dueno,
      pin: '9090',
      zona: null,
      activo: true,
    );
    expect(n.debeCambiarPin(dueno), isFalse);
  });

  test('Mantenimiento corrige un pedido entregado con historial', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final m = n.agregarUsuario(
      d,
      nombre: 'Mantenimiento',
      rol: Rol.mantenimiento,
      pin: '1234',
    );
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final p = n.crearPedido(d, clienteId: c.id, pollos: 5);
    n.repartir(d, p, pollos: 5, librasPollo: 20, librasMenudencia: 0);
    n.marcarEntregado(d, p);
    n.corregirPedido(
      m.id,
      p,
      pollos: 5,
      librasPollo: 21,
      librasMenudencia: 1,
      precioPollo: 1.5,
      precioMenudencia: 1.5,
      motivo: 'error de balanza',
    );
    expect(p.valor, 33);
    expect(n.historial.last.que, contains('error de balanza'));
    expect(n.historial.last.antes, contains('20.0 lb'));
  });

  test(
    'Solo Mantenimiento gestiona ese rol; el dueño solo crea el primero',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final carg = n.agregarUsuario(
        d,
        nombre: 'Cargador',
        rol: Rol.cargador,
        pin: '1234',
      );
      expect(
        () => n.agregarUsuario(
          carg.id,
          nombre: 'X',
          rol: Rol.mantenimiento,
          pin: '1234',
        ),
        throwsStateError,
      );
      final m = n.agregarUsuario(
        d,
        nombre: 'Mant',
        rol: Rol.mantenimiento,
        pin: '1234',
      );
      final historial = n.historial.length;
      expect(
        () => n.agregarUsuario(
          d,
          nombre: 'Otro',
          rol: Rol.mantenimiento,
          pin: '1234',
        ),
        throwsStateError,
      );
      expect(
        () => n.editarUsuario(
          d,
          m,
          nombre: 'Mant',
          rol: Rol.cargador,
          pin: '1234',
          activo: false,
        ),
        throwsStateError,
      );
      expect(
        () => n.editarUsuario(
          d,
          carg,
          nombre: 'Cargador',
          rol: Rol.mantenimiento,
          pin: '1234',
          activo: true,
        ),
        throwsStateError,
      );
      expect(n.historial.length, historial);
      expect(m.activo, isTrue);
      final m2 = n.agregarUsuario(
        m.id,
        nombre: 'Mant 2',
        rol: Rol.mantenimiento,
        pin: '1234',
      );
      expect(m2.rol, Rol.mantenimiento);
    },
  );

  test('Anular pedido: no se borra, deja de contar y queda en historial', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Prueba');
    final p = n.crearPedido(
      d,
      clienteId: c.id,
      pollos: 56,
      librasMenudencia: 5,
    );
    final f = p.fecha;
    expect(n.asignadosDelDia(f), 56);
    n.anularPedido(d, p, 'pedido de prueba');
    expect(n.pedidos, contains(p));
    expect(p.anulado, isTrue);
    expect(n.asignadosDelDia(f), 0);
    expect(n.pedidosDe(f), isEmpty);
    expect(n.ventas(desde: f, hasta: f).pedidos, 0);
    expect(n.historial.last.que, contains('anulado'));
    expect(
      () => n.repartir(d, p, pollos: 1, librasPollo: 1, librasMenudencia: 0),
      throwsStateError,
    );
    expect(n.errorAnular(p), isNotNull);
    final copia = Negocio.desdeJson(n.serializar());
    expect(copia.pedido(p.id)!.anulado, isTrue);
    // Con cobros no se anula.
    final q = n.crearPedido(d, clienteId: c.id, pollos: 2);
    n.repartir(d, q, pollos: 2, librasPollo: 8, librasMenudencia: 0);
    n.registrarPago(d, q, 5, FormaPago.efectivo);
    expect(n.errorAnular(q), isNotNull);
    expect(() => n.anularPedido(d, q, 'x'), throwsStateError);
  });

  test('Cobro sin conexión sobre un pedido anulado: se devuelve todo', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final p = n.crearPedido(d, clienteId: c.id, pollos: 5);
    n.repartir(d, p, pollos: 5, librasPollo: 20, librasMenudencia: 0);
    // Otro equipo cobró $5 y este anuló, sin conexión; al sincronizar
    // llegan las dos cosas.
    n.registrarPago(d, p, 5, FormaPago.efectivo);
    p
      ..anulado = true
      ..motivoAnulacion = 'prueba';
    expect(n.saldoDe(p), 0);
    expect(n.deudaDe(c.id), 0);
    expect(n.excedenteDe(p), 5);
    expect(n.pedidosConExcedente(), contains(p));
    n.devolverExcedente(d, p, FormaPago.efectivo);
    expect(n.excedenteDe(p), 0);
    expect(n.pedidosConExcedente(), isEmpty);
  });

  test('Cada registro guarda cuándo y quién lo agregó y lo cambió', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    expect(c.creado, isNotNull);
    expect(c.creadoPor, d);
    final u = n.agregarUsuario(
      d,
      nombre: 'Carlos',
      rol: Rol.repartidor,
      pin: '1234',
    );
    final p = n.crearPedido(d, clienteId: c.id, pollos: 3);
    expect(p.creado, isNotNull);
    n.repartir(u.id, p, pollos: 3, librasPollo: 10, librasMenudencia: 0);
    expect(p.modificadoPor, u.id);
    expect(p.creadoPor, d);
    n.cambiarMiPin(u, '5821');
    expect(u.modificadoPor, u.id);
    final copia = Negocio.desdeJson(n.serializar());
    expect(copia.pedido(p.id)!.creado, p.creado);
    expect(copia.pedido(p.id)!.modificadoPor, u.id);
    expect(copia.cliente(c.id)!.creadoPor, d);
  });

  test('Eliminar cliente: solo Dueña, Administradora o Mantenimiento', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final dist = n.agregarUsuario(
      d,
      nombre: 'Dist',
      rol: Rol.distribuidor,
      pin: '1234',
    );
    final adm = n.agregarUsuario(
      d,
      nombre: 'Adm',
      rol: Rol.administradora,
      pin: '1234',
    );
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final p = n.crearPedido(d, clienteId: c.id, pollos: 2);
    expect(n.puedeEliminarClientes(dist.id), isFalse);
    expect(() => n.eliminarCliente(dist.id, c), throwsStateError);
    // Con pedido sin entregar no se elimina.
    expect(n.errorEliminarCliente(c), isNotNull);
    n.anularPedido(d, p, 'prueba');
    expect(n.errorEliminarCliente(c), isNull);
    n.eliminarCliente(adm.id, c);
    expect(c.eliminado, isTrue);
    expect(c.activo, isFalse);
    expect(n.clientes, contains(c));
    expect(n.historial.last.que, contains('Cliente eliminado'));
    expect(
      () => n.crearPedido(d, clienteId: c.id, pollos: 1),
      throwsStateError,
    );
    // Se puede volver a importar un cliente con el mismo nombre.
    expect(n.importarClientes(d, 'Lupe; 099; guayzimi'), 1);
  });

  test(
    'Vuelto pendiente: queda a favor y se descuenta en la siguiente entrega',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final rep = n.agregarUsuario(
        d,
        nombre: 'Rep',
        rol: Rol.repartidor,
        pin: '1234',
      );
      final c = n.agregarCliente(d, nombre: 'Lupe');
      // Entrega 1: vale 18.50, paga con 20, el repartidor no tiene el 1.50.
      final a = n.crearPedido(d, clienteId: c.id, pollos: 3);
      n.repartir(
        d,
        a,
        pollos: 3,
        librasPollo: 12.33,
        librasMenudencia: 0,
        repartidorId: rep.id,
      );
      expect(a.valor, 18.50);
      n.marcarEntregado(rep.id, a);
      n.registrarPago(rep.id, a, 20, FormaPago.efectivo, vueltoPendiente: 1.50);
      expect(n.saldoDe(a), 0);
      expect(n.saldoAFavorDe(c.id), 1.50);
      expect(n.vueltosPendientes(repartidorId: rep.id), [a]);
      expect(
        () => n.registrarPago(
          rep.id,
          a,
          5,
          FormaPago.efectivo,
          vueltoPendiente: 9,
        ),
        throwsArgumentError,
      );
      // Entrega 2: vale 20; se descuenta el 1.50 y paga 18.50.
      final b = n.crearPedido(d, clienteId: c.id, pollos: 3);
      n.repartir(
        d,
        b,
        pollos: 3,
        librasPollo: 13.33,
        librasMenudencia: 0,
        repartidorId: rep.id,
      );
      expect(b.valor, 20.0);
      expect(n.aplicarSaldoAFavor(rep.id, b), 1.50);
      expect(n.saldoDe(b), 18.50);
      n.registrarPago(rep.id, b, 18.50, FormaPago.efectivo);
      n.marcarEntregado(rep.id, b);
      expect(n.saldoDe(b), 0);
      expect(n.saldoAFavorDe(c.id), 0);
      expect(n.vueltosPendientes(), isEmpty);
      // El efectivo del repartidor cuadra con lo vendido.
      final f = hoy();
      final v = n.ventas(desde: f, hasta: f, repartidorId: rep.id);
      expect(v.valor, 38.50);
      expect(v.cobradoEfectivo, 38.50);
      expect(v.saldoFavorUsado, 1.50);
      expect(v.pendiente, 0);
      // Otra opción: darle el vuelto después en efectivo.
      final e = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(
        d,
        e,
        pollos: 1,
        librasPollo: 4,
        librasMenudencia: 0,
        repartidorId: rep.id,
      );
      n.registrarPago(rep.id, e, 10, FormaPago.efectivo, vueltoPendiente: 4);
      expect(n.saldoAFavorDe(c.id), 4);
      n.devolverExcedente(rep.id, e, FormaPago.efectivo);
      expect(n.saldoAFavorDe(c.id), 0);
      expect(
        n.historial.map((x) => x.que).join(' '),
        contains('vuelto pendiente'),
      );
    },
  );

  test('Números repetidos por equipos sin conexión se muestran distintos', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final uno = Negocio.desdeJson(n.serializar());
    final dos = Negocio.desdeJson(n.serializar());
    final a = uno.crearPedido(d, clienteId: c.id, pollos: 1);
    final b = dos.crearPedido(d, clienteId: c.id, pollos: 2);
    expect(a.numero, b.numero);
    uno.aplicarRemoto('pedidos', b.id, b.toJson());
    final etiquetas = {uno.numeroDe(a), uno.numeroDe(uno.pedido(b.id)!)};
    expect(etiquetas, hasLength(2));
    expect(etiquetas, contains('1'));
    expect(etiquetas, contains('1-2'));
    // El siguiente pedido ya no repite.
    expect(uno.crearPedido(d, clienteId: c.id, pollos: 1).numero, 2);
  });

  test('Pedido corregido a cero con cobros: el dinero queda a favor', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final m = n.agregarUsuario(
      d,
      nombre: 'M',
      rol: Rol.mantenimiento,
      pin: '1234',
    );
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
    n.repartir(d, p, pollos: 1, librasPollo: 4, librasMenudencia: 0);
    n.registrarPago(d, p, 6, FormaPago.efectivo);
    n.corregirPedido(
      m.id,
      p,
      pollos: 1,
      librasPollo: 0,
      librasMenudencia: 0,
      precioPollo: 1.5,
      precioMenudencia: 1.5,
      motivo: 'no se entregó',
    );
    expect(p.valor, 0);
    expect(n.excedenteDe(p), 6);
    expect(n.saldoAFavorDe(c.id), 6);
    expect(n.pedidosConExcedente(), [p]);
  });

  test('Devolución con el monto confirmado aunque el saldo cambie', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final a = n.crearPedido(d, clienteId: c.id, pollos: 1);
    n.repartir(d, a, pollos: 1, librasPollo: 4, librasMenudencia: 0);
    n.registrarPago(d, a, 11, FormaPago.efectivo, vueltoPendiente: 5);
    // Otro equipo usó 3 de los 5 a favor en otro pedido; aquí el repartidor
    // entregó los 5 en efectivo.
    final b = n.crearPedido(d, clienteId: c.id, pollos: 1);
    n.repartir(d, b, pollos: 1, librasPollo: 2, librasMenudencia: 0);
    expect(n.aplicarSaldoAFavor(d, b), 3);
    n.devolverExcedente(d, a, FormaPago.efectivo, monto: 5);
    final f = hoy();
    expect(
      n.ventas(desde: f, hasta: f).cobradoEfectivo,
      6,
      reason: '11 − 5',
    );
    expect(n.saldoDe(a), 0);
    // El saldo a favor ya se entregó en efectivo: el otro pedido se cobra.
    expect(n.saldoDe(b), 3);
  });

  test(
    'Transferencia de más: queda a favor del cliente, sin vuelto en efectivo',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: 10, librasMenudencia: 0);
      n.registrarPago(d, p, 20, FormaPago.transferencia, vueltoPendiente: 5);
      final f = hoy();
      final v = n.ventas(desde: f, hasta: f);
      expect(v.cobradoTransferencia, 20);
      expect(v.cobradoEfectivo, 0);
      expect(n.saldoAFavorDe(c.id), 5);
    },
  );

  test(
    'Transferencia de más al cobrar una deuda anterior también queda a favor',
    () {
      final n = Negocio.inicial();
      final d = n.usuarios.first.id;
      final c = n.agregarCliente(d, nombre: 'Lupe');
      final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
      n.repartir(d, p, pollos: 1, librasPollo: 10, librasMenudencia: 0);
      n.marcarEntregado(d, p);
      expect(n.registrarPago(d, p, 20, FormaPago.transferencia), 15);
      final f = hoy();
      expect(n.ventas(desde: f, hasta: f).cobradoTransferencia, 20);
      expect(n.saldoAFavorDe(c.id), 5);
    },
  );

  test('Transferencia que llega cuando la deuda ya se pagó queda a favor', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    final p = n.crearPedido(d, clienteId: c.id, pollos: 1);
    n.repartir(d, p, pollos: 1, librasPollo: 4, librasMenudencia: 0);
    n.registrarPago(d, p, 6, FormaPago.efectivo);
    expect(n.registrarPago(d, p, 10, FormaPago.transferencia), 0);
    expect(n.saldoAFavorDe(c.id), 10);
    final f = hoy();
    expect(n.ventas(desde: f, hasta: f).cobradoTransferencia, 10);
  });
}
