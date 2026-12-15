import 'package:flutter/material.dart';

import '../../app/selector_dia.dart';
import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class SobrantesPage extends StatelessWidget {
  const SobrantesPage({super.key});

  @override
  Widget build(BuildContext context) => ConDia(
    builder: (context, f, selector) {
      final n = StoreScope.of(context).negocio;
      final esHoy = f == hoy();
      final dif = n.diferenciaDelDia(f);
      final so = n.sobrantesDe(f);
      final regs = n.movimientos
          .where((m) => m.tipo == TipoMovimiento.sobrante && m.fecha == f)
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: Text(
            esHoy ? 'Sobrantes de hoy' : 'Sobrantes · ${fechaCorta(f)}',
          ),
          actions: const [BotonAyuda('Sobrantes', ayudaSobrantes)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            selector,
            Wrap(
              children: [
                Dato(
                  dif >= 0 ? 'Sobrantes del día' : 'Faltantes del día',
                  '${dif.abs()}',
                ),
                Dato('En el camión para venta en ruta', '${so.disponibles}'),
                Dato('Publicados para venta', '${so.publicados}'),
                Dato('Sin destino', '${so.sinDestino}'),
                Dato('En refrigeración', '${so.refrigerados}'),
              ],
            ),
            const SizedBox(height: 12),
            if (esHoy) ...[
              if (so.disponibles <= 0)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'No sobraron pollos en el camión: no hay nada que '
                    'publicar ni refrigerar.',
                    style: TextStyle(fontSize: 17),
                  ),
                ),
              FilledButton.icon(
                onPressed: so.sinDestino > 0
                    ? () => _registrar(context, destinoVenta, so.sinDestino)
                    : null,
                style: botonDeColor(const Color(0xFF00796B)),
                icon: const Icon(Icons.storefront),
                label: const Text('Publicar para venta'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: so.disponibles > 0
                    ? () => _registrar(context, destinoFrio, so.disponibles)
                    : null,
                style: botonDeColor(const Color(0xFF0277BD)),
                icon: const Icon(Icons.ac_unit),
                label: const Text('Pasar a refrigeración'),
              ),
            ],
            const Titulo('Registros'),
            if (regs.isEmpty)
              Vacio(esHoy ? 'Sin registros hoy' : 'Sin registros ese día'),
            for (final m in regs)
              Fila(
                icono: m.detalle == destinoVenta
                    ? Icons.storefront
                    : Icons.ac_unit,
                color: m.detalle == destinoVenta
                    ? const Color(0xFF00796B)
                    : const Color(0xFF0277BD),
                titulo: '${m.cantidad} pollos',
                detalle:
                    '${m.detalle}\n${fechaHora(m.creado)} · ${n.nombreUsuario(m.usuarioId)}',
              ),
          ],
        ),
      );
    },
  );

  Future<void> _registrar(
    BuildContext context,
    String destino,
    int maximo,
  ) async {
    final cantidad = TextEditingController(text: '$maximo');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.ac_unit, size: 44, color: Color(0xFF0277BD)),
        title: Text(
          destino == destinoVenta
              ? 'Publicar para venta'
              : 'Pasar a refrigeración',
        ),
        content: CampoNumero(
          controller: cantidad,
          etiqueta: 'Pollos',
          decimal: false,
          autofocus: true,
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = leerEntero(cantidad.text);
    if (q == null || q <= 0 || q > maximo) {
      aviso(context, 'Escribe una cantidad entre 1 y $maximo');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer((n) => n.registrarSobrante(store.uid, q, destino));
  }
}
