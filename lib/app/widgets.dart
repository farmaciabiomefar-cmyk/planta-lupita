import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mensaje corto abajo de la pantalla. Dura lo suficiente para leerlo con
/// calma y se puede cerrar con la X.
void aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(texto),
        ),
        duration: const Duration(seconds: 6),
        showCloseIcon: true,
      ),
    );
}

Future<bool> confirmar(
  BuildContext context,
  String titulo,
  String texto,
) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.help_outline, size: 48, color: Color(0xFFE65100)),
      title: Text(titulo),
      content: Text(texto),
      actionsOverflowButtonSpacing: 10,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Confirmar'),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Ícono de un campo de números según lo que se escribe en él.
IconData _iconoNumero(String etiqueta) {
  final e = etiqueta.toLowerCase();
  if (e.contains('menudencia')) return Icons.restaurant;
  if (e.contains('precio')) return Icons.sell;
  if (e.contains('peso') || e.contains('libra')) return Icons.scale;
  if (e.contains('monto') || e.contains('vuelto') || e.contains('paga')) {
    return Icons.payments;
  }
  if (e.contains('pollo') || e.contains('cantidad') || e.contains('faenado')) {
    return Icons.egg_alt;
  }
  return Icons.pin;
}

/// Campo de texto para números (acepta coma o punto).
class CampoNumero extends StatelessWidget {
  const CampoNumero({
    super.key,
    required this.controller,
    required this.etiqueta,
    this.decimal = true,
    this.sufijo,
    this.onChanged,
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String etiqueta;
  final bool decimal;
  final String? sufijo;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      enabled: enabled,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      // Solo números bien escritos: enteros, o con hasta 2 decimales.
      inputFormatters: [
        TextInputFormatter.withFunction(
          (antes, ahora) =>
              RegExp(decimal ? r'^\d*([.,]\d{0,2})?$' : r'^\d*$')
                  .hasMatch(ahora.text)
              ? ahora
              : antes,
        ),
      ],

      decoration: InputDecoration(
        labelText: etiqueta,
        suffixText: sufijo,
        prefixIcon: Icon(_iconoNumero(etiqueta)),
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    );
  }
}

/// Ícono y color de un dato según lo que dice su etiqueta, para que se
/// reconozca de un vistazo en todas las pantallas.
(IconData, Color) _aspecto(String etiqueta) {
  final e = etiqueta.toLowerCase();
  bool tiene(List<String> palabras) => palabras.any(e.contains);
  if (tiene(['muerto', 'baja', 'descart'])) {
    return (Icons.heart_broken, const Color(0xFFB71C1C));
  }
  if (tiene(['falta', 'faltante'])) {
    return (Icons.warning_amber, const Color(0xFFC62828));
  }
  if (tiene(['vuelto'])) {
    return (Icons.currency_exchange, const Color(0xFFC62828));
  }
  if (tiene(['deben', 'por cobrar', 'pendiente', 'sin pago', 'abono'])) {
    return (Icons.money_off, const Color(0xFFC62828));
  }
  if (tiene(['saldo a favor'])) {
    return (Icons.savings, const Color(0xFF00838F));
  }
  if (tiene(['transferencia'])) {
    return (Icons.account_balance, const Color(0xFF1565C0));
  }
  if (tiene(['efectivo', 'cobrado', 'pagos'])) {
    return (Icons.payments, const Color(0xFF2E7D32));
  }
  if (tiene(['refrigera'])) {
    return (Icons.ac_unit, const Color(0xFF0277BD));
  }
  if (tiene(['publicado'])) {
    return (Icons.storefront, const Color(0xFF00796B));
  }
  if (tiene(['sobrante', 'sin destino'])) {
    return (Icons.inventory_2, const Color(0xFF00838F));
  }
  if (tiene(['cargado', 'camión', 'stock del día'])) {
    return (Icons.local_shipping, const Color(0xFF5D4037));
  }
  if (tiene(['vendido', 'venta'])) {
    return (Icons.sell, const Color(0xFF2E7D32));
  }
  if (tiene(['sin asignar'])) {
    return (Icons.assignment_late, const Color(0xFFE65100));
  }
  if (tiene(['asignado'])) {
    return (Icons.assignment_ind, const Color(0xFF1565C0));
  }
  if (tiene(['hecha'])) return (Icons.check_circle, const Color(0xFF2E7D32));
  if (tiene(['entrega', 'sin entregar'])) {
    return (Icons.local_shipping, const Color(0xFFE65100));
  }
  if (tiene(['faenado'])) {
    return (Icons.content_cut, const Color(0xFFEF6C00));
  }
  if (tiene(['vivo', 'ingresado'])) {
    return (Icons.egg_alt, const Color(0xFFEF6C00));
  }
  if (tiene(['libra'])) {
    return (Icons.scale, const Color(0xFF6D4C41));
  }
  if (tiene(['pollo'])) {
    return (Icons.egg_alt, const Color(0xFFEF6C00));
  }
  if (tiene(['pedido'])) {
    return (Icons.assignment, const Color(0xFF1565C0));
  }
  if (tiene(['cliente'])) {
    return (Icons.people, const Color(0xFFAD1457));
  }
  if (tiene(['usuario'])) {
    return (Icons.manage_accounts, const Color(0xFF455A64));
  }
  if (tiene(['cambio', 'enviar'])) {
    return (Icons.cloud_upload, const Color(0xFF455A64));
  }
  if (tiene(['estado'])) {
    return (Icons.info, const Color(0xFF455A64));
  }
  return (Icons.circle, const Color(0xFF455A64));
}

/// Recuadro con un dato: ícono y color según lo que es, etiqueta y el
/// número grande. Si [color] llega (por ejemplo rojo porque hay deuda), el
/// número se pinta de ese color.
class Dato extends StatelessWidget {
  const Dato(this.etiqueta, this.valor, {super.key, this.color});

