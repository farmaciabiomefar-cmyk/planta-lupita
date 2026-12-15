import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/sellos.dart';
import '../../app/graficos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';
import '../repartidor/entrega_page.dart';

enum _Periodo { dia, ayer, semana, mes, otro }

class ReportesPage extends StatefulWidget {
  const ReportesPage({super.key});

  @override
  State<ReportesPage> createState() => _ReportesPageState();
}

class _ReportesPageState extends State<ReportesPage> {
  var _periodo = _Periodo.dia;
  DateTime _otro = DateTime.now(); // día elegido en el calendario

  Future<void> _elegirDia() async {
    final ahora = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _otro,
      firstDate: DateTime(ahora.year - 2),
      lastDate: ahora,
      helpText: 'Elige el día',
      cancelText: 'Cancelar',
      confirmText: 'Ver ese día',
    );
    if (d == null || !mounted) return;
    setState(() {
      _otro = d;
      _periodo = _Periodo.otro;
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    // Cobrar o devolver es del repartidor, el dueño y mantenimiento; la
    // administradora solo consulta.
    final rol = StoreScope.of(context).actual?.rol;
    final puedeCobrar = rol == Rol.dueno || rol == Rol.mantenimiento;
    final ahora = DateTime.now();
    final ayer = fechaDe(ahora.subtract(const Duration(days: 1)));
    final hasta = switch (_periodo) {
      _Periodo.ayer => ayer,
      _Periodo.otro => fechaDe(_otro),
      _ => fechaDe(ahora),
    };
    final desde = switch (_periodo) {
      _Periodo.dia || _Periodo.ayer || _Periodo.otro => hasta,
      _Periodo.semana => fechaDe(ahora.subtract(const Duration(days: 6))),
      _Periodo.mes => fechaDe(DateTime(ahora.year, ahora.month, 1)),
    };
    final v = n.ventas(desde: desde, hasta: hasta);
    final r = n.rendimiento(desde: desde, hasta: hasta);
    final deudores = n.deudores();
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportes'),
        actions: const [BotonAyuda('Reportes', ayudaReportes)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (p, t) in [
                (_Periodo.dia, 'Hoy'),
                (_Periodo.ayer, 'Ayer'),
                (_Periodo.semana, '7 días'),
                (_Periodo.mes, 'Este mes'),
              ])
                ChoiceChip(
                  label: Text(t),
                  selected: _periodo == p,
                  onSelected: (_) => setState(() => _periodo = p),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.calendar_month, size: 20),
                label: Text(
                  _periodo == _Periodo.otro
                      ? fechaCorta(fechaDe(_otro))
                      : 'Elegir día',
                ),
                selected: _periodo == _Periodo.otro,
                onSelected: (_) => _elegirDia(),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              desde == hasta
                  ? diaConNombre(desde)
                  : 'Del ${fechaCorta(desde)} al ${fechaCorta(hasta)}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          const Titulo('Ventas'),
          Wrap(
            children: [
              Dato('Pedidos', '${v.pedidos}'),
              Dato('Pollos', '${v.pollos}'),
              Dato('Libras', lb(v.libras)),
              Dato('Vendido', dinero(v.valor)),
              Dato('Efectivo', dinero(v.cobradoEfectivo)),
              Dato('Transferencia', dinero(v.cobradoTransferencia)),
              Dato(
                'Pendiente',
                dinero(v.pendiente),
                color: v.pendiente > 0 ? cs.error : null,
              ),
            ],
          ),
          const Titulo('Por repartidor'),
          for (final u in n.usuarios.where((u) => u.rol == Rol.repartidor))
            Builder(
              builder: (_) {
                final x = n.ventas(
                  desde: desde,
                  hasta: hasta,
                  repartidorId: u.id,
                );
                return Fila(
                  icono: Icons.local_shipping,
                  color: const Color(0xFF2E7D32),
                  titulo: u.nombre,
                  detalle:
                      '${x.pedidos} pedidos · ${x.pollos} pollos · ${lb(x.libras)}',
                  derecha: 'Cobró ${dinero(x.cobrado)}',
                  colorDerecha: verde,
                  derechaAbajo: 'Falta cobrar ${dinero(x.pendiente)}',
                  colorDerechaAbajo: x.pendiente > 0 ? rojo : Colors.black54,
                );
              },
            ),
          const Titulo('Rendimiento del faenamiento'),
          Wrap(
            children: [
              Dato('Vivos ingresados', '${r.ingresados}'),
              Dato('Faenados y cargados', '${r.faenados}'),
              Dato(
                'Muertos o descartados',
                '${r.bajas} (${r.porcentajeBajas}%)',
              ),
            ],
          ),
          for (final e in r.ingresadosPorProveedor.entries)
            Fila(
              icono: Icons.agriculture,
              color: const Color(0xFF558B2F),
              titulo: e.key,
              derecha: '${e.value} pollos',
            ),
          Titulo(hasta == hoy() ? 'Stock' : 'Stock al ${fechaCorta(hasta)}'),
          Wrap(
            children: [
              Dato(
                hasta == hoy() ? 'Vivos en el camal' : 'Vivos al cerrar el día',
                '${hasta == hoy() ? n.stockVivoActual : n.stockVivoAl(hasta)}',
              ),
              Dato(
                hasta == hoy()
                    ? 'Faenados y cargados hoy'
                    : 'Faenados y cargados ese día',
                '${n.stockDelDia(hasta)}',
              ),
              Dato(
                hasta == hoy() ? 'Asignados hoy' : 'Asignados ese día',
                '${n.asignadosDelDia(hasta)}',
              ),
              Dato(
                'Sobrantes en el camión',
                '${n.sobrantesDe(hasta).disponibles}',
              ),
              Dato(
                'Publicados para venta',
                '${n.sobrantesDe(hasta).publicados}',
              ),
              Dato('En refrigeración', '${n.sobrantesDe(hasta).refrigerados}'),
            ],
          ),
          if (n.pedidosConExcedente().isNotEmpty) ...[
            const Titulo(
              'Saldo a favor de clientes (vueltos pendientes o cobros de más)',
            ),
            for (final p in n.pedidosConExcedente())
              Fila(
                onTap: puedeCobrar
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EntregaPage(pedidoId: p.id),
                        ),
                      )
                    : null,
                icono: Icons.savings,
                color: const Color(0xFF00838F),
                titulo: n.nombreCliente(p.clienteId),
                detalle: 'Pedido #${n.numeroDe(p)} · ${fechaCorta(p.fecha)}',
                derecha: 'A favor ${dinero(n.excedenteDe(p))}',
                colorDerecha: const Color(0xFF00838F),
              ),
          ],
          const Titulo('Quién debe y cuánto'),
          if (deudores.isEmpty) const Vacio('Nadie debe'),
          for (final e in deudores)
            ExpansionTile(
              leading: const CircleAvatar(
                backgroundColor: rojo,
                child: Icon(Icons.money_off, color: Colors.white),
              ),
              title: Text(e.key.nombre),
              subtitle: const Text('Toca para ver qué debe'),
              trailing: Text(
                dinero(e.value),
                style: const TextStyle(
                  color: rojo,
                  fontWeight: FontWeight.w800,
                  fontSize: 19,
                ),
              ),
              children: [
                for (final p in n.pendientesDe(e.key.id))
                  Fila(
                    icono: Icons.receipt_long,
                    color: rojo,
                    onTap: puedeCobrar
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => EntregaPage(pedidoId: p.id),
                            ),
                          )
                        : null,
                    titulo: 'Pedido #${n.numeroDe(p)} · ${fechaCorta(p.fecha)}',
                    detalle: [
                      'Valor ${dinero(p.valor)} · abonado ${dinero(n.pagadoDe(p))}',
                      if (p.entregadoEn != null)
                        'Entregado ${fechaHora(p.entregadoEn!)}'
                            '${p.entregadoPor == null ? '' : ' por ${n.nombreUsuario(p.entregadoPor)}'}',
                    ].join('\n'),
                    derecha: 'Debe ${dinero(n.saldoDe(p))}',
                    colorDerecha: rojo,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
