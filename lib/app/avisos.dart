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
    // Fondo claro y parejo (sin mezclarse con el color de la pantalla).
    color: Color.lerp(Colors.white, color, 0.07),
    surfaceTintColor: Colors.transparent,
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
/// Muestra los 3 primeros; el resto con "Ver todos".
class AvisoPedidosViejos extends StatefulWidget {
  const AvisoPedidosViejos({super.key});

  @override
  State<AvisoPedidosViejos> createState() => _AvisoPedidosViejosState();
}

class _AvisoPedidosViejosState extends State<AvisoPedidosViejos> {
  var _todos = false;

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final viejos = n.pedidosSinCerrar(hoy());
    if (viejos.isEmpty) return const SizedBox.shrink();
    final total = viejos.fold(0.0, (s, p) => s + p.valor);
    final visibles = _todos ? viejos : viejos.take(3).toList();
    String corta(String f) {
      final p = f.split('-');
      return p.length == 3 ? '${p[2]}/${p[1]}' : f;
    }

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
        for (final p in visibles)
          Fila(
            icono: Icons.local_shipping,
            color: naranja,
            titulo: n.nombreCliente(p.clienteId),
            detalle:
                '#${n.numeroDe(p)} · ${corta(p.fecha)} · '
                '${p.repartidorId == null ? 'sin repartidor' : n.nombreUsuario(p.repartidorId)}',
            derecha: dinero(p.valor),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RepartoPage(pedidoId: p.id)),
            ),
          ),
        if (viejos.length > 3)
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _todos = !_todos),
              icon: Icon(_todos ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _todos ? 'Mostrar menos' : 'Ver los ${viejos.length}',
              ),
            ),
          ),
      ],
    );
  }
}

/// Se cargaron al camión más pollos de los que se registraron como
/// faenados: el número de vivos del camal queda más alto de lo real.
class AvisoFaenamiento extends StatelessWidget {
  const AvisoFaenamiento({super.key, this.enPollosVivos = false});

  /// En la misma pantalla de Pollos vivos se indica el botón de abajo.
  final bool enPollosVivos;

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
          'real. Regístralos ${enPollosVivos ? 'con el botón naranja de abajo' : 'en Pollos vivos'}, '
          '"Faenamiento del día".',
    );
  }
}
