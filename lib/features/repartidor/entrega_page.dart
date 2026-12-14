import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/anular.dart';
import '../../app/formato.dart';
import '../../app/graficos.dart';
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
  final _vueltoDado = TextEditingController();
  var _forma = FormaPago.efectivo;
  // No hay vuelto suficiente: lo que falta queda a favor del cliente.
  var _sinVuelto = false;

  @override
  void dispose() {
    _monto.dispose();
    _vueltoDado.dispose();
    super.dispose();
  }

  /// Saldo a favor del cliente que se descuenta de este pedido.
  double _favorPara(Pedido p) =>
      StoreScope.read(context).negocio.saldoAFavorPara(p);

  Future<void> _corregirPeso(Pedido p) async {
    final c = TextEditingController(text: '${p.librasPollo}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.scale, size: 44, color: Color(0xFF6D4C41)),
        title: const Text('Corregir peso'),
        content: CampoNumero(
          controller: c,
          etiqueta: 'Peso real',
          sufijo: 'lb',
          autofocus: true,
        ),
        actions: [
          OutlinedButton(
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
    final favor = _favorPara(p);
    final saldo = redondear(n.saldoDe(p) - favor);
    if (monto <= 0) {
      aviso(
        context,
        'Escribe bien cuánto entrega el cliente, o usa "Entregar y dejar pendiente"',
      );
      return;
    }
    final aplicado = monto > saldo ? saldo : monto;
    final cambio = vuelto(monto, saldo);
    var pendienteVuelto = 0.0;
    if (cambio > 0 && _forma == FormaPago.transferencia) {
      // Con transferencia no se da vuelto en efectivo: lo transferido de
      // más queda a favor del cliente.
      pendienteVuelto = cambio;
    } else if (cambio > 0 && _sinVuelto) {
      final dado = leerOpcional(_vueltoDado.text) ?? -1;
      if (dado < 0 || dado > cambio) {
        aviso(
          context,
          'Escribe cuánto vuelto le das (de 0 a ${dinero(cambio)})',
        );
        return;
      }
      pendienteVuelto = redondear(cambio - dado);
    }
    final texto = StringBuffer();
    if (favor > 0) {
      texto.writeln('Se descuenta su saldo a favor: ${dinero(favor)}.');
    }
    texto.write(
      'Cobrar ${dinero(aplicado)} en ${_forma.nombre.toLowerCase()}.',
    );
    if (cambio > 0 && redondear(cambio - pendienteVuelto) > 0) {
      texto.write(
        '\nVuelto para el cliente: ${dinero(redondear(cambio - pendienteVuelto))}',
      );
    }
    if (pendienteVuelto > 0 && _forma == FormaPago.transferencia) {
      texto.write(
        '\nLo transferido de más (${dinero(pendienteVuelto)}) queda a favor '
        'del cliente para su próxima entrega.',
      );
    } else if (pendienteVuelto > 0) {
      texto.write(
        '\nVuelto pendiente: ${dinero(pendienteVuelto)} queda a favor del '
        'cliente para su próxima entrega.',
      );
    }
    if (cambio < 0) texto.write('\nQueda debiendo ${dinero(-cambio)} (abono).');
    final saldoAntes = n.saldoDe(p);
    if (!await confirmar(context, 'Confirmar cobro', texto.toString())) return;
    if (!mounted) return;
    // Pudo llegar otro cobro (de otro equipo) mientras se confirmaba: los
    // montos ya no serían los que se aceptaron.
    if (n.saldoDe(p) != saldoAntes || _favorPara(p) != favor) {
      aviso(
        context,
        'El saldo cambió mientras confirmabas (llegó otro cobro). '
        'Revisa los montos y vuelve a cobrar.',
      );
      setState(() {});
      return;
    }
    store.hacer((n) {
      n.aplicarSaldoAFavor(store.uid, p);
      n.registrarPago(
        store.uid,
        p,
        monto,
        _forma,
        vueltoPendiente: pendienteVuelto,
      );
      n.marcarEntregado(store.uid, p);
    });
    _monto.clear();
    _vueltoDado.clear();
    _sinVuelto = false;
    aviso(context, 'Entregado · ${n.estadoDe(p).nombre}');
  }

  Future<void> _pendiente(Pedido p) async {
    final n = StoreScope.read(context).negocio;
    final favor = _favorPara(p);
    if (!await confirmar(
      context,
      'Dejar pendiente',
      '${favor > 0 ? 'Se descuenta su saldo a favor (${dinero(favor)}). ' : ''}'
          'Se entrega sin pago. Queda debiendo '
          '${dinero(redondear(n.saldoDe(p) - favor))}.',
    )) {
      return;
    }
    if (!mounted) return;
    final store = StoreScope.read(context);
    store.hacer((n) {
      n.aplicarSaldoAFavor(store.uid, p);
      n.marcarEntregado(store.uid, p);
    });
    aviso(context, 'Entregado · pendiente de pago');
  }

  Future<void> _devolver(Pedido p) async {
    final store = StoreScope.read(context);
    final e = store.negocio.excedenteDe(p);
    if (!await confirmar(
      context,
      'Entregar el vuelto pendiente',
      'Se registra que se le dieron ${dinero(e)} en efectivo al cliente. '
          'Los cobros originales quedan en el historial.',
    )) {
      return;
    }
    if (!mounted) return;
    store.hacer(
      (n) => n.devolverExcedente(store.uid, p, FormaPago.efectivo, monto: e),
    );
    aviso(context, 'Vuelto entregado');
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
          icon: const Icon(Icons.payments, size: 44, color: Color(0xFF2E7D32)),
          title: Text(
            'Cobrar pedido #${store.negocio.numeroDe(anterior)} (${fechaCorta(anterior.fecha)})',
          ),
          content: Column(
            spacing: 14,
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
                  for (final f in formasDeCobro)
                    ButtonSegment(value: f, label: Text(f.nombre)),
                ],
                selected: {forma},
                onSelectionChanged: (s) => set(() => forma = s.first),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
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
    // Pudo llegar otro cobro (de otro equipo) mientras el diálogo estaba
    // abierto: se pide revisar en vez de guardar otro monto.
    if (store.negocio.saldoDe(anterior) != saldo) {
      aviso(
        context,
        'El saldo cambió mientras cobrabas (llegó otro cobro). '
        'Revísalo y vuelve a cobrar.',
      );
      setState(() {});
      return;
    }
    var aplicado = 0.0;
    store.hacer(
      (n) => aplicado = n.registrarPago(store.uid, anterior, m, forma),
    );
    final cambio = vuelto(m, aplicado);
    aviso(
      context,
      'Cobrado ${dinero(aplicado)}'
      '${cambio > 0 ? (forma == FormaPago.transferencia ? ' · ${dinero(cambio)} de más quedan a favor del cliente' : ' · vuelto ${dinero(cambio)}') : ''}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final p = n.pedido(widget.pedidoId)!;
    if (p.anulado) return pedidoAnulado(p);
    final rol = store.actual?.rol;
    final puedeCobrar =
        rol == Rol.repartidor || rol == Rol.dueno || rol == Rol.mantenimiento;
    final c = n.cliente(p.clienteId);
    final saldoPedido = n.saldoDe(p);
    // Lo que el cliente tiene a favor (vuelto pendiente) se descuenta.
    final favor = n.saldoAFavorPara(p);
    final saldo = redondear(saldoPedido - favor);
    // Un pedido con pollos no se entrega ni se cobra sin su peso.
    final sinPesar = !p.entregado && p.pollos > 0 && p.librasPollo <= 0;
    final anteriores = n.pendientesDe(p.clienteId, excepto: p.id);
    final deudaAnterior = anteriores.fold(0.0, (s, x) => s + n.saldoDe(x));
    final monto = leerNumero(_monto.text) ?? 0;
    final cambio = vuelto(monto, saldo);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return CuidarAlSalir(
      hayCambios: () => _monto.text.trim().isNotEmpty,
      campos: [_monto],
      child: Scaffold(
        appBar: AppBar(
          title: Text('Entrega #${n.numeroDe(p)}'),
          actions: const [BotonAyuda('Cómo entregar y cobrar', ayudaEntrega)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              c?.nombre ?? '—',
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                DatoIcono(Icons.place, c?.zona.nombre ?? ''),
                if ((c?.telefono ?? '').isNotEmpty)
                  DatoIcono(Icons.phone, c!.telefono),
                DatoIcono(Icons.event, 'Pedido del ${fechaCorta(p.fecha)}'),
                DatoIcono(
                  Icons.local_shipping,
                  p.repartidorId == null
                      ? 'Sin repartidor'
                      : n.nombreUsuario(p.repartidorId),
                ),
              ],
            ),
            if (p.fecha.compareTo(hoy()) < 0 && !p.entregado)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Este pedido es de un día anterior y todavía no se marcó '
                  'como entregado.',
                  style: TextStyle(
                    fontSize: 16,
                    color: naranja,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
                    if (favor > 0)
                      _fila('Saldo a favor del cliente', '−${dinero(favor)}'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (saldo > 0 ? naranja : verde).withValues(
                          alpha: 0.12,
                        ),
                        border: Border.all(
                          color: saldo > 0 ? naranja : verde,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            saldo > 0 ? Icons.payments : Icons.check_circle,
                            color: saldo > 0 ? naranja : verde,
                            size: 32,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('Por cobrar', style: t.titleMedium),
                          ),
                          Text(
                            dinero(saldo),
                            style: t.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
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
            if (!puedeCobrar)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Solo consulta: los cobros, vueltos y entregas los '
                  'registra el repartidor (o el dueño).',
                ),
              ),
            if (puedeCobrar) ...[
              if (n.excedenteDe(p) > 0)
                Card(
                  color: cs.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vuelto pendiente: ${c?.nombre ?? 'el cliente'} tiene '
                          '${dinero(n.excedenteDe(p))} a favor en este pedido. Se '
                          'descuenta solo en su próxima entrega, o dáselo en '
                          'efectivo y márcalo aquí.',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonal(
                              onPressed: () => _devolver(p),
                              child: const Text('Ya le di el vuelto'),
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
                    for (final f in formasDeCobro)
                      ButtonSegment(value: f, label: Text(f.nombre)),
                  ],
                  selected: {_forma},
                  onSelectionChanged: (s) => setState(() => _forma = s.first),
                ),
                if (monto > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      cambio > 0 && _forma == FormaPago.transferencia
                          ? 'De más: ${dinero(cambio)} (queda a favor del cliente)'
                          : cambio >= 0
                          ? 'Vuelto: ${dinero(cambio)}'
                          : 'Abono: queda debiendo ${dinero(-cambio)}',
                      style: t.titleLarge?.copyWith(
                        color: cambio >= 0 ? Colors.green.shade700 : cs.error,
                      ),
                    ),
                  ),
                if (cambio > 0 &&
                    monto > 0 &&
                    _forma == FormaPago.efectivo) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('No tengo todo el vuelto'),
                    subtitle: const Text(
                      'Lo que falta queda a favor del cliente y se descuenta en '
                      'su próxima entrega.',
                    ),
                    value: _sinVuelto,
                    onChanged: (v) => setState(() {
                      _sinVuelto = v;
                      _vueltoDado.text = '0';
                    }),
                  ),
                  if (_sinVuelto) ...[
                    CampoNumero(
                      controller: _vueltoDado,
                      etiqueta: 'Vuelto que sí le doy',
                      sufijo: 'USD',
                      onChanged: (_) => setState(() {}),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Queda pendiente: '
                        '${dinero(redondear(cambio - (leerOpcional(_vueltoDado.text) ?? 0).clamp(0, cambio)))} '
                        'a favor de ${c?.nombre ?? 'el cliente'}',
                        style: t.titleMedium?.copyWith(color: cs.error),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _cobrar(p),
                  style: botonDeColor(verde),
                  icon: const Icon(Icons.payments),
                  label: Text(
                    p.entregado ? 'Registrar pago' : 'Entregar y cobrar',
                  ),
                ),
                if (!p.entregado) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => _pendiente(p),
                    style: botonDeColor(naranja),
                    icon: const Icon(Icons.schedule),
                    label: const Text('Entregar y dejar pendiente'),
                  ),
                ],
              ],
              if (saldo == 0 && !p.entregado && p.valor > 0 && !sinPesar) ...[
                const SizedBox(height: 12),
                Text(
                  favor > 0
                      ? 'Se paga completo con su saldo a favor (${dinero(favor)}).'
                      : 'Este pedido ya está pagado.',
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    final store = StoreScope.read(context);
                    store.hacer((n) {
                      n.aplicarSaldoAFavor(store.uid, p);
                      n.marcarEntregado(store.uid, p);
                    });
                    aviso(context, 'Entregado · pagado');
                  },
                  style: botonDeColor(verde),
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Marcar como entregado'),
                ),
              ],
              if (p.entregado && favor > 0 && saldo == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: FilledButton.icon(
                    onPressed: () {
                      final store = StoreScope.read(context);
                      var usado = 0.0;
                      store.hacer(
                        (n) => usado = n.aplicarSaldoAFavor(store.uid, p),
                      );
                      aviso(
                        context,
                        'Descontado ${dinero(usado)} de su saldo a favor',
                      );
                    },
                    icon: const Icon(Icons.savings),
                    label: Text(
                      'Pagar con su saldo a favor (${dinero(favor)})',
                    ),
                  ),
                ),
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
                    title: Text(
                      'Pedido #${n.numeroDe(x)} · ${fechaCorta(x.fecha)}',
                    ),
                    subtitle: Text(
                      conSello(
                        'Valor ${dinero(x.valor)} · abonado ${dinero(n.pagadoDe(x))}',
                        n,
                        x,
                      ),
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => _cobrarAnterior(x),
                      child: Text('Cobrar ${dinero(n.saldoDe(x))}'),
                    ),
                  ),
              ],
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  static const _iconos = {
    'Pollos': Icons.egg_alt,
    'Peso': Icons.scale,
    'Peso original': Icons.history,
    'Menudencia': Icons.restaurant,
    'Precio': Icons.sell,
    'Valor': Icons.receipt,
    'Pagado': Icons.payments,
    'Saldo a favor del cliente': Icons.savings,
  };

  Widget _fila(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(_iconos[a] ?? Icons.circle, size: 22, color: Colors.black54),
        const SizedBox(width: 8),
        Expanded(child: Text(a, style: const TextStyle(fontSize: 17))),
        Text(
          b,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
