import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../core/calculos.dart';
import '../../data/modelos.dart';
import '../dueno/clientes_page.dart';
import 'entrega_page.dart';

/// Venta en ruta de pollos sobrantes a un cliente sin pedido.
class VentaRutaPage extends StatefulWidget {
  const VentaRutaPage({super.key});

  @override
  State<VentaRutaPage> createState() => _VentaRutaPageState();
}

class _VentaRutaPageState extends State<VentaRutaPage> {
  String? _clienteId;
  final _pollos = TextEditingController();
  final _libras = TextEditingController();

  @override
  void dispose() {
    _pollos.dispose();
    _libras.dispose();
    super.dispose();
  }

  void _crear() {
    final q = leerEntero(_pollos.text);
    final libras = leerNumero(_libras.text);
    if (_clienteId == null ||
        q == null ||
        q <= 0 ||
        libras == null ||
        libras <= 0) {
      aviso(context, 'Elige el cliente y escribe pollos y peso');
      return;
    }
    final store = StoreScope.read(context);
    if (store.negocio.cliente(_clienteId)?.eliminado ?? true) {
      aviso(context, 'Ese cliente fue eliminado; elige otro');
      setState(() => _clienteId = null);
      return;
    }
    final disponibles = store.negocio.sobrantesDe(hoy()).disponibles;
    if (disponibles < q) {
      aviso(
        context,
        'Solo quedan $disponibles pollos disponibles en el camión hoy (sin contar los refrigerados). '
        'El distribuidor debe resolver el faltante antes de esta venta.',
      );
      return;
    }
    late Pedido p;
    store.hacer((n) {
      p = n.crearPedido(
        store.uid,
        clienteId: _clienteId!,
        pollos: q,
        origen: OrigenPedido.ruta,
        repartidorId: store.uid,
      );
      n.repartir(
        store.uid,
        p,
        pollos: q,
        librasPollo: libras,
        librasMenudencia: 0,
        repartidorId: store.uid,
      );
    });
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => EntregaPage(pedidoId: p.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final clientes = n.clientes.where((c) => c.activo && !c.eliminado).toList()
      ..sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
    // Si el cliente elegido se eliminó o desactivó desde otro equipo, se
    // quita la selección para que el selector no apunte a un cliente oculto.
    if (_clienteId != null && !clientes.any((x) => x.id == _clienteId)) {
      _clienteId = null;
    }
    final c = n.cliente(_clienteId);
    final valor = c == null
        ? 0.0
        : valorPedido(
            librasPollo: redondear(leerNumero(_libras.text) ?? 0),
            librasMenudencia: 0,
            precioPollo: n.precios.polloPara(c.zona),
            precioMenudencia: n.precios.menudencia,
          );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Venta en ruta'),
        actions: const [BotonAyuda('Venta en ruta', ayudaVentaRuta)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Para vender pollos sobrantes a un cliente que no hizo pedido.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            // Se recrea cuando la selección cambia por fuera del selector.
            key: ValueKey(_clienteId),
            initialValue: _clienteId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Cliente',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final cl in clientes)
                DropdownMenuItem(
                  value: cl.id,
                  child: Text('${cl.nombre} · ${cl.zona.nombre}'),
                ),
            ],
            onChanged: (v) => setState(() => _clienteId = v),
          ),
          TextButton.icon(
            onPressed: () async {
              final nuevo = await editarCliente(context, null);
              if (nuevo != null && mounted) {
                setState(() => _clienteId = nuevo.id);
              }
            },
            icon: const Icon(Icons.person_add),
            label: const Text('Cliente nuevo'),
          ),
          const SizedBox(height: 8),
          CampoNumero(controller: _pollos, etiqueta: 'Pollos', decimal: false),
          const SizedBox(height: 12),
          CampoNumero(
            controller: _libras,
            etiqueta: 'Peso',
            sufijo: 'lb',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: const Text('Valor'),
              trailing: Text(
                dinero(valor),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _crear,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Continuar al cobro'),
          ),
        ],
      ),
    );
  }
}
