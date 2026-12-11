import 'package:flutter/material.dart';

import '../../app/actualizar_todo.dart';
import '../../app/store.dart';
import '../../data/modelos.dart';
import '../administradora/pollos_vivos_page.dart';
import '../cargador/carga_page.dart';
import '../cobranza/cobranza_page.dart';
import '../distribuidor/pedidos_page.dart';
import '../distribuidor/sobrantes_page.dart';
import '../dueno/ajustes_page.dart';
import '../dueno/clientes_page.dart';
import '../dueno/historial_page.dart';
import '../dueno/panel_page.dart';
import '../dueno/precios_page.dart';
import '../dueno/proveedores_page.dart';
import '../dueno/reportes_page.dart';
import '../dueno/usuarios_page.dart';
import '../mantenimiento/mantenimiento_page.dart';
import '../repartidor/entregas_page.dart';
import '../respaldo/respaldo_page.dart';
import '../repartidor/resumen_dia_page.dart';
import '../repartidor/venta_ruta_page.dart';

class _Modulo {
  const _Modulo(this.titulo, this.icono, this.pagina);

  final String titulo;
  final IconData icono;
  final Widget Function() pagina;
}

final _panel = _Modulo(
  'Panel del día',
  Icons.dashboard,
  () => const PanelPage(),
);
final _pedidos = _Modulo(
  'Pedidos y reparto',
  Icons.assignment,
  () => const PedidosPage(),
);
final _entregas = _Modulo(
  'Entregas',
  Icons.local_shipping,
  () => const EntregasPage(),
);
final _ventaRuta = _Modulo(
  'Venta en ruta',
  Icons.add_shopping_cart,
  () => const VentaRutaPage(),
);
final _resumen = _Modulo(
  'Resumen de entregas',
  Icons.receipt_long,
  () => const ResumenDiaPage(),
);
final _vivos = _Modulo(
  'Pollos vivos y faenamiento',
  Icons.egg_alt,
  () => const PollosVivosPage(),
);
final _carga = _Modulo(
  'Carga al camión',
  Icons.fire_truck,
  () => const CargaPage(),
);
final _sobrantes = _Modulo(
  'Sobrantes',
  Icons.inventory_2,
  () => const SobrantesPage(),
);
final _cobranza = _Modulo(
  'Cobranza',
  Icons.request_quote,
  () => const CobranzaPage(),
);
final _reportes = _Modulo(
  'Reportes',
  Icons.bar_chart,
  () => const ReportesPage(),
);
final _clientes = _Modulo('Clientes', Icons.people, () => const ClientesPage());
final _proveedores = _Modulo(
  'Proveedores',
  Icons.agriculture,
  () => const ProveedoresPage(),
);
final _usuarios = _Modulo(
  'Usuarios',
  Icons.manage_accounts,
  () => const UsuariosPage(),
);
final _precios = _Modulo(
  'Precios',
  Icons.attach_money,
  () => const PreciosPage(),
);
final _ajustes = _Modulo('Ajustes', Icons.settings, () => const AjustesPage());
final _historial = _Modulo(
  'Historial de cambios',
  Icons.history,
  () => const HistorialPage(),
);

final _respaldo = _Modulo(
  'Respaldo sin señal',
  Icons.sms,
  () => const RespaldoPage(),
);

final _mantenimiento = _Modulo(
  'Mantenimiento',
  Icons.build,
  () => const MantenimientoPage(),
);

List<_Modulo> _modulosDe(Rol rol) => switch (rol) {
  Rol.mantenimiento => [_mantenimiento, ..._modulosDe(Rol.dueno), _ventaRuta],
  Rol.dueno => [
    _panel,
    _pedidos,
    _entregas,
    _resumen,
    _cobranza,
    _vivos,
    _carga,
    _sobrantes,
    _reportes,
    _clientes,
    _proveedores,
    _usuarios,
    _precios,
    _ajustes,
    _historial,
    _respaldo,
  ],
  Rol.administradora => [
    _vivos,
    _pedidos,
    _resumen,
    _cobranza,
    _clientes,
    _proveedores,
    _reportes,
    _respaldo,
  ],
  Rol.cargador => [_carga, _respaldo],
  Rol.distribuidor => [_pedidos, _resumen, _sobrantes, _clientes, _respaldo],
  Rol.repartidor => [_entregas, _ventaRuta, _resumen, _respaldo],
};

class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final u = store.actual!;
    final modulos = _modulosDe(u.rol);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              store.negocio.ajustes.nombrePlanta,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${u.nombre} · ${u.rol.nombre}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          const _EstadoSync(),
          IconButton(
            tooltip: 'Actualizar app y datos',
            icon: const Icon(Icons.sync),
            onPressed: () => actualizarTodo(context),
          ),
          IconButton(
            tooltip: 'Salir',
            icon: const Icon(Icons.logout),
            onPressed: store.salir,
          ),
        ],
      ),
      body: GridView.extent(
        maxCrossAxisExtent: 220,
        padding: const EdgeInsets.all(12),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.1,
        children: [
          for (final m in modulos)
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => m.pagina())),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        m.icono,
                        size: 32,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          m.titulo,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EstadoSync extends StatelessWidget {
  const _EstadoSync();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final conectado = store.servidorConfigurado;
    final error = store.errorSync;
    if (store.errorGuardado != null) {
      return Tooltip(
        message: store.errorGuardado!,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Chip(
            avatar: Icon(Icons.error, size: 18, color: Colors.red),
            label: Text('No se guarda en el equipo'),
          ),
        ),
      );
    }
    final texto = !conectado
        ? 'Modo local'
        : error != null
        ? 'Sin sincronizar'
        : store.porEnviar == 0
        ? 'Todo enviado'
        : '${store.porEnviar} por enviar';
    return Tooltip(
      message: !conectado
          ? 'Los datos se guardan solo en este equipo.'
          : error ?? 'Se sincroniza solo cuando hay datos o WiFi.',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Chip(
          avatar: Icon(
            !conectado
                ? Icons.phone_android
                : error != null
                ? Icons.cloud_off
                : store.porEnviar == 0
                ? Icons.cloud_done
                : Icons.cloud_upload,
            size: 18,
          ),
          label: Text(texto),
        ),
      ),
    );
  }
}
