import 'package:flutter/material.dart';

import '../../app/avisos.dart';
import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/graficos.dart';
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
              Dato('Faenados y cargados', '$stock'),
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
          const AvisoPedidosViejos(),
          const Titulo('Pedidos'),
          if (lista.isEmpty) const Vacio('No hay pedidos para esta fecha'),
          for (final p in lista)
            Builder(
              builder: (context) {
                // Cómo va el pedido, con su color.
                final (color, icono, estado) = p.anulado
                    ? (Colors.grey, Icons.block, 'Anulado')
                    : p.entregado
                    ? (verde, Icons.check_circle, 'Entregado')
                    : p.pollos > 0 && p.librasPollo <= 0
                    ? (naranja, Icons.scale, 'Falta pesar')
                    : p.repartidorId == null
                    ? (naranja, Icons.person_search, 'Falta repartidor')
                    : (const Color(0xFF1565C0), Icons.local_shipping, 'Listo');
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: color, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RepartoPage(pedidoId: p.id),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: color,
                            child: Icon(icono, color: Colors.white, size: 28),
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
                                    DatoIcono(
                                      Icons.local_shipping,
                                      p.repartidorId == null
                                          ? 'sin repartidor'
                                          : n.nombreUsuario(p.repartidorId),
                                    ),
                                    DatoIcono(
                                      Icons.call_received,
                                      p.origen.nombre,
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
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              EtiquetaEstado(estado, color),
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
    final peso = TextEditingController();
    final menudencia = TextEditingController();
    final repartidores = store.negocio.repartidores;
    // Repartidor: se sugiere según la zona del cliente, pero se puede
    // cambiar o dejar sin asignar.
    String? repartidorId;
    var repartidorElegido = false;
    String? sugeridoPara(String? idCliente) {
      final cl = store.negocio.cliente(idCliente);
      if (cl == null) return null;
      return repartidores.where((u) => u.zona == cl.zona).firstOrNull?.id;
    }

    repartidorId = sugeridoPara(clienteId);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          icon: const Icon(
            Icons.assignment,
            size: 44,
            color: Color(0xFF1565C0),
          ),
          title: const Text('Nuevo pedido'),
          content: SingleChildScrollView(
            child: Column(
              spacing: 14,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Para qué día queda el pedido, bien a la vista.
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event, color: Color(0xFF1565C0)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Para ${_fecha == hoy()
                              ? 'hoy'
                              : _fecha == _manana()
                              ? 'mañana'
                              : 'el día'} ${fechaCorta(_fecha)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: clienteId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    prefixIcon: Icon(Icons.people),
                    hintText: 'Elige el cliente',
                  ),
                  items: [
                    for (final cl in clientes)
                      DropdownMenuItem(
                        value: cl.id,
                        child: Text('${cl.nombre} · ${cl.zona.nombre}'),
                      ),
                  ],
                  onChanged: (v) => set(() {
                    clienteId = v;
                    if (!repartidorElegido) repartidorId = sugeridoPara(v);
                  }),
                ),
                CampoNumero(
                  controller: pollos,
                  etiqueta: 'Pollos',
                  decimal: false,
                  autofocus: true,
                ),
                CampoNumero(
                  controller: peso,
                  etiqueta: 'Peso del pollo (si ya se pesó)',
                  sufijo: 'lb',
                ),
                CampoNumero(
                  controller: menudencia,
                  etiqueta: 'Menudencia (si la pide)',
                  sufijo: 'lb',
                ),
                DropdownButtonFormField<String?>(
                  initialValue: repartidorId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Repartidor',
                    prefixIcon: Icon(Icons.local_shipping),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin asignar todavía'),
                    ),
                    for (final u in repartidores)
                      DropdownMenuItem<String?>(
                        value: u.id,
                        child: Text(u.nombre),
                      ),
                  ],
                  onChanged: (v) => set(() {
                    repartidorId = v;
                    repartidorElegido = true;
                  }),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<OrigenPedido>(
                  isExpanded: true,
                  initialValue: origen,
                  decoration: const InputDecoration(
                    labelText: 'Cómo pidió',
                    prefixIcon: Icon(Icons.call_received),
                  ),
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
            OutlinedButton(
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
    final libras = leerOpcional(peso.text);
    if (libras == null) {
      aviso(context, 'Revisa el peso: el número está mal escrito');
      return;
    }
    store.hacer((n) {
      final p = n.crearPedido(
        store.uid,
        clienteId: clienteId!,
        pollos: q,
        origen: origen,
        librasMenudencia: men,
        repartidorId: repartidorId,
        fecha: _fecha,
      );
      // Si ya se pesó, queda pesado y con su valor desde ahora.
      if (libras > 0) {
        n.repartir(
          store.uid,
          p,
          pollos: q,
          librasPollo: libras,
          librasMenudencia: men,
          repartidorId: repartidorId,
        );
      }
    });
  }
}
