import 'package:flutter/material.dart';

import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class ResumenDiaPage extends StatelessWidget {
  const ResumenDiaPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final f = hoy();
    final esRepartidor = store.actual?.rol == Rol.repartidor;
    final v = n.ventas(
      desde: f,
      hasta: f,
      repartidorId: esRepartidor ? store.uid : null,
    );
    final entregados = n.vigentes
        .where(
          (p) =>
              p.entregado &&
              p.entregadoEn != null &&
              fechaDe(p.entregadoEn!) == f &&
              (!esRepartidor || p.entregadoPor == store.uid),
        )
        .length;
    return Scaffold(
      appBar: AppBar(title: Text('Resumen · ${fechaCorta(f)}')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            children: [
              Dato('Entregas hechas', '$entregados'),
              Dato('Pollos', '${v.pollos}'),
              Dato('Libras', lb(v.libras)),
              Dato('Vendido', dinero(v.valor)),
              Dato('Efectivo cobrado', dinero(v.cobradoEfectivo)),
              Dato('Transferencias', dinero(v.cobradoTransferencia)),
              Dato(
                'Quedó pendiente',
                dinero(v.pendiente),
                color: v.pendiente > 0
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'El efectivo cobrado es lo que el repartidor entrega en la oficina al final del día. '
            'Incluye cobros de deudas anteriores.',
          ),
        ],
      ),
    );
  }
}
