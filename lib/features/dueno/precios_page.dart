import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';

class PreciosPage extends StatefulWidget {
  const PreciosPage({super.key});

  @override
  State<PreciosPage> createState() => _PreciosPageState();
}

class _PreciosPageState extends State<PreciosPage> {
  late final TextEditingController _gz;
  late final TextEditingController _fuera;
  late final TextEditingController _men;
  bool _listo = false;
  // Valores al abrir: solo se guardan los campos que la persona cambió.
  final _inicio = <String, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listo) return;
    final p = StoreScope.of(context).negocio.precios;
    _gz = TextEditingController(text: p.polloGuayzimi.toStringAsFixed(2));
    _fuera = TextEditingController(text: p.polloFuera.toStringAsFixed(2));
    _men = TextEditingController(text: p.menudencia.toStringAsFixed(2));
    _inicio['gz'] = _gz.text;
    _inicio['fu'] = _fuera.text;
    _inicio['me'] = _men.text;
    _listo = true;
  }

  @override
  void dispose() {
    _gz.dispose();
    _fuera.dispose();
    _men.dispose();
    super.dispose();
  }

  void _guardar() {
    final gz = leerNumero(_gz.text);
    final fu = leerNumero(_fuera.text);
    final me = leerNumero(_men.text);
    if (gz == null ||
        fu == null ||
        me == null ||
        gz <= 0 ||
        fu <= 0 ||
        me <= 0) {
      aviso(context, 'Revisa los precios: deben ser mayores que cero');
      return;
    }
    final store = StoreScope.read(context);
    final actual = store.negocio.precios;
    store.hacer(
      (n) => n.cambiarPrecios(
        store.uid,
        polloGuayzimi: _gz.text == _inicio['gz'] ? actual.polloGuayzimi : gz,
        polloFuera: _fuera.text == _inicio['fu'] ? actual.polloFuera : fu,
        menudencia: _men.text == _inicio['me'] ? actual.menudencia : me,
      ),
    );
    // Lo guardado pasa a ser el nuevo punto de partida del formulario.
    _inicio['gz'] = _gz.text;
    _inicio['fu'] = _fuera.text;
    _inicio['me'] = _men.text;
    aviso(
      context,
      'Precios guardados. Se aplican a los pedidos que se repartan desde ahora.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Precios por libra'),
        actions: const [BotonAyuda('Precios', ayudaPrecios)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoNumero(
            controller: _gz,
            etiqueta: 'Pollo en Guayzimi',
            sufijo: 'USD/lb',
          ),
          const SizedBox(height: 12),
          CampoNumero(
            controller: _fuera,
            etiqueta: 'Pollo fuera de Guayzimi',
            sufijo: 'USD/lb',
          ),
          const SizedBox(height: 12),
          CampoNumero(
            controller: _men,
            etiqueta: 'Menudencia (ambas zonas)',
            sufijo: 'USD/lb',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _guardar,
            icon: const Icon(Icons.save),
            label: const Text('Guardar precios'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Cada pedido guarda el precio con el que se calculó; cambiar el precio no altera pedidos ya entregados.',
          ),
        ],
      ),
    );
  }
}
