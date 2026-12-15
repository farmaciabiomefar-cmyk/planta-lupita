import 'package:flutter/material.dart';

import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';
import 'entrega_page.dart';

enum _Periodo { hoy, ayer, semana, mes, dia }

extension on _Periodo {
  String get nombre => switch (this) {
    _Periodo.hoy => 'Hoy',
    _Periodo.ayer => 'Ayer',
    _Periodo.semana => '7 días',
    _Periodo.mes => 'Este mes',
    _Periodo.dia => 'Elegir día',
  };
}

/// Resumen de entregas y cobros. El repartidor ve solo lo suyo; dueño,
/// administradora, distribuidor y mantenimiento ven a todos o a uno.
class ResumenDiaPage extends StatefulWidget {
  const ResumenDiaPage({super.key});

  @override
  State<ResumenDiaPage> createState() => _ResumenDiaPageState();
}

class _ResumenDiaPageState extends State<ResumenDiaPage> {
  var _periodo = _Periodo.hoy;
  String? _repartidor; // null = todos
  DateTime _dia = DateTime.now(); // el día elegido en el calendario

  Future<void> _elegirDia() async {
    final ahora = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(ahora.year - 2),
      lastDate: ahora.add(const Duration(days: 7)),
      helpText: 'Elige el día',
      cancelText: 'Cancelar',
      confirmText: 'Ver ese día',
    );
    if (d == null || !mounted) return;
    setState(() {
      _dia = d;
      _periodo = _Periodo.dia;
    });
  }

  (String, String) _rango() {
    final ahora = DateTime.now();
    final h = fechaDe(ahora);
    return switch (_periodo) {
      _Periodo.hoy => (h, h),
      _Periodo.ayer => (
        fechaDe(ahora.subtract(const Duration(days: 1))),
        fechaDe(ahora.subtract(const Duration(days: 1))),
      ),
      _Periodo.semana => (fechaDe(ahora.subtract(const Duration(days: 6))), h),
      _Periodo.mes => (fechaDe(DateTime(ahora.year, ahora.month)), h),
      _Periodo.dia => (fechaDe(_dia), fechaDe(_dia)),
    };
  }

  /// Las entregas agrupadas por día, del más nuevo al más viejo; dentro
  /// de cada día, por hora.
  List<(String, List<Pedido>)> _porDia(List<Pedido> pedidos) {
    String diaDe(Pedido p) => p.entregado && p.entregadoEn != null
        ? fechaDe(p.entregadoEn!)
        : p.fecha;
    DateTime cuando(Pedido p) =>
        p.entregadoEn ?? p.creado ?? DateTime.parse(p.fecha);
    final grupos = <String, List<Pedido>>{};
    for (final p in pedidos) {
      grupos.putIfAbsent(diaDe(p), () => []).add(p);
    }
    final dias = grupos.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final d in dias)
        (d, grupos[d]!..sort((a, b) => cuando(b).compareTo(cuando(a)))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final rol = store.actual?.rol;
    final esRepartidor = rol == Rol.repartidor;
    final quien = esRepartidor ? store.uid : _repartidor;
    final (desde, hasta) = _rango();
    final v = n.ventas(desde: desde, hasta: hasta, repartidorId: quien);
    bool enRango(String f) =>
        f.compareTo(desde) >= 0 && f.compareTo(hasta) <= 0;
    // Las entregas hechas se cuentan por la fecha REAL de entrega (un pedido
    // de ayer entregado hoy cuenta hoy); las pendientes, por su fecha.
    final entregados = n.vigentes
        .where(
          (p) =>
              p.entregado &&
              p.entregadoEn != null &&
              enRango(fechaDe(p.entregadoEn!)) &&
              (quien == null ||
                  p.entregadoPor == quien ||
                  (p.entregadoPor == null && p.repartidorId == quien)),
        )
        .toList();
    final porEntregar = n.vigentes
        .where(
          (p) =>
              !p.entregado &&
              enRango(p.fecha) &&
              (quien == null || p.repartidorId == quien),
        )
        .toList();
    final sinEntregar = porEntregar.length;
    final pedidos = [...entregados, ...porEntregar]
      ..sort((a, b) => b.numero.compareTo(a.numero));
    final conAbono = entregados.where(
      (p) => n.estadoDe(p) == EstadoCobro.abono,
    );
    final pendientes = entregados.where(
      (p) => n.estadoDe(p) == EstadoCobro.pendiente,
    );
    final vueltos = n.vueltosPendientes(repartidorId: quien);
    final debeVuelto = vueltos.fold(0.0, (s, p) => s + n.excedenteDe(p));
    final cs = Theme.of(context).colorScheme;
    final puedeAbrir =
        rol == Rol.repartidor || rol == Rol.dueno || rol == Rol.mantenimiento;
    final titulo = desde == hasta
        ? fechaCorta(desde)
        : '${fechaCorta(desde)} – ${fechaCorta(hasta)}';
    return Scaffold(
      appBar: AppBar(
        title: Text('Resumen · $titulo'),
        actions: const [BotonAyuda('Resumen de entregas', ayudaResumen)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final p in _Periodo.values)
                ChoiceChip(
                  avatar: p == _Periodo.dia
                      ? const Icon(Icons.calendar_month, size: 20)
                      : null,
                  label: Text(
                    p == _Periodo.dia && _periodo == _Periodo.dia
                        ? fechaCorta(fechaDe(_dia))
                        : p.nombre,
                  ),
                  selected: _periodo == p,
                  onSelected: (_) => p == _Periodo.dia
                      ? _elegirDia()
                      : setState(() => _periodo = p),
                ),
            ],
          ),
          if (!esRepartidor) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: _repartidor,
              decoration: const InputDecoration(labelText: 'Repartidor'),
              items: [
                const DropdownMenuItem(child: Text('Todos los repartidores')),
                for (final r in n.repartidores)
                  DropdownMenuItem(value: r.id, child: Text(r.nombre)),
              ],
              onChanged: (id) => setState(() => _repartidor = id),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            children: [
              Dato('Entregas hechas', '${entregados.length}'),
              Dato('Sin entregar', '$sinEntregar'),
              Dato('Pollos', '${v.pollos}'),
              Dato('Libras', lb(v.libras)),
              Dato('Vendido', dinero(v.valor)),
              Dato('Efectivo cobrado', dinero(v.cobradoEfectivo)),
              Dato('Transferencias', dinero(v.cobradoTransferencia)),
              if (v.saldoFavorUsado > 0)
                Dato('Pagado con saldo a favor', dinero(v.saldoFavorUsado)),
              Dato(
                'Quedó por cobrar',
                dinero(v.pendiente),
                color: v.pendiente > 0 ? cs.error : null,
              ),
              Dato('Con abono', '${conAbono.length}'),
              Dato('Pendientes sin pago', '${pendientes.length}'),
              Dato(
                'Vueltos por dar',
                dinero(debeVuelto),
                color: debeVuelto > 0 ? cs.error : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'El efectivo cobrado es lo que el repartidor entrega en la oficina. '
            'Incluye cobros de deudas anteriores y los vueltos que todavía no '
            'se dieron (se deben al cliente).',
          ),
          if (quien == null && !esRepartidor) ...[
            const Titulo('Por repartidor'),
            for (final r in n.repartidores)
              Builder(
                builder: (_) {
                  final x = n.ventas(
                    desde: desde,
                    hasta: hasta,
                    repartidorId: r.id,
                  );
                  return Fila(
                    icono: Icons.local_shipping,
                    color: verde,
                    titulo: r.nombre,
                    detalle:
                        '${x.pedidos} pedidos · vendido ${dinero(x.valor)}\n'
                        'efectivo ${dinero(x.cobradoEfectivo)} · '
                        'transferencia ${dinero(x.cobradoTransferencia)}',
                    derecha: 'Falta cobrar',
                    derechaAbajo: dinero(x.pendiente),
                    colorDerechaAbajo: x.pendiente > 0 ? rojo : Colors.black54,
                    onTap: () => setState(() => _repartidor = r.id),
                  );
                },
              ),
          ],
          if (vueltos.isNotEmpty) ...[
            const Titulo('Vueltos pendientes (a favor del cliente)'),
            for (final p in vueltos)
              Fila(
                icono: Icons.savings,
                color: const Color(0xFF00838F),
                titulo: n.nombreCliente(p.clienteId),
                detalle:
                    'Entrega #${n.numeroDe(p)} del ${fechaCorta(p.fecha)} · '
                    '${n.nombreUsuario(p.entregadoPor ?? p.repartidorId)}. '
                    'Se descuenta en su próxima entrega.',
                derecha: dinero(n.excedenteDe(p)),
                colorDerecha: const Color(0xFF00838F),
                onTap: puedeAbrir ? () => _abrir(p) : null,
              ),
          ],
          Titulo('Entregas (${pedidos.length})'),
          if (pedidos.isEmpty) const Vacio('No hay entregas en este periodo'),
          // Agrupadas por día (el de la entrega, o el del pedido si falta
          // entregar), con la hora de cada una.
          for (final g in _porDia(pedidos)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.event, color: Color(0xFF6A1B9A)),
                  const SizedBox(width: 6),
                  Text(
                    diaConNombre(g.$1),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6A1B9A),
                    ),
                  ),
                ],
              ),
            ),
            for (final p in g.$2)
              Builder(
                builder: (context) {
                  final (color, icono) = colorDePedido(p, n.estadoDe(p));
                  return Fila(
                    icono: icono,
                    color: color,
                    titulo: n.nombreCliente(p.clienteId),
                    detalle: [
                      p.entregado && p.entregadoEn != null
                          ? 'Entregado ${hora(p.entregadoEn!)}'
                          : 'Pedido del ${fechaCorta(p.fecha)}'
                                '${p.creado == null ? '' : ' · anotado ${hora(p.creado!)}'}',
                      '#${n.numeroDe(p)}',
                      '${p.pollos} pollos',
                      if (p.librasPollo > 0) lb(p.librasPollo),
                      'pagado ${dinero(n.pagadoDe(p))}',
                      if (quien == null) n.nombreUsuario(p.repartidorId),
                      p.entregado ? n.estadoDe(p).nombre : 'Sin entregar',
                    ].join(' · '),
                    derecha: dinero(p.valor),
                    derechaAbajo: n.saldoDe(p) > 0
                        ? 'Debe ${dinero(n.saldoDe(p))}'
                        : null,
                    colorDerechaAbajo: rojo,
                    onTap: puedeAbrir ? () => _abrir(p) : null,
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  void _abrir(Pedido p) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => EntregaPage(pedidoId: p.id)),
  );
}
