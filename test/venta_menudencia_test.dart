import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';

void main() {
  test('Venta en ruta: solo menudencia, y pollos con menudencia', () {
    final n = Negocio.inicial();
    final d = n.usuarios.first.id;
    final rep = n.agregarUsuario(
      d,
      nombre: 'Repartidor 1',
      rol: Rol.repartidor,
      pin: '1234',
    );
    final c = n.agregarCliente(d, nombre: 'Doña Rosa');
    final antes = n.pedidos.length;

    // Solo menudencia: 0 pollos, 4 lb a 1.50 = 6.00.
    final p = n.crearPedido(
      rep.id,
      clienteId: c.id,
      pollos: 0,
      origen: OrigenPedido.ruta,
      repartidorId: rep.id,
    );
    n.repartir(
      rep.id,
      p,
      pollos: 0,
      librasPollo: 0,
      librasMenudencia: 4,
      repartidorId: rep.id,
    );
    expect(p.valor, 6.00);
    n.marcarEntregado(rep.id, p);
    n.registrarPago(rep.id, p, 10, FormaPago.efectivo);
    expect(n.saldoDe(p), 0);
    expect(n.pedidos.length, antes + 1);

    // Pollos y menudencia: 8 lb × 1.50 + 2 lb × 1.50 = 15.00 (Guayzimi).
    final p2 = n.crearPedido(
      rep.id,
      clienteId: c.id,
      pollos: 2,
      origen: OrigenPedido.ruta,
      repartidorId: rep.id,
    );
    n.repartir(
      rep.id,
      p2,
      pollos: 2,
      librasPollo: 8,
      librasMenudencia: 2,
      repartidorId: rep.id,
    );
    expect(p2.valor, 15.00);
    n.marcarEntregado(rep.id, p2);
    n.registrarPago(rep.id, p2, 10, FormaPago.efectivo);
    expect(n.saldoDe(p2), 5.00, reason: 'abono: quedan 5 por cobrar');
  });
}
