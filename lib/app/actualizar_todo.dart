import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'plataforma/recargar.dart';
import 'store.dart';
import 'widgets.dart';

/// Botón Actualizar: envía lo pendiente de este equipo, trae lo de los demás
/// y, en la versión web, baja la última versión de la app.
Future<void> actualizarTodo(BuildContext context) async {
  final store = StoreScope.read(context);
  if (!await confirmar(
    context,
    'Actualizar app y datos',
    'Se envían los cambios de este equipo, se reciben los de los demás'
        '${kIsWeb ? ' y se baja la última versión de la app' : ''}. '
        'Necesita internet; tus datos no se pierden.',
  )) {
    return;
  }
  if (!context.mounted) return;
  store.reintentarEnvio();
  // Da unos segundos para que salga lo pendiente antes de recargar.
  for (var i = 0; i < 20 && store.porEnviar > 0; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  if (!context.mounted) return;
  if (store.porEnviar > 0) {
    aviso(
      context,
      'Sin conexión: tus ${store.porEnviar} cambios siguen guardados en este '
      'equipo y se enviarán solos cuando haya internet.',
    );
    return;
  }
  if (kIsWeb) {
    aviso(context, 'Actualizando…');
    recargarApp();
  } else {
    aviso(context, 'Datos actualizados');
  }
}
