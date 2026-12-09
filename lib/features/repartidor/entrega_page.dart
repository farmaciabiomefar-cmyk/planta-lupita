import 'package:flutter/material.dart';

import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../core/calculos.dart';
import '../../data/modelos.dart';

/// Entrega y cobro de un pedido: corregir peso, calcular vuelto y registrar
/// pago completo, abono o pendiente. También cobra deudas anteriores.
class EntregaPage extends StatefulWidget {
  const EntregaPage({super.key, required this.pedidoId});

  final String pedidoId;

  @override
  State<EntregaPage> createState() => _EntregaPageState();
}

class _EntregaPageState extends State<EntregaPage> {
  final _monto = TextEditingController();
  var _forma = FormaPago.efectivo;

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  Future<void> _corregirPeso(Pedido p) async {
    final c = TextEditingController(text: '${p.librasPollo}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Corregir peso'),
        content: CampoNumero(
          controller: c,
          etiqueta: 'Peso real',
          sufijo: 'lb',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final v = leerNumero(c.text);
    if (v == null || v <= 0) {
      aviso(context, 'Escribe un peso válido');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer((n) => n.corregirPeso(store.uid, p, v));
    aviso(context, 'Peso corregido. Nuevo valor: ${dinero(p.valor)}');
  }

  Future<void> _cobrar(Pedido p) async {
    final store = StoreScope.read(context);
    final n = store.negocio;
    final monto = leerNumero(_monto.text) ?? 0;
    final saldo = n.saldoDe(p);
    if (monto <= 0) {
      aviso(
        context,
        'Escribe bien cuánto entrega el cliente, o usa "Entregar y dejar pendiente"',
      );
      return;
    }
    final aplicado = monto > saldo ? saldo : monto;
    final cambio = vuelto(monto, saldo);
    final texto = StringBuffer(
      'Cobrar ${dinero(aplicado)} en ${_forma.nombre.toLowerCase()}.',
    );
    if (cambio > 0) texto.write('\nVuelto para el cliente: ${dinero(cambio)}');
    if (cambio < 0) texto.write('\nQueda debiendo ${dinero(-cambio)} (abono).');
    if (!await confirmar(context, 'Confirmar cobro', texto.toString())) return;
    if (!mounted) return;
    store.hacer((n) {
      n.registrarPago(store.uid, p, monto, _forma);
      n.marcarEntregado(store.uid, p);
    });
    _monto.clear();
    aviso(context, 'Entregado · ${n.estadoDe(p).nombre}');
  }

  Future<void> _pendiente(Pedido p) async {
    final n = StoreScope.read(context).negocio;
    if (!await confirmar(
      context,
      'Dejar pendiente',
      'Se entrega sin pago. Queda debiendo ${dinero(n.saldoDe(p))}.',
    )) {
      return;
    }
    if (!mounted) return;
    final store = StoreScope.read(context);
    store.hacer((n) => n.marcarEntregado(store.uid, p));
    aviso(context, 'Entregado · pendiente de pago');
  }

  Future<void> _devolver(Pedido p) async {
    final store = StoreScope.read(context);
    final e = store.negocio.excedenteDe(p);
    if (!await confirmar(
      context,
      'Devolver cobro de más',
      'Se registra que se devolvieron ${dinero(e)} al cliente. '
          'Los cobros originales quedan en el historial.',
    )) {
      return;
    }
    if (!mounted) return;
    store.hacer((n) => n.devolverExcedente(store.uid, p, FormaPago.efectivo));
    aviso(context, 'Devolución registrada');
  }

  Future<void> _aplicar(Pedido desde, Pedido hacia) async {
    final store = StoreScope.read(context);
    if (!await confirmar(
      context,
      'Aplicar a otra deuda',
      'Lo cobrado de más pasa a la deuda del pedido #${hacia.numero}.',
    )) {
      return;
    }
    if (!mounted) return;
    var monto = 0.0;
    store.hacer((n) => monto = n.aplicarExcedente(store.uid, desde, hacia));
    aviso(context, 'Se aplicaron ${dinero(monto)} al pedido #${hacia.numero}');
  }

  Future<void> _cobrarAnterior(Pedido anterior) async {
    final store = StoreScope.read(context);
    final saldo = store.negocio.saldoDe(anterior);
    final c = TextEditingController(text: saldo.toStringAsFixed(2));
    var forma = FormaPago.efectivo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(
            'Cobrar pedido #${anterior.numero} (${fechaCorta(anterior.fecha)})',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Debe ${dinero(saldo)}'),
              const SizedBox(height: 8),
              CampoNumero(
                controller: c,
                etiqueta: 'Monto que paga',
                sufijo: 'USD',
                autofocus: true,
              ),
              const SizedBox(height: 8),
              SegmentedButton<FormaPago>(
                segments: [
                  for (final f in FormaPago.values)
                    ButtonSegment(value: f, label: Text(f.nombre)),
                ],
                selected: {forma},
                onSelectionChanged: (s) => set(() => forma = s.first),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Cobrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final m = leerNumero(c.text) ?? 0;
    if (m <= 0) {
      aviso(context, 'Escribe un monto válido');
      return;
    }
    var aplicado = 0.0;
    store.hacer(
      (n) => aplicado = n.registrarPago(store.uid, anterior, m, forma),
    );
    final cambio = vuelto(m, aplicado);
    aviso(
      context,
      'Cobrado ${dinero(aplicado)}${cambio > 0 ? ' · vuelto ${dinero(cambio)}' : ''}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final p = n.pedido(widget.pedidoId)!;
    final c = n.cliente(p.clienteId);
    final saldo = n.saldoDe(p);
    // Un pedido con pollos no se entrega ni se cobra sin su peso.
    final sinPesar = !p.entregado && p.pollos > 0 && p.librasPollo <= 0;
    final anteriores = n.pendientesDe(p.clienteId, excepto: p.id);
    final deudaAnterior = anteriores.fold(0.0, (s, x) => s + n.saldoDe(x));
    final monto = leerNumero(_monto.text) ?? 0;
    final cambio = vuelto(monto, saldo);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('Entrega #${p.numero}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(c?.nombre ?? '—', style: t.headlineSmall),
          Text(
            [
              c?.zona.nombre ?? '',
              if ((c?.telefono ?? '').isNotEmpty) c!.telefono,
            ].join(' · '),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fila('Pollos', '${p.pollos}'),
                  _fila('Peso', lb(p.librasPollo)),
                  if (p.librasOriginales != null)
                    _fila('Peso original', lb(p.librasOriginales!)),
                  if (p.librasMenudencia > 0)
                    _fila('Menudencia', lb(p.librasMenudencia)),
                  _fila('Precio', '${dinero(p.precioPollo)}/lb'),
                  _fila('Valor', dinero(p.valor)),
                  _fila('Pagado', dinero(n.pagadoDe(p))),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(child: Text('Por cobrar', style: t.titleMedium)),
                      Text(dinero(saldo), style: t.headlineSmall),
                    ],
                  ),
                  if (p.entregado)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Entregado por ${n.nombreUsuario(p.entregadoPor)}'
                        '${p.entregadoEn == null ? '' : ' a las ${hora(p.entregadoEn!)}'} · ${n.estadoDe(p).nombre}',
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (n.excedenteDe(p) > 0)
            Card(
              color: cs.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Se cobró ${dinero(n.excedenteDe(p))} de más en este pedido '
                      '(probablemente dos cobros al mismo tiempo sin conexión).',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => _devolver(p),
                          child: const Text('Devolver al cliente'),
                        ),
                        if (anteriores.isNotEmpty)
                          FilledButton.tonal(
                            onPressed: () => _aplicar(p, anteriores.first),
                            child: Text(
                              'Aplicar a la deuda #${anteriores.first.numero}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (!p.entregado && n.pagadoDe(p) == 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _corregirPeso(p),
                icon: const Icon(Icons.scale),
                label: const Text('El peso cambió: corregir'),
              ),
            ),
          if (saldo > 0 && !sinPesar) ...[
            const Titulo('Cobro'),
            CampoNumero(
              controller: _monto,
              etiqueta: 'Monto que entrega el cliente',
              sufijo: 'USD',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            SegmentedButton<FormaPago>(
              segments: [
                for (final f in FormaPago.values)
                  ButtonSegment(value: f, label: Text(f.nombre)),
              ],
              selected: {_forma},
              onSelectionChanged: (s) => setState(() => _forma = s.first),
            ),
            if (monto > 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  cambio >= 0
                      ? 'Vuelto: ${dinero(cambio)}'
                      : 'Abono: queda debiendo ${dinero(-cambio)}',
                  style: t.titleLarge?.copyWith(
                    color: cambio >= 0 ? Colors.green.shade700 : cs.error,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _cobrar(p),
              icon: const Icon(Icons.payments),
              label: Text(p.entregado ? 'Registrar pago' : 'Entregar y cobrar'),
            ),
            if (!p.entregado) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _pendiente(p),
                icon: const Icon(Icons.schedule),
                label: const Text('Entregar y dejar pendiente'),
              ),
            ],
          ],
          if (saldo == 0 && !p.entregado && p.valor > 0 && !sinPesar) ...[
            const SizedBox(height: 12),
            const Text('Este pedido ya está pagado.'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                final store = StoreScope.read(context);
                store.hacer((n) => n.marcarEntregado(store.uid, p));
                aviso(context, 'Entregado · pagado');
              },
              icon: const Icon(Icons.check_circle),
              label: const Text('Marcar como entregado'),
            ),
          ],
          if (sinPesar)
            Card(
              color: cs.errorContainer,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Falta pesar este pedido. Pide al distribuidor que lo pese, '
                  'o pésalo y usa «El peso cambió: corregir». '
                  'No se puede entregar ni cobrar sin peso.',
                ),
              ),
            ),
          if (anteriores.isNotEmpty) ...[
            Titulo('Deudas anteriores: ${dinero(deudaAnterior)}'),
            for (final x in anteriores)
              ListTile(
                title: Text('Pedido #${x.numero} · ${fechaCorta(x.fecha)}'),
                subtitle: Text(
                  'Valor ${dinero(x.valor)} · abonado ${dinero(n.pagadoDe(x))}',
                ),
                trailing: FilledButton.tonal(
                  onPressed: () => _cobrarAnterior(x),
                  child: Text('Cobrar ${dinero(n.saldoDe(x))}'),
                ),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _fila(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(a)),
        Text(b),
      ],
    ),
  );
}
