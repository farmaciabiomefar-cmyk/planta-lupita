import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/graficos.dart';
import '../../app/sellos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class UsuariosPage extends StatelessWidget {
  const UsuariosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Usuarios'),
        actions: const [BotonAyuda('Usuarios', ayudaUsuarios)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editar(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo usuario'),
      ),
      body: ListView(
        children: [
          for (final u in n.usuarios)
            Fila(
              icono: u.activo ? iconoDeRol(u.rol) : Icons.person_off,
              color: u.activo ? colorDeRol(u.rol) : Colors.grey,
              titulo: u.nombre,
              detalle: conSello(
                [
                  u.rol.nombre,
                  if (u.zona != null) u.zona!.nombre,
                  if (!u.activo) 'Desactivado',
                ].join(' · '),
                n,
                u,
              ),
              onTap: () => _editar(context, u),
            ),
        ],
      ),
    );
  }

  Future<void> _editar(BuildContext context, Usuario? u) async {
    final store = StoreScope.read(context);
    final soyMantenimiento = store.negocio.puedeGestionarMantenimiento(
      store.uid,
    );
    if (u?.rol == Rol.mantenimiento && !soyMantenimiento) {
      aviso(
        context,
        'Solo el perfil de mantenimiento puede editar este usuario',
      );
      return;
    }
    // Solo mantenimiento puede crear o asignar el rol de mantenimiento.
    final roles = Rol.values
        .where((r) => r != Rol.mantenimiento || soyMantenimiento)
        .toList();
    final nombre = TextEditingController(text: u?.nombre ?? '');
    final pin = TextEditingController(text: u?.pin ?? '');
    var rol = u?.rol ?? Rol.repartidor;
    Zona? zona = u?.zona ?? Zona.guayzimi;
    var activo = u?.activo ?? true;
    final ini = {
      'nombre': nombre.text,
      'rol': rol.name,
      'pin': pin.text,
      'zona': '${u?.zona?.name}',
      'activo': '$activo',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          icon: const Icon(
            Icons.manage_accounts,
            size: 44,
            color: Color(0xFF455A64),
          ),
          title: Text(u == null ? 'Nuevo usuario' : 'Editar usuario'),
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
                const SizedBox(height: 8),
                DropdownButtonFormField<Rol>(
                  isExpanded: true,
                  initialValue: rol,
                  decoration: const InputDecoration(
                    labelText: 'Rol',
                    prefixIcon: Icon(Icons.badge),
                  ),
                  items: [
                    for (final r in roles)
                      DropdownMenuItem(value: r, child: Text(r.nombre)),
                  ],
                  onChanged: (v) => set(() => rol = v ?? rol),
                ),
                if (rol == Rol.repartidor) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Zona>(
                    isExpanded: true,
                    initialValue: zona,
                    decoration: const InputDecoration(
                      labelText: 'Zona de entregas',
                      prefixIcon: Icon(Icons.place),
                    ),
                    items: [
                      for (final z in Zona.values)
                        DropdownMenuItem(value: z, child: Text(z.nombre)),
                    ],
                    onChanged: (v) => set(() => zona = v),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: pin,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'PIN (4 a 6 números)',
                    prefixIcon: Icon(Icons.lock),
                  ),
                ),
                if (u != null)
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
      ),
    );
    if (ok != true || !context.mounted) return;
    final pinTxt = pin.text.trim();
    if (nombre.text.trim().isEmpty || !RegExp(r'^\d{4,6}$').hasMatch(pinTxt)) {
      aviso(context, 'Escribe un nombre y un PIN de 4 a 6 números');
      return;
    }
    if (u != null && u.id == store.uid && (rol != u.rol || !activo)) {
      aviso(context, 'No puedes cambiar tu propio rol ni desactivarte');
      return;
    }
    final z = rol == Rol.repartidor ? zona : null;
    store.hacer((n) {
      if (u == null) {
        n.agregarUsuario(
          store.uid,
          nombre: nombre.text,
          rol: rol,
          pin: pinTxt,
          zona: z,
        );
      } else {
        // Solo los campos que la persona cambió en el diálogo.
        n.editarUsuario(
          store.uid,
          u,
          nombre: nombre.text == ini['nombre'] ? u.nombre : nombre.text,
          rol: rol.name == ini['rol'] ? u.rol : rol,
          pin: pinTxt == ini['pin'] ? u.pin : pinTxt,
          zona: '${z?.name}' == ini['zona'] ? u.zona : z,
          activo: '$activo' == ini['activo'] ? u.activo : activo,
        );
      }
    });
  }
}
