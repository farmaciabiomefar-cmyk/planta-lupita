import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'plataforma/recargar.dart';
import 'store.dart';
import 'widgets.dart';

/// Botón Actualizar: envía lo pendiente de este equipo, trae lo de los demás
/// y, en la versión web, baja la última versión de la app.
/// Con [preguntar] en falso (al deslizar hacia abajo, como un F5) no pide
/// confirmación.
Future<void> actualizarTodo(
  BuildContext context, {
  bool preguntar = true,
}) async {
  final store = StoreScope.read(context);
  if (preguntar &&
      !await confirmar(
        context,
        'Actualizar app y datos',
        'Se envían los cambios de este equipo, se reciben los de los demás'
            '${kIsWeb ? ' y se baja la última versión de la app' : ''}. '
            'Necesita internet; tus datos no se pierden.',
      )) {
    return;
  }
  if (!context.mounted) return;
  aviso(context, 'Actualizando…');
  final ok = await store.actualizarDatos();
  // Da unos segundos para que se confirme lo enviado.
  for (var i = 0; i < 20 && ok == true && store.porEnviar > 0; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  if (!context.mounted) return;
  if (ok == false || store.porEnviar > 0) {
    aviso(
      context,
      'Sin conexión: no se pudo actualizar. '
      '${store.porEnviar > 0 ? 'Tus ${store.porEnviar} cambios siguen guardados en este equipo y ' : 'Todo sigue guardado en este equipo y '}'
      'se actualizará solo cuando haya internet.',
    );
    return;
  }
  if (kIsWeb) {
    recargarApp();
  } else {
    aviso(
      context,
      ok == true
          ? 'Datos actualizados'
          : 'Este equipo trabaja sin servidor: no hay datos que traer',
    );
  }
}
