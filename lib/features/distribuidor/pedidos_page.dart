import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';
import '../dueno/clientes_page.dart';
import 'reparto_page.dart';

class PedidosPage extends StatefulWidget {
  const PedidosPage({super.key});

  @override
  State<PedidosPage> createState() => _PedidosPageState();
}

class _PedidosPageState extends State<PedidosPage> {
  String _fecha = hoy();

  String _manana() => fechaDe(DateTime.now().add(const Duration(days: 1)));

  Future<void> _elegirFecha() async {
    final p = _fecha.split('-').map(int.parse).toList();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(p[0], p[1], p[2]),
      firstDate: DateTime(2026),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (d != null) setState(() => _fecha = fechaDe(d));
  }

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final lista = n.pedidosDe(_fecha);
    final stock = n.stockDelDia(_fecha);
    final asignados = n.asignadosDelDia(_fecha);
    final dif = n.diferenciaDelDia(_fecha);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Pedidos · ${fechaCorta(_fecha)}'),
        actions: [
          const BotonAyuda('Pedidos y reparto', ayudaPedidos),
          IconButton(
            onPressed: _elegirFecha,
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Cambiar fecha',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _nuevo(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo pedido'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Hoy'),
                selected: _fecha == hoy(),
                onSelected: (_) => setState(() => _fecha = hoy()),
              ),
              ChoiceChip(
                label: const Text('Mañana'),
                selected: _fecha == _manana(),
                onSelected: (_) => setState(() => _fecha = _manana()),
              ),
            ],
          ),
          // Los pedidos que llegan de noche son para la carga de la madrugada.
          if (_fecha == hoy() && DateTime.now().hour >= 17)
            Card(
              color: cs.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Ya es tarde: si estos pedidos son para la carga de la '
                  'madrugada, toca «Mañana» antes de crearlos.',
                  style: TextStyle(color: cs.onTertiaryContainer),
                ),
              ),
            ),
          Wrap(
            children: [
              Dato('Stock del día', '$stock'),
              Dato('Asignados', '$asignados'),
              Dato(
                dif >= 0 ? 'Sin asignar' : 'Faltan',
                '${dif.abs()}',
                color: dif < 0 ? cs.error : null,
              ),
            ],
          ),
          if (dif < 0)
            Card(
              color: cs.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Se pidieron ${dif.abs()} pollos más de los cargados. '
                  'Decide a qué clientes enviarles menos.',
                ),
              ),
            ),
          const Titulo('Pedidos'),
          if (lista.isEmpty) const Vacio('No hay pedidos para esta fecha'),
          for (final p in lista)
            Card(
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RepartoPage(pedidoId: p.id),
                  ),
                ),
                leading: CircleAvatar(child: Text(n.numeroDe(p))),
                title: Text(n.nombreCliente(p.clienteId)),
                subtitle: Text(
                  conSello(
                    [
                      '${p.pollos} pollos',
                      if (p.librasPollo > 0) lb(p.librasPollo),
                      if (p.librasMenudencia > 0)
                        'menudencia ${lb(p.librasMenudencia)}',
                      'Repartidor: ${p.repartidorId == null ? 'sin asignar' : n.nombreUsuario(p.repartidorId)}',
                      p.origen.nombre,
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
                      p.entregado ? 'Entregado' : n.estadoDe(p).nombre,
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

  Future<void> _nuevo(BuildContext context) async {
    final store = StoreScope.read(context);
    final clientes =
        store.negocio.clientes.where((c) => c.activo && !c.eliminado).toList()
          ..sort(
            (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
          );
    // Nunca se elige un cliente solo: hay que escogerlo (salvo el que se
    // acaba de crear aquí mismo).
    String? clienteId;
    if (clientes.isEmpty) {
      final c = await editarCliente(context, null);
      if (c == null || !context.mounted) return;
      clientes.add(c);
      clienteId = c.id;
    }
    var origen = OrigenPedido.whatsapp;
    final pollos = TextEditingController();
    final menudencia = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Nuevo pedido'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: clienteId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    hintText: 'Elige el cliente',
                  ),
                  items: [
                    for (final cl in clientes)
                      DropdownMenuItem(
                        value: cl.id,
                        child: Text('${cl.nombre} · ${cl.zona.nombre}'),
                      ),
                  ],
                  onChanged: (v) => set(() => clienteId = v),
                ),
                const SizedBox(height: 8),
                CampoNumero(
                  controller: pollos,
                  etiqueta: 'Pollos',
                  decimal: false,
                  autofocus: true,
                ),
                const SizedBox(height: 8),
                CampoNumero(
                  controller: menudencia,
                  etiqueta: 'Menudencia (si la pide)',
                  sufijo: 'lb',
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<OrigenPedido>(
                  isExpanded: true,
                  initialValue: origen,
                  decoration: const InputDecoration(labelText: 'Cómo pidió'),
                  items: [
                    for (final o in [
                      OrigenPedido.whatsapp,
                      OrigenPedido.manual,
                      OrigenPedido.link,
                    ])
                      DropdownMenuItem(value: o, child: Text(o.nombre)),
                  ],
                  onChanged: (v) => set(() => origen = v ?? origen),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = leerEntero(pollos.text);
    if (clienteId == null || q == null || q <= 0) {
      aviso(context, 'Elige el cliente y escribe cuántos pollos');
      return;
    }
    final men = leerOpcional(menudencia.text);
    if (men == null) {
      aviso(context, 'Revisa la menudencia: el número está mal escrito');
      return;
    }
    final cliente = store.negocio.cliente(clienteId)!;
    // Pudo eliminarse desde otro equipo mientras el diálogo estaba abierto.
    if (cliente.eliminado) {
      aviso(context, '${cliente.nombre} fue eliminado; elige otro cliente');
      return;
    }
    // Repartidor sugerido según la zona del cliente.
    final sugerido = store.negocio.repartidores
        .where((u) => u.zona == cliente.zona)
        .firstOrNull;
    store.hacer(
      (n) => n.crearPedido(
        store.uid,
        clienteId: clienteId!,
        pollos: q,
        origen: origen,
        librasMenudencia: men,
        repartidorId: sugerido?.id,
        fecha: _fecha,
      ),
    );
  }
}
