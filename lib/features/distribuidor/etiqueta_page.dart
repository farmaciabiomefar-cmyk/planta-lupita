import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/anular.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';

/// Vista previa de la etiqueta adhesiva de la funda. La impresión por
/// Bluetooth se conecta cuando se compre la impresora (ver Ajustes).
class EtiquetaPage extends StatelessWidget {
  const EtiquetaPage({super.key, required this.pedidoId});

  final String pedidoId;

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final p = n.pedido(pedidoId)!;
    if (p.anulado) return pedidoAnulado(p);
    final a = n.ajustes;
    const negro = TextStyle(color: Colors.black);
    return Scaffold(
      appBar: AppBar(title: Text('Etiqueta · pedido #${n.numeroDe(p)}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black),
              ),
              child: DefaultTextStyle(
                style: negro.copyWith(fontSize: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.campo('planta'))
                      Text(
                        a.nombrePlanta,
                        style: negro.copyWith(fontWeight: FontWeight.bold),
                      ),
                    if (a.campo('cliente'))
                      Text(
                        n.nombreCliente(p.clienteId),
                        style: negro.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (a.campo('cantidadPeso'))
                                Text(
                                  '${p.pollos} pollos · ${lb(p.librasPollo)}',
                                ),
                              if (a.campo('cantidadPeso') &&
                                  p.librasMenudencia > 0)
                                Text('Menudencia ${lb(p.librasMenudencia)}'),
                              if (a.campo('valor'))
                                Text(
                                  'Cobrar ${dinero(p.valor)}',
                                  style: negro.copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              if (a.campo('repartidor'))
                                Text(
                                  'Entrega: ${n.nombreUsuario(p.repartidorId)}',
                                ),
                              if (a.campo('fechaNumero'))
                                Text(
                                  '${fechaCorta(p.fecha)} · Pedido #${n.numeroDe(p)}',
                                ),
                            ],
                          ),
                        ),
                        if (a.campo('qr'))
                          QrImageView(
                            data: 'LUPITA:${p.id}',
                            size: 96,
                            backgroundColor: Colors.white,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => aviso(
              context,
              a.impresoraModelo.isEmpty
                  ? 'Cuando compren la impresora, anota el modelo en Ajustes para conectarla.'
                  : 'La impresión por Bluetooth con ${a.impresoraModelo} llega en la versión 2.',
            ),
            icon: const Icon(Icons.print),
            label: const Text('Imprimir'),
          ),
          const SizedBox(height: 8),
          const Text(
            'El repartidor ve esta misma información en su usuario.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
