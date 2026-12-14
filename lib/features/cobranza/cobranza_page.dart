import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/avisos.dart';
import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../core/calculos.dart';
import '../../data/modelos.dart';
import '../../data/negocio.dart';

/// Cobranza: ventas del día, lo que deben los clientes, vueltos pendientes y
/// la lista de clientes que no han pagado, con días sin pagar y un mensaje
/// listo para WhatsApp.
class CobranzaPage extends StatefulWidget {
  const CobranzaPage({super.key});

  @override
  State<CobranzaPage> createState() => _CobranzaPageState();
}

class _CobranzaPageState extends State<CobranzaPage> {
  var _minDias = 0;

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final f = hoy();
    final v = n.ventas(desde: f, hasta: f);
    final todos = n.cobranza();
    final lista = todos
        .where((e) => n.diasSinPagar(e.value.first) >= _minDias)
        .toList();
    final porCobrar = todos.fold(
      0.0,
      (s, e) => s + e.value.fold(0.0, (t, p) => t + n.saldoDe(p)),
    );
    final vueltos = n.vueltosPendientes();
    final debeVuelto = vueltos.fold(0.0, (s, p) => s + n.excedenteDe(p));
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cobranza'),
        actions: const [BotonAyuda('Cobranza', ayudaCobranza)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const AvisoPedidosViejos(),
          Titulo('Ventas de hoy · ${fechaCorta(f)}'),
          Wrap(
            children: [
              Dato('Pedidos', '${v.pedidos}'),
              Dato('Vendido', dinero(v.valor)),
              Dato('Efectivo cobrado', dinero(v.cobradoEfectivo)),
              Dato('Transferencias', dinero(v.cobradoTransferencia)),
              Dato(
                'Hoy quedó por cobrar',
                dinero(v.pendiente),
                color: v.pendiente > 0 ? cs.error : null,
              ),
            ],
          ),
          const Titulo('Lo que deben los clientes (todas las fechas)'),
          Wrap(
            children: [
              Dato(
                'Total por cobrar',
                dinero(redondear(porCobrar)),
                color: porCobrar > 0 ? cs.error : null,
              ),
              Dato('Clientes que deben', '${todos.length}'),
              Dato(
                'Vueltos pendientes',
                dinero(redondear(debeVuelto)),
                color: debeVuelto > 0 ? cs.error : null,
              ),
            ],
          ),
          const Titulo('Clientes que no han pagado'),
          Wrap(
            spacing: 8,
            children: [
              for (final (d, t) in [
                (0, 'Todos'),
                (2, '2 días o más'),
                (7, '7 días o más'),
              ])
                ChoiceChip(
                  label: Text(t),
                  selected: _minDias == d,
                  onSelected: (_) => setState(() => _minDias = d),
                ),
            ],
          ),
          if (lista.isEmpty) const Vacio('Nadie debe en este grupo'),
          for (final e in lista) _Deudor(cliente: e.key, pedidos: e.value),
          if (vueltos.isNotEmpty) ...[
            const Titulo('Vueltos pendientes (dinero a favor del cliente)'),
            for (final p in vueltos)
              Fila(
                icono: Icons.savings,
                color: const Color(0xFF00838F),
                titulo: n.nombreCliente(p.clienteId),
                detalle:
                    'Entrega #${n.numeroDe(p)} del ${fechaCorta(p.fecha)} · '
                    '${n.nombreUsuario(p.entregadoPor ?? p.repartidorId)} · '
                    'se descuenta en su próxima entrega',
                derecha: dinero(n.excedenteDe(p)),
                colorDerecha: const Color(0xFF00838F),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Deudor extends StatelessWidget {
  const _Deudor({required this.cliente, required this.pedidos});

  final Cliente cliente;
  final List<Pedido> pedidos;

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final total = redondear(pedidos.fold(0.0, (s, p) => s + n.saldoDe(p)));
    final dias = n.diasSinPagar(pedidos.first);
    final cs = Theme.of(context).colorScheme;
    final mensaje = mensajeCobro(n, cliente, pedidos);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: rojo, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: rojo,
                  child: Icon(Icons.money_off, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    cliente.nombre,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  'Debe ${dinero(total)}',
                  style: const TextStyle(
                    color: rojo,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
              ],
            ),
            Text(
              [
                cliente.zona.nombre,
                if (cliente.telefono.isNotEmpty) cliente.telefono,
                dias == 0
                    ? 'entregado hoy'
                    : 'lleva $dias ${dias == 1 ? 'día' : 'días'} sin pagar',
              ].join(' · '),
              style: TextStyle(color: dias >= 2 ? cs.error : null),
            ),
            const SizedBox(height: 6),
            for (final p in pedidos)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• Pedido #${n.numeroDe(p)} · entregado '
                  '${p.entregadoEn == null ? fechaCorta(p.fecha) : '${fechaCorta(fechaDe(p.entregadoEn!))} ${hora(p.entregadoEn!)}'}'
                  ' (${_hace(n.diasSinPagar(p))}) · ${p.pollos} pollos · '
                  'valor ${dinero(p.valor)} · abonado ${dinero(n.pagadoDe(p))} · '
                  'debe ${dinero(n.saldoDe(p))} · '
                  '${n.nombreUsuario(p.entregadoPor ?? p.repartidorId)}',
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                if (numeroWhatsApp(cliente.telefono) != null)
                  FilledButton.icon(
                    onPressed: () => _whatsapp(context, mensaje),
                    icon: const Icon(Icons.chat),
                    label: const Text('Escribir por WhatsApp'),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: mensaje));
                    if (context.mounted) {
                      aviso(
                        context,
                        'Mensaje copiado: pégalo en WhatsApp o mándaselo al repartidor',
                      );
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar mensaje'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _hace(int d) => d == 0 ? 'hoy' : 'hace $d ${d == 1 ? 'día' : 'días'}';

  Future<void> _whatsapp(BuildContext context, String mensaje) async {
    final numero = numeroWhatsApp(cliente.telefono)!;
    final url = Uri.https('wa.me', '/$numero', {'text': mensaje});
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      aviso(context, 'No se pudo abrir WhatsApp; usa Copiar mensaje');
    }
  }
}

/// Número para WhatsApp con código de Ecuador (593), o null si no sirve.
String? numeroWhatsApp(String telefono) {
  final d = telefono.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('593') && d.length >= 11) return d;
  if (d.startsWith('0') && d.length == 10) return '593${d.substring(1)}';
  if (d.length == 9 && d.startsWith('9')) return '593$d';
  return null;
}

/// Mensaje de cobro amable con el detalle de cada entrega pendiente.
String mensajeCobro(Negocio n, Cliente c, List<Pedido> pedidos) {
  final total = redondear(pedidos.fold(0.0, (s, p) => s + n.saldoDe(p)));
  final b = StringBuffer(
    'Hola ${c.nombre}, le saluda ${n.ajustes.nombrePlanta}. '
    'Le recordamos que tiene un saldo pendiente de ${dinero(total)}:\n',
  );
  for (final p in pedidos) {
    b.writeln(
      '- Pedido #${n.numeroDe(p)} del ${fechaCorta(p.fecha)}: '
      '${p.pollos} pollos, ${dinero(p.valor)}, debe ${dinero(n.saldoDe(p))}',
    );
  }
  b.write(
    'Puede pagar al repartidor en su próxima entrega o por transferencia. '
    '¡Muchas gracias!',
  );
  return b.toString();
}
