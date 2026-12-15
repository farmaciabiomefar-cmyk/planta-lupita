import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/graficos.dart';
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
    // Las entregadas y pagadas no se muestran en la lista (ya no hay nada
    // que hacer con ellas), pero se cuentan las de hoy.
    final listas = n.vigentes
        .where(
          (p) =>
              mio(p) &&
              p.entregado &&
              n.saldoDe(p) <= 0 &&
              p.entregadoEn != null &&
              fechaDe(p.entregadoEn!) == hoy(),
        )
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
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: FilaContadores([
              Contador(
                icono: Icons.local_shipping,
                numero: '$pendientes',
                texto: 'por entregar',
                color: naranja,
              ),
              Contador(
                icono: Icons.money_off,
                numero: '$porCobrar',
                texto: 'deben',
                color: rojo,
              ),
              Contador(
                icono: Icons.check_circle,
                numero: '$listas',
                texto: 'listas hoy',
                color: verde,
              ),
            ]),
          ),
          if (lista.isEmpty) const Vacio('No hay entregas asignadas'),
          for (final p in lista)
            Builder(
              builder: (context) {
                final estado = n.estadoDe(p);
                final (color, icono) = colorDePedido(p, estado);
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: color, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EntregaPage(pedidoId: p.id),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: color,
                            child: Icon(icono, color: Colors.white, size: 30),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.nombreCliente(p.clienteId),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    DatoIcono(Icons.tag, n.numeroDe(p)),
                                    DatoIcono(
                                      Icons.egg_alt,
                                      '${p.pollos} pollos',
                                    ),
                                    if (p.librasPollo > 0)
                                      DatoIcono(Icons.scale, lb(p.librasPollo)),
                                    if (p.librasMenudencia > 0)
                                      DatoIcono(
                                        Icons.restaurant,
                                        'menud. ${lb(p.librasMenudencia)}',
                                      ),
                                    if (p.fecha != f)
                                      DatoIcono(
                                        Icons.event,
                                        'del ${fechaCorta(p.fecha)}',
                                      ),
                                    if (!esRepartidor)
                                      DatoIcono(
                                        Icons.person,
                                        n.nombreUsuario(p.repartidorId),
                                      ),
                                  ],
                                ),
                                if (sello(n, p).isNotEmpty)
                                  Text(
                                    sello(n, p),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                p.valor > 0 ? dinero(p.valor) : 'Sin pesar',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              EtiquetaEstado(
                                p.entregado ? estado.nombre : 'Por entregar',
                                color,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
