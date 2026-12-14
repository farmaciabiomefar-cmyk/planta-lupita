import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/ayudas.dart';
import '../../app/graficos.dart';
import '../../app/sellos.dart';
import '../../app/anular.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

/// Herramientas del perfil de mantenimiento: estado de la sincronización,
/// respaldo de datos, restablecer PIN y corregir pedidos ya entregados.
/// Toda corrección queda en el historial.
class MantenimientoPage extends StatefulWidget {
  const MantenimientoPage({super.key});

  @override
  State<MantenimientoPage> createState() => _MantenimientoPageState();
}

class _MantenimientoPageState extends State<MantenimientoPage> {
  static const _porPagina = 50;
  var _buscar = '';
  var _mostrar = _porPagina;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final n = store.negocio;
    final cs = Theme.of(context).colorScheme;
    final encontrados = n.pedidos.reversed.where((p) {
      if (_buscar.isEmpty) return true;
      final num = _buscar.startsWith('#') ? _buscar.substring(1) : _buscar;
      return '${p.numero}' == num ||
          n.numeroDe(p) == num ||
          n.nombreCliente(p.clienteId).toLowerCase().contains(_buscar);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mantenimiento'),
        actions: const [BotonAyuda('Mantenimiento', ayudaMantenimiento)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Titulo('Sincronización'),
          Wrap(
            children: [
              Dato(
                'Estado',
                !store.servidorConfigurado
                    ? 'Modo local'
                    : store.errorSync != null
                    ? 'Con error'
                    : 'Conectado',
                color: store.errorSync != null ? cs.error : null,
              ),
              Dato('Cambios por enviar', '${store.porEnviar}'),
              Dato('Usuarios', '${n.usuarios.length}'),
              Dato('Clientes', '${n.clientes.length}'),
              Dato('Pedidos', '${n.pedidos.length}'),
              Dato('Pagos', '${n.pagos.length}'),
            ],
          ),
          if (store.errorSync != null)
            Card(
              color: cs.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(store.errorSync!),
              ),
            ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF1565C0),
              child: Icon(Icons.cloud_upload, color: Colors.white),
            ),
            title: const Text('Reintentar envío ahora'),
            subtitle: Text(
              store.porEnviar == 0
                  ? 'No hay cambios pendientes en este equipo.'
                  : 'Envía ya los ${store.porEnviar} cambios pendientes de este equipo '
                        '(solo lo que se modificó aquí; no pisa datos de otros equipos).',
            ),
            onTap: () {
              store.reintentarEnvio();
              aviso(context, 'Envío reintentado');
            },
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF2E7D32),
              child: Icon(Icons.save_alt, color: Colors.white),
            ),
            title: const Text('Copiar respaldo completo'),
            subtitle: const Text(
              'Copia todos los datos (formato JSON) para guardarlos en un archivo.',
            ),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: n.serializar()));
              if (context.mounted) {
                aviso(context, 'Respaldo copiado. Pégalo en un archivo .json');
              }
            },
          ),
          const Titulo('Usuarios'),
          for (final u in n.usuarios)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: u.activo ? colorDeRol(u.rol) : Colors.grey,
                child: Icon(
                  u.activo ? iconoDeRol(u.rol) : Icons.person_off,
                  color: Colors.white,
                ),
              ),
              title: Text(u.nombre),
              subtitle: Text(
                conSello(
                  [
                    u.rol.nombre,
                    if (n.debeCambiarPin(u)) 'debe cambiar PIN',
                    if (!u.activo) 'desactivado',
                  ].join(' · '),
                  n,
                  u,
                ),
              ),
              trailing: u.id == store.uid
                  ? null
                  : TextButton(
                      onPressed: () async {
                        if (await confirmar(
                          context,
                          'Restablecer PIN',
                          'El PIN de ${u.nombre} vuelve a 1234 y deberá '
                              'cambiarlo al entrar.',
                        )) {
                          store.hacer(
                            (n) => n.editarUsuario(
                              store.uid,
                              u,
                              nombre: u.nombre,
                              rol: u.rol,
                              pin: '1234',
                              zona: u.zona,
                              activo: u.activo,
                            ),
                          );
                          if (context.mounted) {
                            aviso(context, 'PIN restablecido');
                          }
                        }
                      },
                      child: const Text('Restablecer PIN'),
                    ),
            ),
          const Titulo('Corregir o anular pedidos (incluso entregados)'),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Buscar por número de pedido o cliente',
            ),
            onChanged: (t) => setState(() {
              _buscar = t.trim().toLowerCase();
              _mostrar = _porPagina;
            }),
          ),
          for (final p in encontrados.take(_mostrar))
            ListTile(
              leading: CircleAvatar(
                backgroundColor: p.anulado
                    ? Colors.grey
                    : colorDePedido(p, n.estadoDe(p)).$1,
                child: Icon(
                  p.anulado ? Icons.block : colorDePedido(p, n.estadoDe(p)).$2,
                  color: Colors.white,
                ),
              ),
              title: Text(
                '#${n.numeroDe(p)} · ${n.nombreCliente(p.clienteId)} · ${fechaCorta(p.fecha)}',
              ),
              subtitle: Text(
                conSello(
                  '${p.pollos} pollos · ${lb(p.librasPollo)} · ${dinero(p.valor)}'
                  '${p.entregado ? ' · entregado' : ''}'
                  '${p.anulado ? ' · ANULADO: ${p.motivoAnulacion}' : ''}',
                  n,
                  p,
                ),
              ),
              trailing: p.anulado
                  ? null
                  : IconButton(
                      tooltip: 'Anular pedido',
                      icon: const Icon(Icons.block),
                      onPressed: () => anularPedido(context, p),
                    ),
              onTap: p.anulado ? null : () => _corregir(context, p),
            ),
          if (encontrados.length > _mostrar)
            TextButton(
              onPressed: () => setState(() => _mostrar += _porPagina),
              child: Text(
                'Mostrar más (${encontrados.length - _mostrar} restantes)',
              ),
            ),
          if (encontrados.isEmpty) const Vacio('Ningún pedido coincide'),
        ],
      ),
    );
  }

  Future<void> _corregir(BuildContext context, Pedido p) async {
    final pollos = TextEditingController(text: '${p.pollos}');
    final libras = TextEditingController(text: '${p.librasPollo}');
    final men = TextEditingController(text: '${p.librasMenudencia}');
    final precio = TextEditingController(text: '${p.precioPollo}');
    final precioMen = TextEditingController(text: '${p.precioMenudencia}');
    final motivo = TextEditingController();
    // Valores al abrir: un campo que no se toca conserva el valor vigente
    // del pedido, aunque otro equipo lo haya cambiado mientras tanto.
    final ini = [
      pollos.text,
      libras.text,
      men.text,
      precio.text,
      precioMen.text,
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.assignment, size: 44, color: Color(0xFF1565C0)),
        title: Text(
          'Corregir pedido #${StoreScope.read(context).negocio.numeroDe(p)}',
        ),
        content: SingleChildScrollView(
          child: Column(
            spacing: 14,
            mainAxisSize: MainAxisSize.min,
            children: [
              CampoNumero(
                controller: pollos,
                etiqueta: 'Pollos',
                decimal: false,
              ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: libras,
                etiqueta: 'Libras de pollo',
                sufijo: 'lb',
              ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: men,
                etiqueta: 'Libras de menudencia',
                sufijo: 'lb',
              ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: precio,
                etiqueta: 'Precio pollo',
                sufijo: 'USD/lb',
              ),
              const SizedBox(height: 8),
              CampoNumero(
                controller: precioMen,
                etiqueta: 'Precio menudencia',
                sufijo: 'USD/lb',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: motivo,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la corrección (obligatorio)',
                  prefixIcon: Icon(Icons.edit_note),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Corregir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final q = pollos.text == ini[0] ? p.pollos : leerEntero(pollos.text);
    final lbs = libras.text == ini[1]
        ? p.librasPollo
        : leerOpcional(libras.text);
    final lbm = men.text == ini[2]
        ? p.librasMenudencia
        : leerOpcional(men.text);
    final pp = precio.text == ini[3] ? p.precioPollo : leerNumero(precio.text);
    final pm = precioMen.text == ini[4]
        ? p.precioMenudencia
        : leerNumero(precioMen.text);
    if (q == null ||
        q <= 0 ||
        lbs == null ||
        lbm == null ||
        pp == null ||
        pp <= 0 ||
        pm == null ||
        pm < 0) {
      aviso(context, 'Revisa los números');
      return;
    }
    if (motivo.text.trim().isEmpty) {
      aviso(context, 'Escribe el motivo de la corrección');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer(
      (n) => n.corregirPedido(
        store.uid,
        p,
        pollos: q,
        librasPollo: lbs,
        librasMenudencia: lbm,
        precioPollo: pp,
        precioMenudencia: pm,
        motivo: motivo.text.trim(),
      ),
    );
    aviso(
      context,
      'Pedido #${store.negocio.numeroDe(p)} corregido (queda en el historial)',
    );
  }
}
