import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/graficos.dart';
import '../../app/sellos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class ProveedoresPage extends StatelessWidget {
  const ProveedoresPage({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Proveedores de pollos vivos'),
        actions: [
          const BotonAyuda('Proveedores', ayudaProveedores),
          IconButton(
            tooltip: 'Importar lista',
            icon: const Icon(Icons.upload_file),
            onPressed: () => _importar(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editar(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo proveedor'),
      ),
      body: n.proveedores.isEmpty
          ? const Vacio(
              'Todavía no hay proveedores. Agrégalos uno por uno o importa una lista.',
            )
          : ListView(
              children: [
                for (final p in n.proveedores)
                  Fila(
                    icono: Icons.agriculture,
                    color: const Color(0xFF558B2F),
                    titulo: p.nombre,
                    detalle: conSello(p.telefono, n, p),
                    onTap: () => _editar(context, p),
                  ),
              ],
            ),
    );
  }

  Future<void> _editar(BuildContext context, Proveedor? p) async {
    final nombre = TextEditingController(text: p?.nombre ?? '');
    final telefono = TextEditingController(text: p?.telefono ?? '');
    final ini = {'nombre': nombre.text, 'telefono': telefono.text};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.agriculture, size: 44, color: Color(0xFF558B2F)),
        title: Text(p == null ? 'Nuevo proveedor' : 'Editar proveedor'),
        content: Column(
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
                labelText: 'Teléfono',
                prefixIcon: Icon(Icons.phone),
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
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (nombre.text.trim().isEmpty) {
      aviso(context, 'Escribe el nombre del proveedor');
      return;
    }
    final store = StoreScope.read(context);
    store.hacer((n) {
      if (p == null) {
        n.agregarProveedor(
          store.uid,
          nombre: nombre.text,
          telefono: telefono.text,
        );
      } else {
        // Solo los campos que la persona cambió en el diálogo.
        n.editarProveedor(
          store.uid,
          p,
          nombre: nombre.text == ini['nombre'] ? p.nombre : nombre.text,
          telefono: telefono.text == ini['telefono']
              ? p.telefono
              : telefono.text,
        );
      }
    });
  }

  Future<void> _importar(BuildContext context) async {
    final texto = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.agriculture, size: 44, color: Color(0xFF558B2F)),
        title: const Text('Importar proveedores'),
        content: Column(
          spacing: 14,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pega la lista. Una línea por proveedor: nombre; teléfono',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: texto,
              maxLines: 8,
              decoration: const InputDecoration(border: OutlineInputBorder()),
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
    store.hacer(
      (n) => agregados = n.importarProveedores(store.uid, texto.text),
    );
    aviso(context, 'Se agregaron $agregados proveedores');
  }
}