  final String etiqueta;
  final String valor;
  final Color? color;

  static final _cero = RegExp(r'^\$?0(\.0+)?( lb)?( \(0%\))?$');

  @override
  Widget build(BuildContext context) {
    var (icono, tono) = _aspecto(etiqueta);
    // Un cero en algo malo (deudas, muertos, faltantes) es buena noticia:
    // va en verde, no en rojo.
    // (También "sin asignar", "sin entregar", "sin destino" en cero.)
    final esRojo =
        tono == const Color(0xFFC62828) ||
        tono == const Color(0xFFB71C1C) ||
        etiqueta.toLowerCase().startsWith('sin ');
    if (esRojo && _cero.hasMatch(valor.trim())) {
      tono = const Color(0xFF2E7D32);
    }
    // En el celular, dos recuadros iguales por fila, sin huecos.
    final ancho = MediaQuery.sizeOf(context).width;
    final w = ancho < 560 ? ((ancho - 34) / 2).floorToDouble() : 180.0;
    return SizedBox(
      width: w,
      child: Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: tono.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(16),
          border: Border(left: BorderSide(color: tono, width: 6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: tono, size: 26),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    etiqueta,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              valor,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: color ?? Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Titulo extends StatelessWidget {
  const Titulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 4, 8),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 21, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class Vacio extends StatelessWidget {
  const Vacio(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: Text(
        texto,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18),
      ),
    ),
  );
}

/// Botón "Ayuda" para la barra de arriba: abre los pasos de la pantalla en
/// palabras sencillas, con letra grande.
class BotonAyuda extends StatelessWidget {
  const BotonAyuda(this.titulo, this.pasos, {super.key});

  final String titulo;
  final List<String> pasos;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).appBarTheme.foregroundColor;
    // Ícono arriba y "Ayuda" abajo: ocupa poco ancho y deja ver el título.
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(56, 56),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.lightbulb, size: 48, color: Color(0xFF1565C0)),
          title: Text(titulo),
          content: SingleChildScrollView(
            child: Column(
              spacing: 14,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < pasos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pasos[i],
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Entendido'),
            ),
          ],
        ),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.help_outline, size: 26),
          Text(
            'Ayuda',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Si la persona escribió algo y no lo guardó, el botón "atrás" del
/// teléfono (o la flecha de arriba) pregunta antes de salir, para que no se
/// pierda sin querer. [hayCambios] se vuelve a revisar cuando cambian los
/// [campos] o cuando la pantalla se redibuja.
class CuidarAlSalir extends StatelessWidget {
  const CuidarAlSalir({
    super.key,
    required this.hayCambios,
    this.campos = const [],
    required this.child,
  });

  final bool Function() hayCambios;
  final List<Listenable> campos;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(campos),
    builder: (context, _) => PopScope<Object?>(
      canPop: !hayCambios(),
      onPopInvokedWithResult: (salio, _) async {
        if (salio) return;
        final salir = await confirmar(
          context,
          '¿Salir sin guardar?',
          'Lo que escribiste en esta pantalla todavía no se guardó. '
              'Si sales, se pierde.',
        );
        if (salir && context.mounted) Navigator.of(context).pop();
      },
      child: child,
    ),
  );
}
