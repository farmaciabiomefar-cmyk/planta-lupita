import 'package:flutter/material.dart';

import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class AjustesPage extends StatefulWidget {
  const AjustesPage({super.key});

  @override
  State<AjustesPage> createState() => _AjustesPageState();
}

class _AjustesPageState extends State<AjustesPage> {
  late final TextEditingController _nombre;
  late final TextEditingController _impresora;
  late Map<String, bool> _etiqueta;
  bool _listo = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listo) return;
    final a = StoreScope.of(context).negocio.ajustes;
    _nombre = TextEditingController(text: a.nombrePlanta);
    _impresora = TextEditingController(text: a.impresoraModelo);
    _etiqueta = {for (final k in camposEtiqueta.keys) k: a.campo(k)};
    _listo = true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _impresora.dispose();
    super.dispose();
  }

  void _guardar() {
    if (_nombre.text.trim().isEmpty) {
      aviso(context, 'Escribe el nombre de la planta');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer(
      (n) => n.guardarAjustes(
        store.uid,
        Ajustes(
          nombrePlanta: _nombre.text.trim(),
          impresoraModelo: _impresora.text.trim(),
          etiqueta: Map.of(_etiqueta),
        ),
      ),
    );
    aviso(context, 'Ajustes guardados');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nombre,
            decoration: const InputDecoration(
              labelText: 'Nombre de la planta',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Logo: se podrá subir aquí en la próxima versión.'),
          const Titulo('Impresora de etiquetas'),
          TextField(
            controller: _impresora,
            decoration: const InputDecoration(
              labelText: 'Modelo (cuando la compren)',
              helperText:
                  'Impresora térmica Bluetooth, lenguaje TSPL o ESC/POS',
              border: OutlineInputBorder(),
            ),
          ),
          const Titulo('Campos de la etiqueta'),
          for (final e in camposEtiqueta.entries)
            SwitchListTile(
              title: Text(e.value),
              value: _etiqueta[e.key] ?? true,
              onChanged: (v) => setState(() => _etiqueta[e.key] = v),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _guardar,
            icon: const Icon(Icons.save),
            label: const Text('Guardar ajustes'),
          ),
        ],
      ),
    );
  }
}
