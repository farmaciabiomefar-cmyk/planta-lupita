import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'plataforma/recargar.dart';

/// Versión con la que se compiló la app web (la pone el CI).
const versionApp = String.fromEnvironment('APP_VERSION');

/// En la web, revisa cada pocos minutos si se publicó una versión nueva y
/// muestra un aviso para actualizar. Así ningún equipo se queda trabajando
/// con una versión vieja (por ejemplo, viendo pedidos ya anulados).
class AvisoActualizacion extends StatefulWidget {
  const AvisoActualizacion({super.key, required this.child});

  final Widget child;

  @override
  State<AvisoActualizacion> createState() => _AvisoActualizacionState();
}

class _AvisoActualizacionState extends State<AvisoActualizacion> {
  Timer? _timer;
  var _hayNueva = false;
  var _actualizando = false;

  bool get _activo => kIsWeb && versionApp.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_activo) {
      _revisar();
      _timer = Timer.periodic(const Duration(minutes: 3), (_) => _revisar());
    }
  }

  Future<void> _revisar() async {
    try {
      final url = Uri.base.resolve(
        'app_version.txt?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final r = await http.get(url).timeout(const Duration(seconds: 10));
      final publicada = r.body.trim();
      if (r.statusCode == 200 &&
          publicada.isNotEmpty &&
          !publicada.contains('<') &&
          publicada != versionApp &&
          mounted) {
        setState(() => _hayNueva = true);
      }
    } catch (_) {
      // Sin conexión: se vuelve a intentar en el próximo ciclo.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hayNueva) return widget.child;
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: cs.errorContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.system_update),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Hay una versión nueva de la app. Actualiza para ver '
                      'los últimos cambios (tus datos no se pierden).',
                    ),
                  ),
                  FilledButton(
                    onPressed: _actualizando
                        ? null
                        : () {
                            setState(() => _actualizando = true);
                            recargarApp();
                          },
                    child: Text(_actualizando ? 'Actualizando…' : 'Actualizar'),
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
