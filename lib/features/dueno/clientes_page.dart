import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/formato.dart';
import '../../app/graficos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  String _buscar = '';

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final lista =
        n.clientes
            .where(
              (c) =>
                  !c.eliminado &&
                  c.nombre.toLowerCase().contains(_buscar.toLowerCase()),
            )
            .toList()
          ..sort(
            (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
          );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes'),
        actions: [
          const BotonAyuda('Clientes', ayudaClientes),
          IconButton(
            tooltip: 'Importar lista',
            icon: const Icon(Icons.upload_file),
            onPressed: () => _importar(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editarCliente(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Buscar cliente',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _buscar = v),
            ),
          ),
          Expanded(
            child: lista.isEmpty
                ? const Vacio(
                    'Todavía no hay clientes. Agrégalos uno por uno o importa una lista.',
                  )
                : ListView(
                    children: [
                      for (final c in lista)
                        Fila(
                          icono: c.activo ? Icons.person : Icons.person_off,
                          color: !c.activo
                              ? Colors.grey
                              : n.deudaDe(c.id) > 0
                              ? rojo
                              : const Color(0xFFAD1457),
                          titulo: c.nombre,
                          detalle: conSello(
                            [
                              c.zona.nombre,
                              c.telefono.isNotEmpty
                                  ? c.telefono
                                  : 'sin teléfono (toca el lápiz)',
                              if (!c.activo) 'Desactivado',
                            ].join(' · '),
                            n,
                            c,
                          ),
                          derecha: n.deudaDe(c.id) > 0
                              ? 'Debe ${dinero(n.deudaDe(c.id))}'
                              : null,
                          colorDerecha: rojo,
                          alFinal: IconButton(
                            tooltip: 'Editar cliente',
                            icon: const Icon(Icons.edit),
                            onPressed: () => editarCliente(context, c),
                          ),
                          onTap: () => editarCliente(context, c),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _importar(BuildContext context) async {
    final texto = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.person, size: 44, color: Color(0xFFAD1457)),
        title: const Text('Importar clientes'),
        content: Column(
          spacing: 14,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pega la lista (por ejemplo, copiada de Excel). Una línea por cliente:\n'
              'nombre; teléfono; zona (guayzimi o fuera)',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: texto,
              maxLines: 8,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Doña Lupe; 0991234567; guayzimi',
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
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final store = StoreScope.read(context);
    var agregados = 0;
    store.hacer((n) => agregados = n.importarClientes(store.uid, texto.text));
    aviso(
      context,
      'Se agregaron $agregados clientes (los repetidos se omiten)',
    );
  }
}

/// Diálogo para crear o editar un cliente. Devuelve el cliente creado o editado.
Future<Cliente?> editarCliente(BuildContext context, Cliente? c) async {
  final nombre = TextEditingController(text: c?.nombre ?? '');
  final telefono = TextEditingController(text: c?.telefono ?? '');
  final notas = TextEditingController(text: c?.notas ?? '');
  var zona = c?.zona ?? Zona.guayzimi;
  var activo = c?.activo ?? true;
  final ini = {
    'nombre': nombre.text,
    'telefono': telefono.text,
    'zona': zona.name,
    'notas': notas.text,
    'activo': '$activo',
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        icon: const Icon(Icons.person, size: 44, color: Color(0xFFAD1457)),
        title: Text(c == null ? 'Nuevo cliente' : 'Editar cliente'),
        content: SingleChildScrollView(
          child: Column(
            spacing: 14,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombre,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              TextField(
                controller: telefono,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono / WhatsApp',
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<Zona>(
                isExpanded: true,
                initialValue: zona,
                decoration: const InputDecoration(
                  labelText: 'Zona (define el precio)',
                  prefixIcon: Icon(Icons.place),
                ),
                items: [
                  for (final z in Zona.values)
                    DropdownMenuItem(value: z, child: Text(z.nombre)),
                ],
                onChanged: (v) => set(() => zona = v ?? zona),
              ),
              TextField(
                controller: notas,
                decoration: const InputDecoration(
                  labelText: 'Notas',
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
              if (c != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activo'),
                  value: activo,
                  onChanged: (v) => set(() => activo = v),
                ),
            ],
          ),
        ),
        actions: [
          if (c != null &&
              StoreScope.read(context).negocio
                  .puedeEliminarClientes(StoreScope.read(context).uid))
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(d).colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eliminar'),
              onPressed: () {
                Navigator.pop(d, false);
                _eliminarCliente(context, c);
              },
            ),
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
    ),
  );
  if (ok != true || !context.mounted) return null;
  if (nombre.text.trim().isEmpty) {
    aviso(context, 'Escribe el nombre del cliente');
    return null;
  }
  final store = StoreScope.read(context);
  // ¿Ya existe con un nombre igual o muy parecido? ("ARMENDI" y
  // "armendi conguimi"). Solo al crear o al cambiar el nombre.
  if (c == null || nombre.text != ini['nombre']) {
    final igual = store.negocio.clienteParecido(nombre.text, excepto: c?.id);
    if (igual != null) {
      final seguir = await confirmar(
        context,
        '¿Es el mismo cliente?',
        'Ya existe "${igual.nombre}" '
            '(${igual.zona.nombre}${igual.telefono.isEmpty ? '' : ' · ${igual.telefono}'}). '
            'Si es la misma persona, toca Cancelar y usa ese. '
            'Toca Confirmar solo si es otro cliente distinto.',
      );
      if (!seguir || !context.mounted) return null;
    }
  }
  Cliente? r = c;
  store.hacer((n) {
    if (c == null) {
      r = n.agregarCliente(
        store.uid,
        nombre: nombre.text,
        telefono: telefono.text,
        zona: zona,
        notas: notas.text,
      );
    } else {
      // Solo los campos que la persona cambió en el diálogo.
      n.editarCliente(
        store.uid,
        c,
        nombre: nombre.text == ini['nombre'] ? c.nombre : nombre.text,
        telefono: telefono.text == ini['telefono'] ? c.telefono : telefono.text,
        zona: zona.name == ini['zona'] ? c.zona : zona,
        notas: notas.text == ini['notas'] ? c.notas : notas.text,
        activo: '$activo' == ini['activo'] ? c.activo : activo,
      );
    }
  });
  return r;
}

/// Elimina un cliente (solo Dueña, Administradora o Mantenimiento). No se
/// borra: sale de las listas y queda en el historial.
Future<void> _eliminarCliente(BuildContext context, Cliente c) async {
  final store = StoreScope.read(context);
  final error = store.negocio.errorEliminarCliente(c);
  if (error != null) {
    aviso(context, error);
    return;
  }
  if (!await confirmar(
    context,
    'Eliminar cliente',
    '¿Eliminar a ${c.nombre}? Ya no aparecerá en las listas. Sus pedidos '
        'anteriores y el historial se conservan.',
  )) {
    return;
  }
  if (!context.mounted) return;
  // Pudo cambiar mientras se confirmaba (por ejemplo, un pedido nuevo).
  final error2 = store.negocio.errorEliminarCliente(c);
  if (error2 != null) {
    aviso(context, error2);
    return;
  }
  store.hacer((n) => n.eliminarCliente(store.uid, c));
  if (c.eliminado) aviso(context, '${c.nombre} eliminado');
}
