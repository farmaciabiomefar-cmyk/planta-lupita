import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:planta_lupita/data/pendientes.dart';
import 'package:planta_lupita/data/respaldo.dart';

void main() {
  test('Respaldo por SMS: el teléfono sin señal se pierde y otro equipo '
      'recupera sus cambios', () {
    final base = Negocio.inicial();
    final d = base.usuarios.first.id;
    final rep = base.agregarUsuario(
      d,
      nombre: 'Repartidor 1',
      rol: Rol.repartidor,
      pin: '1234',
    );
    final c = base.agregarCliente(d, nombre: 'Doña Lupe Pérez');
    final a = base.crearPedido(d, clienteId: c.id, pollos: 3);
    base.repartir(
      d,
      a,
      pollos: 3,
      librasPollo: 12.33,
      librasMenudencia: 2,
      repartidorId: rep.id,
    );
    final json = base.serializar();
    final tel = Negocio.desdeJson(json); // teléfono del repartidor
    final adm = Negocio.desdeJson(json); // equipo de la administradora
    final pend = Pendientes();
    expect(crearRespaldo(tel, pend, quien: 'Rep'), isNull);
    expect(pend.sinEnviarDesde, isNull);

    // Sin señal: entrega, cobra, crea un cliente y cambia su PIN.
    final antes = tel.documentos();
    final pa = tel.pedido(a.id)!;
    tel.marcarEntregado(rep.id, pa);
    tel.registrarPago(rep.id, pa, pa.valor, FormaPago.efectivo);
    final nuevo = tel.agregarCliente(rep.id, nombre: 'Tienda Nueva');
    tel.cambiarMiPin(tel.usuario(rep.id)!, '9876');
    pend.marcar(antes, tel.documentos());
    expect(pend.sinEnviarDesde, isNotNull);
    expect(
      Pendientes.fromJson(pend.toJson()).sinEnviarDesde,
      pend.sinEnviarDesde,
    );

    final sms = crearRespaldo(tel, pend, quien: 'Repartidor 1')!;
    expect(sms, contains('Entrega #1 Dona Lupe Perez'));
    expect(sms, isNot(contains('9876')), reason: 'los PIN no viajan');
    expect(
      RegExp(r'[^\x20-\x7E\n]').hasMatch(sms),
      isFalse,
      reason: 'solo letras básicas: SMS de 160 caracteres por parte',
    );

    // La app de mensajes puede cortar el código en varias líneas.
    final i = sms.indexOf('LUPITA1.');
    final r = leerRespaldo(
      '${sms.substring(0, i + 30)}\n ${sms.substring(i + 30)}',
    );
    expect(r.quien, 'Repartidor 1');
    expect(r.docs.keys.where((k) => k.startsWith('usuarios')), isEmpty);

    expect(adm.recuperarRespaldo(d, r.quien, r.docs), r.docs.length);
    final pb = adm.pedido(a.id)!;
    expect(pb.entregado, isTrue);
    expect(pb.entregadoPor, rep.id);
    expect(adm.saldoDe(pb), 0);
    expect(adm.cliente(nuevo.id)?.nombre, 'Tienda Nueva');
    expect(adm.historial.last.que, contains('Respaldo SMS recuperado'));

    // Aplicarlo dos veces no duplica el cobro.
    adm.recuperarRespaldo(d, r.quien, r.docs);
    expect(adm.pagos.where((p) => p.pedidoId == a.id).length, 1);

    // Queda igual que en el teléfono: si reaparece y sube lo suyo, no
    // cambia nada.
    for (final k in r.docs.keys) {
      expect(adm.documento(k), tel.documento(k), reason: k);
    }

    expect(
      () => leerRespaldo(sms.substring(0, sms.length - 40)),
      throwsFormatException,
    );
    expect(() => leerRespaldo('hola'), throwsFormatException);
    expect(puedeRecuperarRespaldo(adm.usuario(d)), isTrue);
    expect(puedeRecuperarRespaldo(adm.usuario(rep.id)), isFalse);
  });
}
