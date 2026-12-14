import 'package:flutter/material.dart';

import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../core/calculos.dart';
import '../../data/modelos.dart';
import '../dueno/clientes_page.dart';
import 'entrega_page.dart';

/// Venta en ruta a un cliente sin pedido: pollos sobrantes, menudencia o
/// ambas cosas.
class VentaRutaPage extends StatefulWidget {
  const VentaRutaPage({super.key});

  @override
  State<VentaRutaPage> createState() => _VentaRutaPageState();
}

class _VentaRutaPageState extends State<VentaRutaPage> {
  String? _clienteId;
  final _pollos = TextEditingController();
  final _libras = TextEditingController();
  final _menudencia = TextEditingController();

  @override
  void dispose() {
    _pollos.dispose();
    _libras.dispose();
    _menudencia.dispose();
    super.dispose();
  }

  void _crear() {
    // Campos vacíos cuentan como 0: se puede vender solo menudencia.
    final q = _pollos.text.trim().isEmpty ? 0 : leerEntero(_pollos.text);
    final libras = leerOpcional(_libras.text);
    final menudencia = leerOpcional(_menudencia.text);
    if (_clienteId == null) {
      aviso(context, 'Elige el cliente');
      return;
    }
    if (q == null ||
        q < 0 ||
        libras == null ||
        libras < 0 ||
        menudencia == null ||
        menudencia < 0) {
      aviso(context, 'Revisa los números');
      return;
    }
    if (q == 0 && menudencia <= 0) {
      aviso(context, 'Escribe los pollos o las libras de menudencia');
      return;
    }
    if ((q > 0) != (libras > 0)) {
      aviso(context, 'Escribe cuántos pollos y su peso');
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
        librasMenudencia: menudencia,
        repartidorId: store.uid,
      );
      // La venta en ruta se entrega en el momento: queda entregada ya.
      // Si después no se cobra, aparece como deuda en Cobranza (antes
      // quedaba "por entregar" y no se veía como plata pendiente).
      n.marcarEntregado(store.uid, p);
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
            librasMenudencia: redondear(leerNumero(_menudencia.text) ?? 0),
            precioPollo: n.precios.polloPara(c.zona),
            precioMenudencia: n.precios.menudencia,
          );
    return CuidarAlSalir(
      hayCambios: () =>
          [_pollos, _libras, _menudencia].any((c) => c.text.trim().isNotEmpty),
      campos: [_pollos, _libras, _menudencia],
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Venta en ruta'),
          actions: const [BotonAyuda('Venta en ruta', ayudaVentaRuta)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Para vender pollos sobrantes o menudencia a un cliente que no '
              'hizo pedido. Si solo vende menudencia, deja vacíos pollos y '
              'peso.',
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
            CampoNumero(
              controller: _pollos,
              etiqueta: 'Pollos',
              decimal: false,
            ),
            const SizedBox(height: 12),
            CampoNumero(
              controller: _libras,
              etiqueta: 'Peso del pollo',
              sufijo: 'lb',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            CampoNumero(
              controller: _menudencia,
              etiqueta: 'Menudencia',
              sufijo: 'lb',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: verde.withValues(alpha: 0.10),
                border: Border.all(color: verde, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.payments, color: verde, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Valor a cobrar',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    dinero(valor),
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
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
      ),
    );
  }
}
