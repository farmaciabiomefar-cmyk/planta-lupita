import 'dart:convert';
import 'dart:js_interop';

import 'estado_sin_conexion.dart';

export 'estado_sin_conexion.dart';

@JS('lupitaEstadoSinConexion')
external JSFunction? get _estado;

/// Pregunta a la página cuánto de la app ya está guardado en el equipo.
/// null si la página no tiene el trabajador sin conexión (por ejemplo, en
/// pruebas o desarrollo).
Future<EstadoSinConexion?> estadoSinConexion() async {
  final f = _estado;
  if (f == null) return null;
  try {
    final promesa = f.callAsFunction() as JSPromise<JSString>;
    final texto = (await promesa.toDart.timeout(const Duration(seconds: 10)))
        .toDart;
    return EstadoSinConexion.desdeJson(
      jsonDecode(texto) as Map<String, dynamic>,
    );
  } catch (_) {
    return const EstadoSinConexion(listo: false, guardados: 0, total: 0);
  }
}
