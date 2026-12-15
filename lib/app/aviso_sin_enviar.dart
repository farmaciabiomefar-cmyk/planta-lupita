import 'dart:async';

import 'package:flutter/material.dart';

import 'store.dart';

/// Si hay cambios que no se envían desde hace más de 2 minutos, avisa
/// arriba de todas las pantallas, con el contador y un botón para enviar
/// ya. Pasa a rojo después de 30 minutos. Los cambios están guardados en
/// el teléfono; el aviso es para que nadie lo apague, lo pierda o borre
/// sus datos antes de que suban.
class AvisoSinEnviar extends StatefulWidget {
  const AvisoSinEnviar({super.key, required this.child});

  final Widget child;

  static const espera = Duration(minutes: 2);
  static const urgente = Duration(minutes: 30);

  @override
  State<AvisoSinEnviar> createState() => _AvisoSinEnviarState();
}

class _AvisoSinEnviarState extends State<AvisoSinEnviar> {
  Timer? _reloj;
  var _enviando = false;

  Future<void> _enviar(AppStore store) async {
    setState(() => _enviando = true);
    await store.actualizarDatos();
    if (mounted) setState(() => _enviando = false);
  }

  @override
  void initState() {
    super.initState();
    // El tiempo pasa aunque no cambien los datos: se revisa seguido.
    _reloj = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  static String _hace(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    if (d.inHours < 24) return '${d.inHours} h ${d.inMinutes % 60} min';
    return '${d.inDays} días';
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final desde = store.sinEnviarDesde;
    final cuanto = desde == null ? null : DateTime.now().difference(desde);
    final visible =
        cuanto != null &&
        cuanto >= AvisoSinEnviar.espera &&
        store.porEnviar > 0 &&
        store.actual != null;
    // Siempre la misma forma del árbol (ver AvisoActualizacion): que el
    // aviso aparezca o se vaya no debe cerrar las pantallas abiertas.
    if (!visible) {
      return Column(
        children: [
          const SizedBox.shrink(),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: false,
              child: widget.child,
            ),
          ),
        ],
      );
    }
    final tiempo = cuanto ?? Duration.zero;
    final rojo = tiempo >= AvisoSinEnviar.urgente;
    final texto =
        '${store.porEnviar} '
        '${store.porEnviar == 1 ? 'cambio sin enviar' : 'cambios sin enviar'} '
        'hace ${_hace(tiempo)}. Están guardados en este equipo: busca señal '
        'para que suban y no lo apagues ni borres sus datos.';
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Material(
            color: rojo ? Colors.red.shade700 : Colors.amber.shade300,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off,
                    color: rojo ? Colors.white : Colors.black87,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      texto,
                      style: TextStyle(
                        color: rojo ? Colors.white : Colors.black87,
                        fontWeight: rojo ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _enviando ? null : () => _enviar(store),
                    child: Text(_enviando ? 'Enviando…' : 'Enviar ya'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
