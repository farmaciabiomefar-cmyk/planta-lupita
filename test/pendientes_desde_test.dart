import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/data/pendientes.dart';

void main() {
  test('Pendientes recuerdan desde cuándo hay cambios sin enviar', () {
    final p = Pendientes();
    expect(p.sinEnviarDesde, isNull);
    p.marcar(
      {
        'pedidos/a': {'entregado': false},
      },
      {
        'pedidos/a': {'entregado': true},
      },
    );
    final desde = p.sinEnviarDesde;
    expect(desde, isNotNull);
    // Sobrevive a cerrar la app.
    expect(Pendientes.fromJson(p.toJson()).sinEnviarDesde, desde);
    // Datos de la versión anterior (sin hora): el aviso igual aparece.
    final viejo = p.toJson()..remove('desde');
    expect(Pendientes.fromJson(viejo).sinEnviarDesde, isNotNull);
    // Todo enviado: ya no hay aviso.
    p.confirmar('pedidos/a', {'entregado': true}, {'entregado': true});
    expect(p.sinEnviarDesde, isNull);
  });
}
