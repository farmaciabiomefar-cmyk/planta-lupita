import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/modelos.dart';
import '../data/negocio.dart';

/// Estado de la app. Guarda todo en el teléfono al instante (funciona sin
/// internet). La sincronización con el servidor se conecta en la etapa
/// de Firebase; mientras tanto la app trabaja en "modo local".
class AppStore extends ChangeNotifier {
  AppStore._(this._prefs, this.negocio);

  static const _clave = 'planta_lupita_datos_v1';

  final SharedPreferences _prefs;
  Negocio negocio;
  Usuario? actual;

  /// Cambios guardados en este equipo que aún no se enviaron al servidor.
  int porEnviar = 0;

  /// Falso hasta que se configure el servidor (Firebase).
  bool get servidorConfigurado => false;

  static Future<AppStore> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave);
    Negocio n;
    try {
      n = texto == null ? Negocio.inicial() : Negocio.desdeJson(texto);
    } catch (_) {
      n = Negocio.inicial();
    }
    return AppStore._(prefs, n);
  }

  String get uid => actual?.id ?? '';

  bool get esDueno => actual?.rol == Rol.dueno;

  /// Ejecuta un cambio, lo guarda en el teléfono y avisa a las pantallas.
  void hacer(void Function(Negocio n) accion) {
    accion(negocio);
    porEnviar++;
    notifyListeners();
    _prefs.setString(_clave, negocio.serializar());
  }

  bool entrar(String usuarioId, String pin) {
    final u = negocio.login(usuarioId, pin);
    if (u == null) return false;
    actual = u;
    notifyListeners();
    return true;
  }

  void salir() {
    actual = null;
    notifyListeners();
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Para usar en botones y acciones (fuera de build).
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
