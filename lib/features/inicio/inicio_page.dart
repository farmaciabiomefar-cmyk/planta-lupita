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
import '../repartidor/resumen_dia_page.dart';
import '../repartidor/venta_ruta_page.dart';

class _Modulo {
  const _Modulo(this.titulo, this.icono, this.pagina);

  final String titulo;
  final IconData icono;
  final Widget Function() pagina;

  /// Una línea sencilla que explica para qué sirve.
  String get ayuda => _ayudas[titulo] ?? '';

  /// Cada opción tiene su color, para reconocerla de un vistazo.
  Color get color => _colores[titulo] ?? const Color(0xFF616161);
}

const _colores = {
  'Panel del día': Color(0xFF283593),
  'Pedidos y reparto': Color(0xFF1565C0),
  'Entregas': Color(0xFF2E7D32),
  'Venta en ruta': Color(0xFF00796B),
  'Resumen de entregas': Color(0xFF6A1B9A),
  'Pollos vivos y faenamiento': Color(0xFFEF6C00),
  'Carga al camión': Color(0xFF5D4037),
  'Sobrantes': Color(0xFF00838F),
  'Cobranza': Color(0xFFC62828),
  'Reportes': Color(0xFF4527A0),
  'Clientes': Color(0xFFAD1457),
  'Proveedores': Color(0xFF558B2F),
  'Usuarios': Color(0xFF455A64),
  'Precios': Color(0xFF2E7D32),
  'Ajustes': Color(0xFF616161),
  'Historial de cambios': Color(0xFF6D4C41),
  'Mantenimiento': Color(0xFF424242),
};

const _ayudas = {
  'Panel del día': 'Cómo va el día: pollos, pedidos y dinero',
  'Pedidos y reparto': 'Anotar pedidos, pesar y asignar repartidor',
  'Entregas': 'Entregas pendientes: entregar y cobrar',
  'Venta en ruta': 'Vender a alguien que no hizo pedido',
  'Resumen de entregas': 'Cuánto se entregó y cobró hoy',
  'Pollos vivos y faenamiento': 'Pollos que llegan, se mueren y se faenan',
  'Carga al camión': 'Anotar cuántos pollos suben al camión',
  'Sobrantes': 'Pollos que sobraron: vender o refrigerar',
  'Cobranza': 'Quién debe y avisarles por WhatsApp',
  'Reportes': 'Ventas y cobros por fecha',
  'Clientes': 'Ver, agregar o corregir clientes',
  'Proveedores': 'Quién nos vende los pollos vivos',
  'Usuarios': 'Personas que usan la app y sus PIN',
  'Precios': 'Precio de la libra de pollo y menudencia',
  'Ajustes': 'Nombre de la planta e impresora',
  'Historial de cambios': 'Todo lo que se hizo, quién y cuándo',
  'Mantenimiento': 'Herramientas para arreglar el sistema',
};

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
  ],
  Rol.administradora => [
    _vivos,
    _pedidos,
    _resumen,
    _cobranza,
    _clientes,
    _proveedores,
    _reportes,
  ],
  Rol.cargador => [_carga],
  Rol.distribuidor => [_pedidos, _resumen, _sobrantes, _clientes],
  Rol.repartidor => [_entregas, _ventaRuta, _resumen],
};

/// Lista de opciones del inicio (la usan las pruebas para encontrarla).
const menuInicio = Key('menu-inicio');

class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final u = store.actual!;
    final modulos = _modulosDe(u.rol);
    return Scaffold(
      appBar: AppBar(
        title: Text('Hola, ${u.nombre}', overflow: TextOverflow.ellipsis),
      ),
      // Deslizar hacia abajo actualiza todo, como el F5 de la computadora.
      body: RefreshIndicator(
        onRefresh: () => actualizarTodo(context, preguntar: false),
        child: ListView(
          key: menuInicio,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            const _EstadoSync(),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                '¿Qué vas a hacer? Toca una opción',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final m in modulos)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => m.pagina())),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: m.color,
                            child: Icon(m.icono, size: 34, color: Colors.white),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.titulo,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (m.ayuda.isNotEmpty)
                                  Text(
                                    m.ayuda,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: m.color, size: 34),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => actualizarTodo(context),
              icon: const Icon(Icons.sync),
              label: const Text('Actualizar app y datos'),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Text(
                'Envía lo tuyo, trae lo nuevo y deja todo guardado en este '
                'celular para trabajar sin internet. También puedes deslizar '
                'el menú hacia abajo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: store.salir,
              icon: const Icon(Icons.logout),
              label: const Text('Salir'),
            ),
          ],
        ),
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
    final (
      Color fondo,
      IconData icono,
      String titulo,
      String detalle,
    ) = store.errorGuardado != null
        ? (
            Colors.red.shade100,
            Icons.error,
            'No se guarda en el equipo',
            'Avisa a la persona de mantenimiento.',
          )
        : !conectado
        ? (
            Colors.blueGrey.shade100,
            Icons.phone_android,
            'Modo local',
            'Los datos se guardan solo en este equipo.',
          )
        : error != null
        ? (
            Colors.orange.shade100,
            Icons.cloud_off,
            'Sin sincronizar',
            'Busca señal o WiFi y toca "Actualizar app y datos".',
          )
        : store.porEnviar == 0
        ? (
            Colors.green.shade100,
            Icons.cloud_done,
            'Todo enviado',
            'Todo está guardado y llegó a la planta.',
          )
        : (
            Colors.amber.shade100,
            Icons.cloud_upload,
            '${store.porEnviar} por enviar',
            'Están guardados aquí y se envían solos al tener señal.',
          );
    return Card(
      color: fondo,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icono, size: 36, color: Colors.black87),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  Text(
                    detalle,
                    style: const TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
