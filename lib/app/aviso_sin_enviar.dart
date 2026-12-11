import 'dart:async';

import 'package:flutter/material.dart';

import '../features/respaldo/respaldo_page.dart';
import 'store.dart';

/// Navegador de la app, para abrir el respaldo desde el aviso (que está
/// arriba de todas las pantallas, fuera del navegador).
final navegadorApp = GlobalKey<NavigatorState>();

/// Si hay cambios que no se envían desde hace más de 2 minutos, avisa
/// arriba de todas las pantallas, con el contador y el botón de respaldo
/// por SMS. Pasa a rojo después de 30 minutos.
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
    if (cuanto == null ||
        cuanto < AvisoSinEnviar.espera ||
        store.porEnviar == 0 ||
        store.actual == null) {
      return widget.child;
    }
    final rojo = cuanto >= AvisoSinEnviar.urgente;
    final texto =
        '${store.porEnviar} '
        '${store.porEnviar == 1 ? 'cambio sin enviar' : 'cambios sin enviar'} '
        'hace ${_hace(cuanto)}. Busca señal o manda el respaldo por SMS '
        'para no perderlos.';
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
                    onPressed: () => navegadorApp.currentState?.push(
                      MaterialPageRoute(builder: (_) => const RespaldoPage()),
                    ),
                    child: const Text('Respaldo'),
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
