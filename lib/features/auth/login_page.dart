import 'package:flutter/material.dart';

import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String? _usuarioId;
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _entrar() {
    final store = StoreScope.read(context);
    if (_usuarioId == null) {
      aviso(context, 'Elige tu usuario');
      return;
    }
    if (!store.entrar(_usuarioId!, _pin.text.trim())) {
      aviso(context, 'PIN incorrecto');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final usuarios = n.usuarios.where((u) => u.activo).toList();
    final primerUso = n.usuarios.length == 1 && n.usuarios.first.pin == '1234';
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
                  Icons.storefront,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  n.ajustes.nombrePlanta,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _usuarioId,
                  decoration: const InputDecoration(
                    labelText: 'Usuario',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final u in usuarios)
                      DropdownMenuItem(
                        value: u.id,
                        child: Text('${u.nombre} · ${u.rol.nombre}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _usuarioId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'PIN',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _entrar(),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _entrar,
                  icon: const Icon(Icons.login),
                  label: const Text('Entrar'),
                ),
                if (store.avisoCarga != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(store.avisoCarga!),
                    ),
                  ),
                ],
                if (primerUso) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Primer ingreso: usuario "Dueño" con PIN 1234. '
                    'La app te pedirá cambiarlo al entrar.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
