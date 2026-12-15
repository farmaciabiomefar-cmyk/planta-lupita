import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'plataforma/recargar.dart';
import 'plataforma/sin_conexion.dart';

/// Versión con la que se compiló la app web (la pone el CI).
const versionApp = String.fromEnvironment('APP_VERSION');

/// Avisos de la versión web, arriba de todas las pantallas:
/// - Mientras la app se guarda en el equipo: "Preparando para usar sin
///   internet… no cierres la app", con avance. Al terminar: "Lista para usar
///   sin internet".
/// - Si se publicó una versión nueva: botón Actualizar.
class AvisoActualizacion extends StatefulWidget {
  const AvisoActualizacion({super.key, required this.child});

  final Widget child;

  @override
  State<AvisoActualizacion> createState() => _AvisoActualizacionState();
}

class _AvisoActualizacionState extends State<AvisoActualizacion> {
  Timer? _timer;
  Timer? _timerSinConexion;
  var _hayNueva = false;
  var _actualizando = false;

  EstadoSinConexion? _sinConexion;
  var _vioPreparando = false; // solo se felicita si antes faltaba algo
  var _ocultarListo = false;
  var _intentos = 0;

  bool get _activo => kIsWeb && versionApp.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_activo) {
      _revisar();
      _timer = Timer.periodic(const Duration(minutes: 3), (_) => _revisar());
    }
    if (kIsWeb) {
      _revisarSinConexion();
      _timerSinConexion = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _revisarSinConexion(),
      );
    }
  }

  Future<void> _revisarSinConexion() async {
    final e = await estadoSinConexion();
    if (!mounted) return;
    _intentos++;
    if (e == null) {
      _timerSinConexion?.cancel(); // sin trabajador (pruebas o desarrollo)
      return;
    }
    if (!e.soportado) _timerSinConexion?.cancel();
    if (e.listo) {
      _timerSinConexion?.cancel();
      if (_vioPreparando) {
        Timer(const Duration(seconds: 12), () {
          if (mounted) setState(() => _ocultarListo = true);
        });
      } else {
        _ocultarListo = true;
      }
    } else {
      _vioPreparando = true;
    }
    setState(() => _sinConexion = e);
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
    _timerSinConexion?.cancel();
    super.dispose();
  }

  Widget? _avisoSinConexion(BuildContext context) {
    final e = _sinConexion;
    if (e == null) return null;
    if (!e.soportado) {
      return _barra(
        color: Colors.orange.shade100,
        icono: Icons.wifi_off,
        texto:
            'Este navegador no guarda la app para usarla sin internet. '
            'Ábrela en Chrome (Android) o Safari (iPhone).',
      );
    }
    if (e.listo) {
      if (_ocultarListo) return null;
      return _barra(
        color: Colors.green.shade100,
        icono: Icons.check_circle,
        texto:
            'Lista para usar sin internet. Ya puedes cerrar la app y '
            'llevarte el celular.',
        accion: IconButton(
          tooltip: 'Cerrar aviso',
          icon: const Icon(Icons.close),
          onPressed: () => setState(() => _ocultarListo = true),
        ),
      );
    }
    final avance = e.total == 0 ? null : e.guardados / e.total;
    return _barra(
      color: Colors.blue.shade50,
      icono: Icons.downloading,
      texto: _intentos > 40 && e.total == 0
          ? 'Preparando para usar sin internet… necesita conexión. '
                'No cierres la app todavía.'
          : 'Preparando para usar sin internet'
                '${e.total > 0 ? ' (${e.guardados} de ${e.total})' : ''}… '
                'No cierres la app todavía.',
      abajo: LinearProgressIndicator(value: avance),
    );
  }

  Widget _barra({
    required Color color,
    required IconData icono,
    required String texto,
    Widget? accion,
    Widget? abajo,
  }) => Material(
    color: color,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icono, color: Colors.black87),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  texto,
                  style: const TextStyle(color: Colors.black87),
                ),
              ),
              if (accion != null) accion,
            ],
          ),
          if (abajo != null) ...[const SizedBox(height: 6), abajo],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sinConexion = _avisoSinConexion(context);
    final avisos = <Widget>[
      if (sinConexion != null) sinConexion,
      if (_hayNueva)
        _barra(
          color: cs.errorContainer,
          icono: Icons.system_update,
          texto:
              'Hay una versión nueva de la app. Actualiza para ver '
              'los últimos cambios (tus datos no se pierden).',
          accion: FilledButton(
            onPressed: _actualizando
                ? null
                : () {
                    setState(() => _actualizando = true);
                    recargarApp();
                  },
            child: Text(_actualizando ? 'Actualizando…' : 'Actualizar'),
          ),
        ),
    ];
    // La forma del árbol es siempre la misma, haya aviso o no: si cambiara,
    // la app se rearmaría y se cerrarían las pantallas abiertas (y se
    // perdería lo que estaban escribiendo) cada vez que el aviso aparece o
    // se va.
    return Column(
      children: [
        SafeArea(
          bottom: false,
          top: avisos.isNotEmpty,
          child: Column(mainAxisSize: MainAxisSize.min, children: avisos),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: avisos.isNotEmpty,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
