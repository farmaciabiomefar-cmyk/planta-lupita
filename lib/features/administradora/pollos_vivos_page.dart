import 'package:flutter/material.dart';

import '../../app/selector_dia.dart';
import '../../app/avisos.dart';
import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

const motivosBaja = ['Muerto', 'Descartado'];

class PollosVivosPage extends StatelessWidget {
  const PollosVivosPage({super.key});

  @override
  Widget build(BuildContext context) => ConDia(
    builder: (context, f, selector) {
      final n = StoreScope.of(context).negocio;
      final esHoy = f == hoy();
      final movs = n.movimientos
          .where(
            (m) =>
                m.fecha == f &&
                (m.tipo == TipoMovimiento.ingresoVivo ||
                    m.tipo == TipoMovimiento.baja ||
                    m.tipo == TipoMovimiento.faenamiento),
          )
          .toList()
          .reversed
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Pollos vivos y faenamiento'),
          actions: const [BotonAyuda('Pollos vivos', ayudaPollosVivos)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            selector,
            const AvisoFaenamiento(enPollosVivos: true),
            Wrap(
              children: [
                Dato(
                  esHoy ? 'Vivos en el camal' : 'Vivos al cerrar el día',
                  '${esHoy ? n.stockVivoActual : n.stockVivoAl(f)}',
                ),
                Dato(
                  esHoy ? 'Ingresados hoy' : 'Ingresados',
                  '${n.totalMovimientos(TipoMovimiento.ingresoVivo, fecha: f)}',
                ),
                Dato(
                  esHoy ? 'Faenados hoy' : 'Faenados',
                  '${n.totalMovimientos(TipoMovimiento.faenamiento, fecha: f)}',
                ),
                Dato(
                  esHoy ? 'Bajas hoy' : 'Bajas',
                  '${n.totalMovimientos(TipoMovimiento.baja, fecha: f)}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Solo se registra en el día de hoy.
            if (esHoy) ...[
              // Un botón grande por renglón, cada uno con su color.
              FilledButton.icon(
                onPressed: () => _ingreso(context),
                style: botonDeColor(verde),
                icon: const Icon(Icons.add_circle),
                label: const Text('Ingreso de pollos vivos'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _baja(context),
                style: botonDeColor(rojo),
                icon: const Icon(Icons.heart_broken),
                label: const Text('Muertos o descartados'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _faenamiento(context),
                style: botonDeColor(const Color(0xFFEF6C00)),
                icon: const Icon(Icons.content_cut),
                label: const Text('Faenamiento del día'),
              ),
            ],
            Titulo(esHoy ? 'Registros de hoy' : 'Registros del día'),
            if (movs.isEmpty)
              Vacio(esHoy ? 'Sin registros hoy' : 'Sin registros ese día'),
            for (final m in movs)
              Fila(
                icono: switch (m.tipo) {
                  TipoMovimiento.ingresoVivo => Icons.add_circle,
                  TipoMovimiento.baja => Icons.heart_broken,
                  _ => Icons.content_cut,
                },
                color: switch (m.tipo) {
                  TipoMovimiento.ingresoVivo => verde,
                  TipoMovimiento.baja => rojo,
                  _ => const Color(0xFFEF6C00),
                },
                titulo: switch (m.tipo) {
                  TipoMovimiento.ingresoVivo => 'Llegaron ${m.cantidad} pollos',
                  TipoMovimiento.baja => 'Muertos o descartados: ${m.cantidad}',
                  _ => 'Faenados: ${m.cantidad}',
                },
                detalle: [
                  if (m.tipo == TipoMovimiento.ingresoVivo)
                    'De ${n.proveedor(m.proveedorId)?.nombre ?? 'sin proveedor'}',
                  if (m.tipo == TipoMovimiento.baja && m.detalle.isNotEmpty)
                    m.detalle,
                  '${fechaHora(m.creado)} · ${n.nombreUsuario(m.usuarioId)}',
                ].join('\n'),
              ),
          ],
        ),
      );
    },
  );

  Future<void> _ingreso(BuildContext context) async {
    final store = StoreScope.read(context);
    final provs = store.negocio.proveedores;
    // Nunca se elige un proveedor solo: hay que escogerlo.
    String? proveedorId;
    final cantidad = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          icon: const Icon(
            Icons.add_circle,
            size: 44,
            color: Color(0xFF2E7D32),
          ),
          title: const Text('Ingreso de pollos vivos'),
          content: Column(
            spacing: 14,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (provs.isEmpty)
                const Text(
                  'No hay proveedores. Puedes agregarlos en Proveedores.',
                )
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: proveedorId,
                  decoration: const InputDecoration(
                    labelText: 'Proveedor',
                    prefixIcon: Icon(Icons.agriculture),
                    hintText: 'Elige el proveedor',
                  ),
                  items: [
                    for (final p in provs)
                      DropdownMenuItem(value: p.id, child: Text(p.nombre)),
                  ],
                  onChanged: (v) => set(() => proveedorId = v),
                ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: cantidad,
                etiqueta: 'Cantidad de pollos',
                decimal: false,
                autofocus: true,
              ),
            ],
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
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = leerEntero(cantidad.text);
    if (q == null || q <= 0) {
      aviso(context, 'Escribe una cantidad válida');
      return;
    }
    if (provs.isNotEmpty && proveedorId == null) {
      aviso(context, 'Elige el proveedor');
      return;
    }
    store.hacer(
      (n) => n.registrarMovimiento(
        store.uid,
        TipoMovimiento.ingresoVivo,
        q,
        proveedorId: proveedorId,
      ),
    );
  }

  Future<void> _baja(BuildContext context) async {
    final store = StoreScope.read(context);
    var motivo = motivosBaja.first;
    final cantidad = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          icon: const Icon(
            Icons.heart_broken,
            size: 44,
            color: Color(0xFFC62828),
          ),
          title: const Text('Pollos muertos o descartados'),
          content: Column(
            spacing: 14,
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: motivo,
                decoration: const InputDecoration(
                  labelText: 'Motivo',
                  prefixIcon: Icon(Icons.edit_note),
                ),
                items: [
                  for (final m in motivosBaja)
                    DropdownMenuItem(value: m, child: Text(m)),
                ],
                onChanged: (v) => set(() => motivo = v ?? motivo),
              ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: cantidad,
                etiqueta: 'Cantidad',
                decimal: false,
                autofocus: true,
              ),
            ],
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
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = leerEntero(cantidad.text);
    if (q == null || q <= 0) {
      aviso(context, 'Escribe una cantidad válida');
      return;
    }
    store.hacer(
      (n) => n.registrarMovimiento(
        store.uid,
        TipoMovimiento.baja,
        q,
        detalle: motivo,
      ),
    );
  }

  Future<void> _faenamiento(BuildContext context) async {
    final store = StoreScope.read(context);
    final cantidad = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.content_cut, size: 44, color: Color(0xFFEF6C00)),
        title: const Text('Faenamiento del día'),
        content: CampoNumero(
          controller: cantidad,
          etiqueta: 'Pollos faenados',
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
    if (q == null || q <= 0) {
      aviso(context, 'Escribe una cantidad válida');
      return;
    }
    if (q > store.negocio.stockVivoActual &&
        !await confirmar(
          context,
          'Revisa la cantidad',
          'Registras $q faenados pero en el camal hay ${store.negocio.stockVivoActual} vivos. ¿Registrar igual?',
        )) {
      return;
    }
    store.hacer(
      (n) => n.registrarMovimiento(store.uid, TipoMovimiento.faenamiento, q),
    );
  }
}
