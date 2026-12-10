import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('lupitaActualizar')
external JSFunction? get _lupitaActualizar;

/// Actualiza a la versión nueva: si la página tiene el trabajador sin
/// conexión, espera a que la versión nueva quede guardada y luego recarga.
void recargarApp() {
  final actualizar = _lupitaActualizar;
  if (actualizar != null) {
    actualizar.callAsFunction();
  } else {
    web.window.location.reload();
  }
}
