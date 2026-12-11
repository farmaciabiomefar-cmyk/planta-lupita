import 'package:shared_preferences/shared_preferences.dart';

/// Almacén de textos del equipo (apps instaladas y pruebas).
class Almacen {
  Almacen._(this._prefs);

  final SharedPreferences _prefs;

  /// Último error al guardar (null si todo bien). Al cambiar, avisa.
  String? get error => _error;
  set error(String? e) {
    if (e == _error) return;
    _error = e;
    alCambiar?.call();
  }

  String? _error;

  /// Se llama cuando el estado de guardado cambia (para avisar a pantallas).
  void Function()? alCambiar;

  static Future<Almacen> abrir(List<String> claves) async =>
      Almacen._(await SharedPreferences.getInstance());

  String? leer(String clave) => _prefs.getString(clave);

  void escribir(String clave, String valor) {
    _prefs
        .setString(clave, valor)
        .then(
          (ok) => _resultado(clave, ok ? null : 'sin espacio'),
          onError: (Object e) => _resultado(clave, '$e'),
        );
  }

  /// Claves que no se pudieron guardar. El aviso solo se quita cuando se
  /// guarda la misma clave que falló.
  final _fallidasSimple = <String, String>{};

  void _resultado(String clave, String? fallo) {
    if (fallo == null) {
      _fallidasSimple.remove(clave);
    } else {
      _fallidasSimple[clave] = fallo;
    }
    error = _fallidasSimple.isEmpty
        ? null
        : 'No se pudo guardar en este equipo: ${_fallidasSimple.values.first}';
  }
}
