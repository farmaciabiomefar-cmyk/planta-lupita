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
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    );
  }
}

/// Tarjeta pequeña con un dato y su etiqueta.
class Dato extends StatelessWidget {
  const Dato(this.etiqueta, this.valor, {super.key, this.color});

  final String etiqueta;
  final String valor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      width: 170,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta, style: t.bodySmall),
              const SizedBox(height: 4),
              Text(
                valor,
                style: t.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Titulo extends StatelessWidget {
  const Titulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 20),
    ),
  );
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
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: color),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(titulo),
          content: SingleChildScrollView(
            child: Column(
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
      icon: const Icon(Icons.help_outline),
      label: const Text('Ayuda'),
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
