import 'package:flutter/material.dart';

import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

const destinoVenta = 'Venta';
const destinoFrio = 'Refrigeración';

class SobrantesPage extends StatelessWidget {
  const SobrantesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final f = hoy();
    final dif = n.diferenciaDelDia(f);
    final venta = n.sobrantesRegistrados(f, destinoVenta);
    final frio = n.sobrantesRegistrados(f, destinoFrio);
    final libres = dif - venta - frio;
    final regs = n.movimientos
        .where((m) => m.tipo == TipoMovimiento.sobrante && m.fecha == f)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Sobrantes de hoy')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            children: [
              Dato(
                dif >= 0 ? 'Sobrantes del día' : 'Faltantes del día',
                '${dif.abs()}',
              ),
              Dato('Publicados para venta', '$venta'),
              Dato('En refrigeración', '$frio'),
              Dato('Sin destino', '${libres < 0 ? 0 : libres}'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: dif > 0
                    ? () => _registrar(context, destinoVenta, libres)
                    : null,
                icon: const Icon(Icons.sell),
                label: const Text('Publicar para venta'),
              ),
              FilledButton.tonalIcon(
                onPressed: dif > 0
                    ? () => _registrar(context, destinoFrio, libres)
                    : null,
                icon: const Icon(Icons.ac_unit),
                label: const Text('Pasar a refrigeración'),
              ),
            ],
          ),
          const Titulo('Registros'),
          if (regs.isEmpty) const Vacio('Sin registros hoy'),
          for (final m in regs)
            ListTile(
              leading: Icon(
                m.detalle == destinoVenta ? Icons.sell : Icons.ac_unit,
              ),
              title: Text('${m.cantidad} pollos · ${m.detalle}'),
              subtitle: Text(
                '${hora(m.creado)} · ${n.nombreUsuario(m.usuarioId)}',
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _registrar(
    BuildContext context,
    String destino,
    int sugerido,
  ) async {
    final cantidad = TextEditingController(
      text: sugerido > 0 ? '$sugerido' : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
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
          TextButton(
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
    if (q == null || q <= 0) {
      aviso(context, 'Escribe una cantidad válida');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer(
      (n) => n.registrarMovimiento(
        store.uid,
        TipoMovimiento.sobrante,
        q,
        detalle: destino,
      ),
    );
  }
}
