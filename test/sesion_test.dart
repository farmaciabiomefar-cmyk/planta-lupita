import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppStore> _abrir(Map<String, Object> valores) async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues(valores);
  return AppStore.cargar();
}

void main() {
  test('El equipo recuerda quién entró hasta que toca Salir', () async {
    final n = Negocio.inicial();
    final rep = n.agregarUsuario(
      n.usuarios.first.id,
      nombre: 'Repartidor',
      rol: Rol.repartidor,
      pin: '1234',
    );
    var store = await _abrir({'planta_lupita_datos_v1': n.serializar()});
    expect(store.actual, isNull);
    expect(store.entrar(rep.id, '1234'), isTrue);

    // Se cierra y se vuelve a abrir la app (mismo equipo): sigue adentro.
    store = await AppStore.cargar();
    expect(store.actual?.id, rep.id);
    expect(store.sesionValida, isTrue);

    // Sale: al abrir pide el nombre de nuevo.
    store.salir();
    store = await AppStore.cargar();
    expect(store.actual, isNull);

    // Si le cambiaron el puesto o lo desactivaron, debe entrar de nuevo.
    final sesion = '${rep.id}|${Rol.repartidor.name}';
    rep.rol = Rol.distribuidor;
    store = await _abrir({
      'planta_lupita_datos_v1': n.serializar(),
      'planta_lupita_sesion_v1': sesion,
    });
    expect(store.actual, isNull);
    rep
      ..rol = Rol.repartidor
      ..activo = false;
    store = await _abrir({
      'planta_lupita_datos_v1': n.serializar(),
      'planta_lupita_sesion_v1': sesion,
    });
    expect(store.actual, isNull);
    rep.activo = true;
    store = await _abrir({
      'planta_lupita_datos_v1': n.serializar(),
      'planta_lupita_sesion_v1': sesion,
    });
    expect(store.actual?.id, rep.id);
  });
}
