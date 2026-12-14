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

/// Fila de lista con dibujo: círculo de color con ícono, nombre grande,
/// detalle debajo y, a la derecha, el dato importante (un monto, una
/// cantidad) con su propio color.
class Fila extends StatelessWidget {
  const Fila({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    this.detalle,
    this.derecha,
    this.colorDerecha,
    this.derechaAbajo,
    this.colorDerechaAbajo,
    this.onTap,
    this.alFinal,
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String? detalle;
  final String? derecha;
  final Color? colorDerecha;
  final String? derechaAbajo;
  final Color? colorDerechaAbajo;
  final VoidCallback? onTap;

  /// Algo extra al final (por ejemplo un botón de editar).
  final Widget? alFinal;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: color.withValues(alpha: 0.6), width: 1.5),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color,
              child: Icon(icono, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (detalle != null && detalle!.isNotEmpty)
                    Text(detalle!, style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
            if (derecha != null || derechaAbajo != null) ...[
              const SizedBox(width: 8),
              // Con letra grande puede no caber todo: el monto se parte en
              // dos renglones antes que tapar el nombre.
              Flexible(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (derecha != null)
                      Text(
                        derecha!,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: colorDerecha ?? Colors.black87,
                        ),
                      ),
                    if (derechaAbajo != null)
                      Text(
                        derechaAbajo!,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colorDerechaAbajo ?? Colors.black87,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (alFinal != null) alFinal!,
            if (onTap != null && alFinal == null)
              Icon(Icons.chevron_right, color: color),
          ],
        ),
      ),
    ),
  );
}

/// Ícono y color de cada puesto, iguales en toda la app.
IconData iconoDeRol(Rol r) => switch (r) {
  Rol.dueno => Icons.workspace_premium,
  Rol.administradora => Icons.badge,
  Rol.cargador => Icons.inventory_2,
  Rol.distribuidor => Icons.assignment,
  Rol.repartidor => Icons.local_shipping,
  Rol.mantenimiento => Icons.build,
};

Color colorDeRol(Rol r) => switch (r) {
  Rol.dueno => const Color(0xFF6A1B9A),
  Rol.administradora => const Color(0xFFAD1457),
  Rol.cargador => const Color(0xFF5D4037),
  Rol.distribuidor => const Color(0xFF1565C0),
  Rol.repartidor => const Color(0xFF2E7D32),
  Rol.mantenimiento => const Color(0xFF424242),
};

/// Ícono y color de un registro del historial según lo que se hizo.
(IconData, Color) aspectoDeCambio(String que) {
  final q = que.toLowerCase();
  bool tiene(List<String> p) => p.any(q.contains);
  if (tiene(['anul', 'elimin', 'desactiv'])) {
    return (Icons.block, rojo);
  }
  if (tiene(['pago', 'cobr', 'abono', 'vuelto', 'saldo', 'devol'])) {
    return (Icons.payments, verde);
  }
  if (tiene(['entreg'])) {
    return (Icons.local_shipping, verde);
  }
  if (tiene(['peso'])) {
    return (Icons.scale, const Color(0xFF6D4C41));
  }
  if (tiene(['pedido', 'repart'])) {
    return (Icons.assignment, const Color(0xFF1565C0));
  }
  if (tiene(['cliente'])) {
    return (Icons.people, const Color(0xFFAD1457));
  }
  if (tiene(['proveedor'])) {
    return (Icons.agriculture, const Color(0xFF558B2F));
  }
  if (tiene(['usuario', 'pin', 'mantenimiento'])) {
    return (Icons.manage_accounts, const Color(0xFF455A64));
  }
  if (tiene(['precio'])) {
    return (Icons.sell, verde);
  }
  if (tiene(['ajuste'])) {
    return (Icons.settings, const Color(0xFF616161));
  }
  if (tiene(['carga'])) {
    return (Icons.local_shipping, const Color(0xFF5D4037));
  }
  if (tiene(['faen', 'vivo', 'ingreso', 'muert', 'baja'])) {
    return (Icons.egg_alt, const Color(0xFFEF6C00));
  }
  if (tiene(['sobrante', 'refrig', 'public'])) {
    return (Icons.inventory_2, const Color(0xFF00838F));
  }
  return (Icons.history, const Color(0xFF616161));
}
