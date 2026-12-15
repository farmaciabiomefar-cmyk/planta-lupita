import 'package:flutter/material.dart';

import '../../app/graficos.dart';
import '../../app/ayudas.dart';
import '../../app/anular.dart';
import '../../app/formato.dart';
import '../../app/sellos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../core/calculos.dart';
import '../../data/modelos.dart';
import 'etiqueta_page.dart';

/// El distribuidor pesa la funda del cliente, agrega menudencia y asigna repartidor.
class RepartoPage extends StatefulWidget {
  const RepartoPage({super.key, required this.pedidoId});

  final String pedidoId;

  @override
  State<RepartoPage> createState() => _RepartoPageState();
}

class _RepartoPageState extends State<RepartoPage> {
  late final TextEditingController _pollos;
  late final TextEditingController _libras;
  late final TextEditingController _menudencia;
  String? _repartidorId;
  bool _listo = false;
  // Valores al abrir: solo se guardan los campos que la persona cambió.
  final _inicio = <String, String?>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listo) return;
    final p = StoreScope.of(context).negocio.pedido(widget.pedidoId)!;
    _pollos = TextEditingController(text: '${p.pollos}');
    _libras = TextEditingController(
      text: p.librasPollo > 0 ? '${p.librasPollo}' : '',
    );
    _menudencia = TextEditingController(
      text: p.librasMenudencia > 0 ? '${p.librasMenudencia}' : '',
    );
    _repartidorId = p.repartidorId;
    _inicio['pollos'] = _pollos.text;
    _inicio['libras'] = _libras.text;
    _inicio['menudencia'] = _menudencia.text;
    _inicio['repartidor'] = _repartidorId;
    _listo = true;
  }

  @override
  void dispose() {
    _pollos.dispose();
    _libras.dispose();
    _menudencia.dispose();
    super.dispose();
  }

  /// Devuelve true solo si se guardó.
  bool _guardar(Pedido p) {
    if (p.entregado) {
      aviso(context, 'El pedido ya fue entregado: no se puede cambiar');
      return false;
    }
    final q = leerEntero(_pollos.text);
    final libras = leerOpcional(_libras.text);
    final men = leerOpcional(_menudencia.text);
    if (q == null || q <= 0) {
      aviso(context, 'Escribe la cantidad de pollos');
      return false;
    }
    if (libras == null || men == null) {
      aviso(context, 'Revisa el peso: hay un número mal escrito');
      return false;
    }
    final store = StoreScope.read(context);
    store.hacer(
      (n) => n.repartir(
        store.uid,
        p,
        pollos: _pollos.text == _inicio['pollos'] ? p.pollos : q,
        librasPollo: _libras.text == _inicio['libras'] ? p.librasPollo : libras,
        librasMenudencia: _menudencia.text == _inicio['menudencia']
            ? p.librasMenudencia
            : men,
        repartidorId: _repartidorId == _inicio['repartidor']
            ? p.repartidorId
            : _repartidorId,
      ),
    );
    // Lo guardado pasa a ser el nuevo punto de partida del formulario.
    _inicio['pollos'] = _pollos.text;
    _inicio['libras'] = _libras.text;
    _inicio['menudencia'] = _menudencia.text;
    _inicio['repartidor'] = _repartidorId;
    aviso(context, 'Pedido #${store.negocio.numeroDe(p)} guardado');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final p = n.pedido(widget.pedidoId)!;
    if (p.anulado) return pedidoAnulado(p);
    final c = n.cliente(p.clienteId);
    final zona = c?.zona ?? Zona.guayzimi;
    final precio = p.entregado ? p.precioPollo : n.precios.polloPara(zona);
    final precioMen = p.entregado ? p.precioMenudencia : n.precios.menudencia;
    final valor = valorPedido(
      librasPollo: redondear(leerNumero(_libras.text) ?? 0),
      librasMenudencia: redondear(leerNumero(_menudencia.text) ?? 0),
      precioPollo: precio,
      precioMenudencia: precioMen,
    );
    final repartidores = n.repartidores;
    if (_repartidorId != null &&
        !repartidores.any((u) => u.id == _repartidorId)) {
      _repartidorId = null;
    }
    return CuidarAlSalir(
      hayCambios: () =>
          !p.entregado &&
          (_pollos.text != _inicio['pollos'] ||
              _libras.text != _inicio['libras'] ||
              _menudencia.text != _inicio['menudencia'] ||
              _repartidorId != _inicio['repartidor']),
      campos: [_pollos, _libras, _menudencia],
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pedido #${n.numeroDe(p)}'),
          actions: [
            const BotonAyuda('Pesar y asignar', ayudaReparto),
            IconButton(
              tooltip: 'Etiqueta',
              icon: const Icon(Icons.qr_code_2),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => EtiquetaPage(pedidoId: p.id)),
              ),
            ),
            if (store.esDueno)
              IconButton(
                tooltip: 'Anular pedido',
                icon: const Icon(Icons.block),
                onPressed: () => anularPedido(context, p),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                c?.nombre ?? '—',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              subtitle: Text(
                'Pedido del ${diaConNombre(p.fecha)} · ${p.origen.nombre}'
                '${p.creado == null ? '' : '\nAnotado ${fechaHora(p.creado!)}${p.creadoPor == null ? '' : ' por ${n.nombreUsuario(p.creadoPor)}'}'}'
                '\n${zona.nombre} · ${dinero(precio)}/lb pollo · ${dinero(precioMen)}/lb menudencia'
                '${p.entregado ? '\nYa entregado: los precios quedan como estaban' : ''}',
              ),
            ),
            const SizedBox(height: 8),
            CampoNumero(
              enabled: !p.entregado,
              controller: _pollos,
              etiqueta: 'Pollos',
              decimal: false,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            CampoNumero(
              enabled: !p.entregado,
              controller: _libras,
              etiqueta: 'Peso en la balanza',
              sufijo: 'lb',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            CampoNumero(
              enabled: !p.entregado,
              controller: _menudencia,
              etiqueta: 'Menudencia',
              sufijo: 'lb',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: _repartidorId,
              decoration: const InputDecoration(
                labelText: 'Repartidor',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Sin asignar'),
                ),
                for (final u in repartidores)
                  DropdownMenuItem<String?>(
                    value: u.id,
                    child: Text(
                      '${u.nombre}${u.zona == null ? '' : ' · ${u.zona!.nombre}'}',
                    ),
                  ),
              ],
              onChanged: p.entregado
                  ? null
                  : (v) => setState(() => _repartidorId = v),
            ),
            if (repartidores.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'No hay repartidores. El dueño los crea en Usuarios.',
                ),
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
              onPressed: p.entregado ? null : () => _guardar(p),
              icon: const Icon(Icons.save),
              label: const Text('Guardar'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                if (!p.entregado && !_guardar(p)) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EtiquetaPage(pedidoId: p.id),
                  ),
                );
              },
              icon: const Icon(Icons.print),
              label: Text(
                p.entregado ? 'Ver etiqueta' : 'Guardar y ver etiqueta',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
