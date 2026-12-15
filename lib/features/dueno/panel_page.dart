import 'package:flutter/material.dart';

import '../../app/selector_dia.dart';
import '../../app/avisos.dart';
import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class PanelPage extends StatelessWidget {
  const PanelPage({super.key});

  @override
  Widget build(BuildContext context) => ConDia(
    builder: (context, f, selector) {
      final n = StoreScope.of(context).negocio;
      final esHoy = f == hoy();
      final v = n.ventas(desde: f, hasta: f);
      final dif = n.diferenciaDelDia(f);
      final deudaTotal = n.deudores().fold(0.0, (s, e) => s + e.value);
      final cs = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(
          title: Text('Panel · ${fechaCorta(f)}'),
          actions: const [BotonAyuda('Panel del día', ayudaPanel)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            selector,
            const AvisoPedidosViejos(),
            const AvisoFaenamiento(),
            const Titulo('Pollos'),
            Wrap(
              children: [
                Dato(
                  esHoy ? 'Vivos en el camal' : 'Vivos al cerrar el día',
                  '${esHoy ? n.stockVivoActual : n.stockVivoAl(f)}',
                ),
                Dato(
                  esHoy ? 'Cargados hoy' : 'Cargados',
                  '${n.stockDelDia(f)}',
                ),
                Dato(
                  esHoy ? 'Asignados hoy' : 'Asignados',
                  '${n.asignadosDelDia(f)}',
                ),
                Dato(
                  dif >= 0 ? 'Sobrantes' : 'Faltantes',
                  '${dif.abs()}',
                  color: dif < 0 ? cs.error : null,
                ),
              ],
            ),
            Titulo(esHoy ? 'Ventas de hoy' : 'Ventas del día'),
            Wrap(
              children: [
                Dato('Pedidos', '${v.pedidos}'),
                Dato('Vendido', dinero(v.valor)),
                Dato('Cobrado efectivo', dinero(v.cobradoEfectivo)),
                Dato('Cobrado transferencia', dinero(v.cobradoTransferencia)),
                Dato(
                  esHoy ? 'Pendiente de hoy' : 'Pendiente del día',
                  dinero(v.pendiente),
                  color: v.pendiente > 0 ? cs.error : null,
                ),
              ],
            ),
            if (n.pedidosConExcedente().isNotEmpty)
              Card(
                color: cs.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Hay ${n.pedidosConExcedente().length} vueltos pendientes o '
                    'cobros de más (dinero a favor de clientes). '
                    'Revísalos en Reportes o en Resumen de entregas.',
                  ),
                ),
              ),
            const Titulo('Deudas'),
            Wrap(
              children: [
                Dato(
                  'Total por cobrar',
                  dinero(deudaTotal),
                  color: deudaTotal > 0 ? cs.error : null,
                ),
                Dato('Clientes que deben', '${n.deudores().length}'),
              ],
            ),
          ],
        ),
      );
    },
  );
}
