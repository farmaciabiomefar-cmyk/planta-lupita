import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';

void main() {
  test('Cliente parecido: avisa de repetidos sin confundir distintos', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final a = n.agregarCliente(d, nombre: 'ARMENDI');
    n.agregarCliente(d, nombre: 'Doña Guadalupe');
    n.agregarCliente(d, nombre: 'chica');
    expect(n.clienteParecido('armendi conguimi')?.id, a.id);
    expect(n.clienteParecido('Armendí'), isNotNull);
    expect(n.clienteParecido('Guadalupe'), isNotNull);
    expect(n.clienteParecido('Doña. Guadalupe'), isNotNull);
    expect(n.clienteParecido('pisinas'), isNull);
    expect(n.clienteParecido('chicago'), isNull);
    expect(n.clienteParecido('ARMENDI', excepto: a.id), isNull);
  });

  test('Pedidos sin cerrar; los cargados al camión son los faenados', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final c = n.agregarCliente(d, nombre: 'Lupe');
    n.registrarMovimiento(d, TipoMovimiento.ingresoVivo, 150);
    n.registrarMovimiento(d, TipoMovimiento.carga, 100);
    expect(n.faenados(fecha: hoy()), 100);
    expect(n.stockDelDia(hoy()), 100);
    expect(n.stockVivoActual, 50);
    // Un faenamiento registrado aparte (versiones viejas) no cuenta doble.
    n.registrarMovimiento(d, TipoMovimiento.faenamiento, 100);
    expect(n.stockVivoActual, 50);
    expect(n.rendimiento(desde: hoy(), hasta: hoy()).faenados, 100);

    final p = n.crearPedido(d, clienteId: c.id, pollos: 2, fecha: '2026-12-01');
    final anulado = n.crearPedido(
      d,
      clienteId: c.id,
      pollos: 1,
      fecha: '2026-12-01',
    );
    n.anularPedido(d, anulado, 'prueba');
    n.crearPedido(d, clienteId: c.id, pollos: 1, fecha: '2026-12-14');
    expect(n.pedidosSinCerrar('2026-12-14').map((x) => x.id), [p.id]);
    n.repartir(
      d,
      p,
      pollos: 2,
      librasPollo: 8,
      librasMenudencia: 0,
      repartidorId: d,
    );
    n.marcarEntregado(d, p);
    expect(n.pedidosSinCerrar('2026-12-14'), isEmpty);
  });

  test('Vivos al cerrar un día pasado no cuentan lo de después', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    n.registrarMovimiento(
      d,
      TipoMovimiento.ingresoVivo,
      100,
      fecha: '2026-12-10',
    );
    n.registrarMovimiento(d, TipoMovimiento.carga, 80, fecha: '2026-12-11');
    expect(n.stockVivoAl('2026-12-10'), 100);
    expect(n.stockVivoAl('2026-12-11'), 20);
    expect(n.stockVivoActual, 20);
  });
}
