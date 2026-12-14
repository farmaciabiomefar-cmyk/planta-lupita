import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';
import 'entrega_page.dart';

/// Lista de entregas. El repartidor ve las suyas; el dueño puede filtrar.
class EntregasPage extends StatefulWidget {
  const EntregasPage({super.key});

  @override
  State<EntregasPage> createState() => _EntregasPageState();
}

class _EntregasPageState extends State<EntregasPage> {
  String? _filtro; // repartidor elegido por el dueño; null = todos

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final f = hoy();
    final esRepartidor = store.actual?.rol == Rol.repartidor;
    final repartidorId = esRepartidor ? store.uid : _filtro;
    bool mio(Pedido p) =>
        repartidorId == null || p.repartidorId == repartidorId;
    // Pedidos de hoy, más los de días anteriores sin entregar o con saldo
    // por cobrar (para poder cobrar deudas aunque el cliente no vuelva a pedir).
    bool porAtender(Pedido p) =>
        p.fecha == f ||
        (p.fecha.compareTo(f) < 0 && (!p.entregado || n.saldoDe(p) > 0));
    // También los anulados a los que se les devolvió de más: hay que cobrarlo.
    final lista =
        n.pedidos
            .where(
              (p) =>
                  (!p.anulado || n.saldoDe(p) > 0) && mio(p) && porAtender(p),
            )
            .toList()
          ..sort((a, b) {
            if (a.entregado != b.entregado) return a.entregado ? 1 : -1;
            final fe = a.fecha.compareTo(b.fecha);
            return fe != 0 ? fe : a.numero.compareTo(b.numero);
          });
    final pendientes = lista.where((p) => !p.entregado).length;
    final porCobrar = lista
        .where((p) => p.entregado && n.saldoDe(p) > 0)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: Text(esRepartidor ? 'Mis entregas' : 'Entregas'),
        actions: const [BotonAyuda('Cómo entregar', ayudaEntregas)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (!esRepartidor)
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: _filtro,
              decoration: const InputDecoration(
                labelText: 'Repartidor',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todos'),
                ),
                for (final u in n.repartidores)
                  DropdownMenuItem<String?>(value: u.id, child: Text(u.nombre)),
              ],
              onChanged: (v) => setState(() => _filtro = v),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '$pendientes por entregar · $porCobrar entregadas con deuda',
            ),
          ),
          if (lista.isEmpty) const Vacio('No hay entregas asignadas'),
          for (final p in lista)
            Card(
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EntregaPage(pedidoId: p.id),
                  ),
                ),
                leading: Icon(
                  p.entregado ? Icons.check_circle : Icons.local_shipping,
                  color: p.entregado ? Colors.green : null,
                ),
                title: Text(n.nombreCliente(p.clienteId)),
                subtitle: Text(
                  conSello(
                    [
                      '#${n.numeroDe(p)}',
                      if (p.fecha != f) 'del ${fechaCorta(p.fecha)}',
                      '${p.pollos} pollos',
                      if (p.librasPollo > 0) lb(p.librasPollo),
                      if (!esRepartidor) n.nombreUsuario(p.repartidorId),
                    ].join(' · '),
                    n,
                    p,
                  ),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(p.valor > 0 ? dinero(p.valor) : 'Sin pesar'),
                    Text(
                      n.estadoDe(p).nombre,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
