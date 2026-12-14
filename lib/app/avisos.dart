import 'package:flutter/material.dart';

import '../data/modelos.dart';
import '../features/distribuidor/reparto_page.dart';
import 'formato.dart';
import 'graficos.dart';
import 'store.dart';

/// Recuadro de aviso: ícono, título y explicación, con borde de color.
class Aviso extends StatelessWidget {
  const Aviso({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    this.color = naranja,
    this.hijos = const [],
  });

  final IconData icono;
  final String titulo;
  final String texto;
  final Color color;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) => Card(
    color: color.withValues(alpha: 0.08),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: color, width: 2),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(texto, style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
            ],
          ),
          ...hijos,
        ],
      ),
    ),
  );
}

/// Pedidos de días anteriores que no se entregaron ni se anularon. Es
/// plata que se puede olvidar: se muestran con su total para cerrarlos.
class AvisoPedidosViejos extends StatelessWidget {
  const AvisoPedidosViejos({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final viejos = n.pedidosSinCerrar(hoy());
    if (viejos.isEmpty) return const SizedBox.shrink();
    final total = viejos.fold(0.0, (s, p) => s + p.valor);
    const maximo = 8;
    return Aviso(
      icono: Icons.warning_amber,
      titulo:
          '${viejos.length} ${viejos.length == 1 ? 'pedido' : 'pedidos'} '
          'de días anteriores sin entregar',
      texto:
          'Suman ${dinero(total)}. Si ya se entregaron, el repartidor debe '
          'marcarlos en Entregas; si no se van a entregar, hay que anularlos.',
      hijos: [
        const SizedBox(height: 8),
        for (final p in viejos.take(maximo))
          Fila(
            icono: Icons.local_shipping,
            color: naranja,
            titulo: n.nombreCliente(p.clienteId),
            detalle:
                '#${n.numeroDe(p)} · del ${fechaCorta(p.fecha)} · '
                '${p.repartidorId == null ? 'sin repartidor' : n.nombreUsuario(p.repartidorId)}',
            derecha: dinero(p.valor),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RepartoPage(pedidoId: p.id)),
            ),
          ),
        if (viejos.length > maximo)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'y ${viejos.length - maximo} más (todos están en Entregas)',
              style: const TextStyle(fontSize: 16),
            ),
          ),
      ],
    );
  }
}

/// Se cargaron al camión más pollos de los que se registraron como
/// faenados: el número de vivos del camal queda más alto de lo real.
class AvisoFaenamiento extends StatelessWidget {
  const AvisoFaenamiento({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final falta = n.cargadosSinFaenar;
    if (falta == 0) return const SizedBox.shrink();
    return Aviso(
      icono: Icons.content_cut,
      titulo: 'Falta registrar faenamiento',
      texto:
          'Se cargaron al camión $falta pollos más de los que se registraron '
          'como faenados. Por eso "Vivos en el camal" sale más alto de lo '
          'real. Regístralos en Pollos vivos → "Faenamiento del día".',
    );
  }
}
