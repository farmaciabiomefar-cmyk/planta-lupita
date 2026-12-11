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
  late final TextEditingController _telefono;
  late Map<String, bool> _etiqueta;
  bool _listo = false;
  // Valores al abrir: solo se guardan los campos que la persona cambió.
  late Ajustes _inicio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listo) return;
    final a = StoreScope.of(context).negocio.ajustes;
    _nombre = TextEditingController(text: a.nombrePlanta);
    _impresora = TextEditingController(text: a.impresoraModelo);
    _telefono = TextEditingController(text: a.telefonoRespaldo);
    _etiqueta = {for (final k in camposEtiqueta.keys) k: a.campo(k)};
    _inicio = Ajustes(
      nombrePlanta: a.nombrePlanta,
      impresoraModelo: a.impresoraModelo,
      telefonoRespaldo: a.telefonoRespaldo,
      etiqueta: Map.of(_etiqueta),
    );
    _listo = true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _impresora.dispose();
    _telefono.dispose();
    super.dispose();
  }

  void _guardar() {
    if (_nombre.text.trim().isEmpty) {
      aviso(context, 'Escribe el nombre de la planta');
      return;
    }
    final store = StoreScope.read(context);
    final actual = store.negocio.ajustes;
    final nombre = _nombre.text.trim() == _inicio.nombrePlanta
        ? actual.nombrePlanta
        : _nombre.text.trim();
    final impresora = _impresora.text.trim() == _inicio.impresoraModelo
        ? actual.impresoraModelo
        : _impresora.text.trim();
    final telefono = _telefono.text.trim() == _inicio.telefonoRespaldo
        ? actual.telefonoRespaldo
        : _telefono.text.trim();
    final etiqueta = {
      for (final k in camposEtiqueta.keys)
        k: _etiqueta[k] == _inicio.campo(k) ? actual.campo(k) : _etiqueta[k]!,
    };
    store.hacer(
      (n) => n.guardarAjustes(
        store.uid,
        Ajustes(
          nombrePlanta: nombre,
          impresoraModelo: impresora,
          telefonoRespaldo: telefono,
          etiqueta: etiqueta,
        ),
      ),
    );
    // Lo guardado pasa a ser el nuevo punto de partida del formulario.
    _inicio = Ajustes(
      nombrePlanta: _nombre.text.trim(),
      impresoraModelo: _impresora.text.trim(),
      telefonoRespaldo: _telefono.text.trim(),
      etiqueta: Map.of(_etiqueta),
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
          const Titulo('Respaldo sin señal'),
          TextField(
            controller: _telefono,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Celular que recibe los respaldos por SMS',
              helperText:
                  'Si un equipo no puede enviar sus cambios, manda un SMS '
                  'a este número para no perderlos',
              helperMaxLines: 2,
              border: OutlineInputBorder(),
            ),
          ),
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
