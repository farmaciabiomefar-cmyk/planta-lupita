import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/sellos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/respaldo.dart';

/// Respaldo sin señal:
/// - Enviar: manda por SMS lo que este equipo aún no pudo subir, para no
///   perderlo si el teléfono se daña o se pierde antes de tener señal.
/// - Recuperar (dueño, administradora, mantenimiento): pegar ese SMS en
///   otro equipo para aplicar esos mismos cambios.
class RespaldoPage extends StatefulWidget {
  const RespaldoPage({super.key});

  @override
  State<RespaldoPage> createState() => _RespaldoPageState();
}

class _RespaldoPageState extends State<RespaldoPage> {
  final _pegado = TextEditingController();
  Respaldo? _leido;
  String? _error;

  @override
  void dispose() {
    _pegado.dispose();
    super.dispose();
  }

  Future<void> _enviarSms(String texto, String numero) async {
    final ios =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    final url = Uri.parse(
      'sms:${numero.replaceAll(' ', '')}${ios ? '&' : '?'}'
      'body=${Uri.encodeComponent(texto)}',
    );
    var ok = false;
    try {
      ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (!ok) {
      await _copiar(texto);
      if (mounted) {
        aviso(
          context,
          'Este equipo no abrió los mensajes. El respaldo quedó copiado: '
          'pégalo en un SMS o WhatsApp.',
        );
      }
    }
  }

  Future<void> _copiar(String texto) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) aviso(context, 'Respaldo copiado');
  }

  void _revisar() {
    setState(() {
      _leido = null;
      _error = null;
      try {
        _leido = leerRespaldo(_pegado.text);
      } on FormatException catch (e) {
        _error = e.message;
      }
    });
  }

  Future<void> _aplicar(AppStore store) async {
    final r = _leido;
    if (r == null) return;
    final si = await confirmar(
      context,
      'Aplicar respaldo',
      '¿Aplicar ${r.docs.length} registros de '
          '${r.quien.isEmpty ? 'otro equipo' : r.quien}? Se guardan y se '
          'envían a todos los equipos.',
    );
    if (!si || !mounted) return;
    try {
      final n = store.recuperarRespaldo(r);
      aviso(context, 'Respaldo aplicado: $n registros. Se envía a todos.');
      setState(() {
        _leido = null;
        _pegado.clear();
      });
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final texto = store.textoRespaldo();
    final numero = store.negocio.ajustes.telefonoRespaldo;
    final puedeRecuperar = puedeRecuperarRespaldo(store.actual);
    // Líneas legibles del SMS pegado (las que empiezan con "- ").
    final lineas = _pegado.text
        .split('\n')
        .where((l) => l.trimLeft().startsWith('- '))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Respaldo sin señal')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Titulo('Respaldo de este equipo'),
          if (!store.servidorConfigurado)
            const Text(
              'Este equipo trabaja sin conectarse a la planta: sus datos '
              'solo están aquí.',
            )
          else if (texto == null)
            const ListTile(
              leading: Icon(Icons.cloud_done, color: Colors.green),
              title: Text('Todo enviado'),
              subtitle: Text(
                'No hace falta respaldo: todo lo de este equipo ya está '
                'guardado en la planta.',
              ),
            )
          else ...[
            Text(
              '${store.porEnviar} cambios todavía no llegan a la planta. '
              'Si este teléfono se daña o se pierde antes de tener datos, '
              'se perderían. Con un SMS quedan a salvo (el SMS funciona '
              'con poca señal y sin plan de datos).',
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  texto.substring(0, texto.indexOf('LUPITA1.')).trim(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _enviarSms(texto, numero),
              icon: const Icon(Icons.sms),
              label: Text(
                numero.isEmpty ? 'Enviar por SMS' : 'Enviar por SMS a $numero',
              ),
            ),
            if (numero.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Elige a quién enviarlo (la administradora). El dueño '
                  'puede fijar el número en Ajustes.',
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _copiar(texto),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar para enviar por otro medio'),
            ),
            const SizedBox(height: 4),
            const Text(
              'El mensaje lleva un código largo al final: envíalo completo. '
              'Si después el teléfono sube sus datos, no se duplica nada.',
            ),
          ],
          if (puedeRecuperar) ...[
            const SizedBox(height: 16),
            const Titulo('Recuperar el respaldo de otro equipo'),
            const Text(
              'Si un teléfono se dañó o se perdió sin enviar sus cambios, '
              'pega aquí el SMS de respaldo que mandó (completo).',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pegado,
              minLines: 4,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Mensaje de respaldo',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {
                _leido = null;
                _error = null;
              }),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pegado.text.trim().isEmpty ? null : _revisar,
              icon: const Icon(Icons.search),
              label: const Text('Revisar'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_leido != null) ...[
              const SizedBox(height: 8),
              Text(
                'De ${_leido!.quien.isEmpty ? 'un equipo' : _leido!.quien}'
                '${_leido!.cuando == null ? '' : ', ${fechaHora(_leido!.cuando!)}'}: '
                '${_leido!.docs.length} registros',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              for (final l in lineas) Text(l.trim()),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _aplicar(store),
                icon: const Icon(Icons.restore),
                label: const Text('Aplicar respaldo'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
