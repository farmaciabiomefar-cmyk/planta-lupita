import 'package:flutter/material.dart';

import '../../app/store.dart';
import '../../app/widgets.dart';

/// Se muestra una sola vez por equipo: conecta el teléfono o computadora a
/// la cuenta de la planta para compartir los datos con los demás equipos.
class ConectarPage extends StatefulWidget {
  const ConectarPage({super.key});

  @override
  State<ConectarPage> createState() => _ConectarPageState();
}

class _ConectarPageState extends State<ConectarPage> {
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  bool _conectando = false;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _conectar() async {
    if (_correo.text.trim().isEmpty || _clave.text.isEmpty) {
      aviso(context, 'Escribe el correo y la clave de la planta');
      return;
    }
    setState(() => _conectando = true);
    final error = await StoreScope.read(context)
        .conectarEquipo(_correo.text, _clave.text);
    if (!mounted) return;
    setState(() => _conectando = false);
    if (error != null) aviso(context, error);
  }

  @override
  Widget build(BuildContext context) {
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
                  Icons.cloud_sync,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Conectar este equipo',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Se hace una sola vez por teléfono o computadora, con internet. '
                  'Pide al dueño el correo y la clave de la planta.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _correo,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Correo de la planta',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _clave,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Clave de la planta',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _conectar(),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _conectando ? null : _conectar,
                  icon: _conectando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link),
                  label: Text(_conectando ? 'Conectando…' : 'Conectar'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _conectando
                      ? null
                      : () => StoreScope.read(context).usarModoLocal(),
                  child: const Text('Usar sin conectar (solo este equipo)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
