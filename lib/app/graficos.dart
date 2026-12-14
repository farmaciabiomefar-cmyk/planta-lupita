import 'package:flutter/material.dart';

import '../data/modelos.dart';

/// Colores fáciles de reconocer, siempre con el mismo significado:
/// verde = listo o pagado, naranja = falta hacer, rojo = debe o problema.
const verde = Color(0xFF2E7D32);
const naranja = Color(0xFFE65100);
const rojo = Color(0xFFC62828);

/// Color e ícono de un pedido según cómo va.
(Color, IconData) colorDePedido(Pedido p, EstadoCobro estado) {
  if (!p.entregado) return (naranja, Icons.local_shipping);
  return switch (estado) {
    EstadoCobro.pagado => (verde, Icons.check_circle),
    EstadoCobro.sinValor => (verde, Icons.check_circle),
    _ => (rojo, Icons.money_off),
  };
}

/// Recuadro de color con un ícono, un número grande y lo que significa.
class Contador extends StatelessWidget {
  const Contador({
    super.key,
    required this.icono,
    required this.numero,
    required this.texto,
    required this.color,
  });

  final IconData icono;
  final String numero;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color, width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, color: color, size: 30),
        Text(
          numero,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// Fila de contadores que reparte el ancho en partes iguales.
class FilaContadores extends StatelessWidget {
  const FilaContadores(this.contadores, {super.key});

  final List<Contador> contadores;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < contadores.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: contadores[i]),
        ],
      ],
    ),
  );
}

/// Un dato chiquito con su ícono: "🐔 7 pollos", "⚖ 25 lb".
class DatoIcono extends StatelessWidget {
  const DatoIcono(this.icono, this.texto, {super.key});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icono, size: 20, color: Colors.black54),
      const SizedBox(width: 4),
      Flexible(child: Text(texto, style: const TextStyle(fontSize: 16))),
    ],
  );
}

/// Etiqueta de color para el estado ("Pagado", "Pendiente"...).
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.texto, this.color, {super.key});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      texto,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Estilo de botón de color: verde para lo que termina bien (guardar,
/// entregar, cobrar), naranja para dejar algo pendiente.
ButtonStyle botonDeColor(Color color) => FilledButton.styleFrom(
  backgroundColor: color,
  foregroundColor: Colors.white,
  minimumSize: const Size(64, 64),
);
