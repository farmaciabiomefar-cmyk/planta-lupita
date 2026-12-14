import 'package:flutter/material.dart';

import '../data/modelos.dart';
import 'formato.dart';
import 'store.dart';
import 'widgets.dart';

/// Pantalla que reemplaza a la de un pedido anulado (por ejemplo, si lo
/// anularon desde otro equipo mientras estaba abierto). Si se le llegó a
/// cobrar sin conexión, permite registrar la devolución del dinero.
Widget pedidoAnulado(Pedido p) => _PedidoAnulado(p);

class _PedidoAnulado extends StatelessWidget {
  const _PedidoAnulado(this.p);

  final Pedido p;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cobrado = store.negocio.excedenteDe(p);
    final rol = store.actual?.rol;
    final puedeCobrar =
        rol == Rol.repartidor || rol == Rol.dueno || rol == Rol.mantenimiento;
    return Scaffold(
      appBar: AppBar(
        title: Text('Pedido #${StoreScope.of(context).negocio.numeroDe(p)}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Este pedido está anulado: ${p.motivoAnulacion}\n'
            'Ya no cuenta en el stock, el reparto, las deudas ni los reportes. '
            'Queda guardado en el historial.',
          ),
          if (store.negocio.saldoDe(p) > 0) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Al cliente se le devolvió ${dinero(store.negocio.saldoDe(p))} '
                  'de más (dos devoluciones sin conexión). Aparece en sus '
                  'deudas y en Cobranza para cobrárselo.',
                ),
              ),
            ),
            if (puedeCobrar)
              FilledButton(
                onPressed: () async {
                  final debe = store.negocio.saldoDe(p);
                  if (!await confirmar(
                    context,
                    'Cobrar lo devuelto de más',
                    'Se registra que el cliente pagó ${dinero(debe)} en efectivo.',
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  // Pudo llegar otro cobro mientras se confirmaba.
                  if (store.negocio.saldoDe(p) != debe) {
                    aviso(
                      context,
                      'El saldo cambió mientras confirmabas (llegó otro cobro). '
                      'Revísalo y vuelve a cobrar.',
                    );
                    return;
                  }
                  store.hacer(
                    (n) =>
                        n.registrarPago(store.uid, p, debe, FormaPago.efectivo),
                  );
                  if (context.mounted) aviso(context, 'Cobro registrado');
                },
                child: Text('Cobrar ${dinero(store.negocio.saldoDe(p))}'),
              ),
          ],
          if (cobrado > 0) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Se cobraron ${dinero(cobrado)} en este pedido anulado. '
                  'Hay que devolvérselos al cliente.',
                ),
              ),
            ),
            if (puedeCobrar)
              FilledButton(
                onPressed: () async {
                  if (!await confirmar(
                    context,
                    'Devolver dinero',
                    'Se registra que se devolvieron ${dinero(cobrado)} al cliente. '
                        'Los cobros originales quedan en el historial.',
                  )) {
                    return;
                  }
                  store.hacer(
                    (n) => n.devolverExcedente(
                      store.uid,
                      p,
                      FormaPago.efectivo,
                      monto: cobrado,
                    ),
                  );
                  if (context.mounted) aviso(context, 'Devolución registrada');
                },
                child: const Text('Devolver al cliente'),
              ),
          ],
        ],
      ),
    );
  }
}

/// Pide el motivo y anula el pedido. Devuelve true si se anuló.
Future<bool> anularPedido(BuildContext context, Pedido p) async {
  final store = StoreScope.read(context);
  final error = store.negocio.errorAnular(p);
  if (error != null) {
    aviso(context, error);
    return false;
  }
  final motivo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.block, size: 44, color: Color(0xFFC62828)),
      title: Text('Anular pedido #${store.negocio.numeroDe(p)}'),
      content: Column(
        spacing: 14,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${store.negocio.nombreCliente(p.clienteId)} · ${p.pollos} pollos.\n'
            'No se borra: deja de contar y queda en el historial.',
          ),
          const SizedBox(height: 8),
          TextField(
            controller: motivo,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Motivo (obligatorio)',
              prefixIcon: Icon(Icons.edit_note),
            ),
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
          child: const Text('Anular'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  if (motivo.text.trim().isEmpty) {
    aviso(context, 'Escribe el motivo');
    return false;
  }
  // Puede haber cambiado mientras el diálogo estaba abierto.
  final error2 = store.negocio.errorAnular(p);
  if (error2 != null) {
    aviso(context, error2);
    return false;
  }
  store.hacer((n) => n.anularPedido(store.uid, p, motivo.text));
  if (!p.anulado) return false;
  aviso(context, 'Pedido #${store.negocio.numeroDe(p)} anulado');
  return true;
}
