import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/store.dart';
import '../../app/widgets.dart';

/// Primer ingreso (o PIN puesto por el dueño): la persona debe elegir su
/// propio PIN antes de usar la app. No se puede saltar.
class CambiarPinPage extends StatefulWidget {
  const CambiarPinPage({super.key});

  @override
  State<CambiarPinPage> createState() => _CambiarPinPageState();
}

class _CambiarPinPageState extends State<CambiarPinPage> {
  final _nuevo = TextEditingController();
  final _repetir = TextEditingController();

  @override
  void dispose() {
    _nuevo.dispose();
    _repetir.dispose();
    super.dispose();
  }

  void _guardar() {
    final store = StoreScope.read(context);
    final u = store.actual;
    if (u == null) return;
    final error = store.negocio.errorPinNuevo(u, _nuevo.text);
    if (error != null) {
      aviso(context, error);
      return;
    }
    if (_nuevo.text != _repetir.text) {
      aviso(context, 'Los dos PIN no coinciden');
      return;
    }
    store.hacer((n) => n.cambiarMiPin(u, _nuevo.text));
    aviso(context, 'PIN cambiado. ¡Bienvenido!');
  }

  Widget _campo(TextEditingController c, String etiqueta) => TextField(
    controller: c,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 6,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(
      labelText: etiqueta,
      border: const OutlineInputBorder(),
      counterText: '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final u = store.actual;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.lock_reset,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Hola ${u?.nombre ?? ''}: cambia tu PIN',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Por seguridad, elige un PIN propio de 4 a 6 números '
                  '(no puede ser 1234). No lo compartas con nadie.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                _campo(_nuevo, 'PIN nuevo'),
                const SizedBox(height: 12),
                _campo(_repetir, 'Repite el PIN nuevo'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _guardar,
                  icon: const Icon(Icons.check),
                  label: const Text('Guardar PIN'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: store.salir, child: const Text('Salir')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
