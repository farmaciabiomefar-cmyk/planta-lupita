import 'package:flutter/material.dart';

import '../data/modelos.dart';
import 'formato.dart';

/// Pantalla que se puede ver para cualquier día: guarda el día elegido y
/// arma la pantalla con [builder] (que recibe el día y el selector para
/// ponerlo arriba). Empieza en hoy.
class ConDia extends StatefulWidget {
  const ConDia({super.key, required this.builder});

  final Widget Function(BuildContext context, String fecha, Widget selector)
  builder;

  @override
  State<ConDia> createState() => _ConDiaState();
}

class _ConDiaState extends State<ConDia> {
  String _fecha = hoy();

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _fecha,
    SelectorDia(fecha: _fecha, alCambiar: (f) => setState(() => _fecha = f)),
  );
}

/// Opciones grandes "Hoy · Ayer · Elegir día" para ver otro día. Si no es
/// hoy, avisa que se está viendo otro día.
class SelectorDia extends StatelessWidget {
  const SelectorDia({super.key, required this.fecha, required this.alCambiar});

  final String fecha;
  final ValueChanged<String> alCambiar;

  static String ayer() =>
      fechaDe(DateTime.now().subtract(const Duration(days: 1)));

  Future<void> _elegir(BuildContext context) async {
    final ahora = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(fecha) ?? ahora,
      firstDate: DateTime(ahora.year - 2),
      lastDate: ahora,
      helpText: 'Elige el día',
      cancelText: 'Cancelar',
      confirmText: 'Ver ese día',
    );
    if (d != null) alCambiar(fechaDe(d));
  }

  @override
  Widget build(BuildContext context) {
    final h = hoy();
    final a = ayer();
    final otro = fecha != h && fecha != a;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Hoy'),
              selected: fecha == h,
              onSelected: (_) => alCambiar(h),
            ),
            ChoiceChip(
              label: const Text('Ayer'),
              selected: fecha == a,
              onSelected: (_) => alCambiar(a),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.calendar_month, size: 20),
              label: Text(otro ? fechaCorta(fecha) : 'Elegir día'),
              selected: otro,
              onSelected: (_) => _elegir(context),
            ),
          ],
        ),
        if (fecha != h)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Estás viendo ${diaConNombre(fecha)}. Para registrar algo, '
              'vuelve a "Hoy".',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1565C0),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
