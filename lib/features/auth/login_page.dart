import 'package:flutter/material.dart';

import '../../app/actualizar_todo.dart';
import '../../app/graficos.dart';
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
      _pin.clear();
      aviso(context, 'PIN incorrecto');
    }
  }

  static IconData _icono(Rol r) => iconoDeRol(r);

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final t = Theme.of(context).textTheme;
    final usuarios = n.usuarios.where((u) => u.activo).toList();
    final primerUso = n.usuarios.length == 1 && n.usuarios.first.pin == '1234';
    final elegido = n.usuario(_usuarioId);
    // Si el usuario elegido se desactivó desde otro equipo, se vuelve a la
    // lista.
    if (_usuarioId != null && (elegido == null || !elegido.activo)) {
      _usuarioId = null;
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.storefront,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    n.ajustes.nombrePlanta,
                    textAlign: TextAlign.center,
                    style: t.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  if (_usuarioId == null) ...[
                    Text(
                      '¿Quién eres? Toca tu nombre',
                      textAlign: TextAlign.center,
                      style: t.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    for (final u in usuarios)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => setState(() {
                              _usuarioId = u.id;
                              _pin.clear();
                            }),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: colorDeRol(u.rol),
                                    child: Icon(
                                      _icono(u.rol),
                                      size: 30,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          u.nombre,
                                          style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          u.rol.nombre,
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: colorDeRol(u.rol),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ] else ...[
                    Card(
                      child: ListTile(
                        leading: Icon(_icono(elegido!.rol), size: 36),
                        title: Text(
                          elegido.nombre,
                          style: const TextStyle(fontSize: 22),
                        ),
                        subtitle: Text(elegido.rol.nombre),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Escribe tu PIN (tu clave de números)',
                      textAlign: TextAlign.center,
                      style: t.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _pin,
                      autofocus: true,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 30, letterSpacing: 12),
                      decoration: const InputDecoration(labelText: 'PIN'),
                      onSubmitted: (_) => _entrar(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _entrar,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 64),
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text('Entrar'),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _usuarioId = null;
                        _pin.clear();
                      }),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('No soy yo, elegir otro nombre'),
                    ),
                  ],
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
                  // Antes de entrar se puede traer lo último (cambios, la
                  // versión nueva de la app o un reinicio de la planta).
                  if (_usuarioId == null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => actualizarTodo(context),
                      icon: const Icon(Icons.sync),
                      label: const Text('Actualizar app y datos'),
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
      ),
    );
  }
}
