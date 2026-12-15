// Fotos de todas las pantallas y ventanas, como las vería cada puesto en un
// celular Android, con los datos de un día completo. Sirven para revisar a
// la vista cómo se ve todo sin tener que entrar con un PIN.
//
// Solo corre con CAPTURAS=1 (en GitHub, en un paso aparte). Las fotos
// quedan en la carpeta capturas/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/features/inicio/inicio_page.dart';
import 'package:planta_lupita/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'simulacion/escenario.dart';

final _activo = Platform.environment['CAPTURAS'] == '1';
final _raiz = GlobalKey();
var _numero = 0;
final _hechas = <String>{};

Future<void> _cargarLetras() async {
  final flutter = Platform.environment['FLUTTER_ROOT'];
  if (flutter == null) return;
  final dir = Directory('$flutter/bin/cache/artifacts/material_fonts');
  Future<ByteData> leer(File f) async =>
      ByteData.view((await f.readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final f in dir.listSync().whereType<File>()) {
    final nombre = f.uri.pathSegments.last;
    if (nombre.startsWith('Roboto-') && nombre.endsWith('.ttf')) {
      roboto.addFont(leer(f));
    }
  }
  await roboto.load();
  final iconos = File('${dir.path}/MaterialIcons-Regular.otf');
  if (iconos.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(leer(iconos))).load();
  }
}

Future<void> _foto(WidgetTester t, String nombre) async {
  await t.pumpAndSettle();
  _numero++;
  final archivo =
      'capturas/${_numero.toString().padLeft(3, '0')}_'
      '${nombre.replaceAll(RegExp(r'[^A-Za-z0-9áéíóúñÁÉÍÓÚÑ_-]+'), '_')}.png';
  final borde =
      _raiz.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final imagen = await borde.toImage(pixelRatio: 1.5);
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    File(archivo)
      ..createSync(recursive: true)
      ..writeAsBytesSync(datos!.buffer.asUint8List());
  });
}

/// Saca fotos de la pantalla bajando de a una pantalla hasta el final.
Future<void> _fotosBajando(WidgetTester t, String nombre) async {
  await _foto(t, nombre);
  final listas = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  if (listas.evaluate().isEmpty) return;
  final lista = listas.last;
  for (var i = 2; i <= 4; i++) {
    final pos = t.state<ScrollableState>(lista).position;
    if (pos.pixels >= pos.maxScrollExtent - 1) break;
    pos.jumpTo(
      (pos.pixels + pos.viewportDimension * 0.85).clamp(0, pos.maxScrollExtent),
    );
    await t.pumpAndSettle();
    await _foto(t, '$nombre (parte $i)');
  }
}

Future<AppStore> _abrir(WidgetTester t, Rol? rol) async {
  SharedPreferences.setMockInitialValues({
    'planta_lupita_datos_v1': negocioSimulado.serializar(),
  });
  final store = await AppStore.cargar();
  store.actual = rol == null
      ? null
      : store.negocio.usuario(usuariosSimulados[rol]);
  await t.pumpWidget(
    RepaintBoundary(
      key: _raiz,
      child: StoreScope(
        store: store,
        child: PlantaLupitaApp(key: UniqueKey()),
      ),
    ),
  );
  await t.pumpAndSettle();
  return store;
}

Future<void> _volver(WidgetTester t) async {
  final nav = find.byType(Navigator).evaluate();
  if (nav.isEmpty) return;
  Navigator.of(nav.first).maybePop();
  await t.pumpAndSettle();
  // Si preguntó "¿Salir sin guardar?", sale igual.
  if (find.text('¿Salir sin guardar?').evaluate().isNotEmpty) {
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
  }
}

Future<bool> _tocar(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    final listas = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    if (listas.evaluate().isEmpty) return false;
    try {
      await t.scrollUntilVisible(f, 300, scrollable: listas.last);
    } catch (_) {
      return false;
    }
  }
  if (f.evaluate().isEmpty) return false;
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first, warnIfMissed: false);
  await t.pumpAndSettle();
  return true;
}

/// Abre una ventana con [boton], le saca foto y la cierra.
Future<void> _ventana(WidgetTester t, Finder boton, String nombre) async {
  if (!await _tocar(t, boton)) return;
  await _foto(t, nombre);
  final cancelar = find.text('Cancelar');
  final entendido = find.text('Entendido');
  if (cancelar.evaluate().isNotEmpty) {
    await t.tap(cancelar.last);
  } else if (entendido.evaluate().isNotEmpty) {
    await t.tap(entendido.last);
  } else {
    await _volver(t);
  }
  await t.pumpAndSettle();
}

Future<void> _abrirApartado(WidgetTester t, String titulo) async {
  final menu = find.descendant(
    of: find.byKey(menuInicio),
    matching: find.byType(Scrollable),
  );
  t.state<ScrollableState>(menu.first).position.jumpTo(0);
  await t.pumpAndSettle();
  final tarjeta = find.descendant(
    of: find.byKey(menuInicio),
    matching: find.text(titulo),
  );
  await t.scrollUntilVisible(tarjeta, 200, scrollable: menu.first);
  await t.tap(tarjeta);
  await t.pumpAndSettle();
}

/// Ventanas y pantallas de detalle que se abren desde cada apartado.
Future<void> _detalles(WidgetTester t, String apartado) async {
  final ayuda = find.text('Ayuda');
  switch (apartado) {
    case 'Pedidos y reparto':
      await _ventana(t, find.text('Nuevo pedido'), 'Ventana nuevo pedido');
      if (await _tocar(t, find.text('Doña Lupe'))) {
        await _fotosBajando(t, 'Pedido pesar y asignar');
        await _ventana(t, find.text('Ayuda'), 'Ayuda pesar y asignar');
        await _volver(t);
      }
    case 'Entregas':
      if (await _tocar(t, find.text('Doña Lupe'))) {
        await _fotosBajando(t, 'Entrega y cobro');
        await _volver(t);
      }
    case 'Clientes':
      await _ventana(t, find.text('Nuevo cliente'), 'Ventana nuevo cliente');
      await _ventana(
        t,
        find.byTooltip('Editar cliente'),
        'Ventana editar cliente',
      );
    case 'Usuarios':
      await _ventana(t, find.text('Nuevo usuario'), 'Ventana nuevo usuario');
    case 'Proveedores':
      await _ventana(
        t,
        find.text('Nuevo proveedor'),
        'Ventana nuevo proveedor',
      );
    case 'Pollos vivos y faenamiento':
      await _ventana(
        t,
        find.text('Ingreso de pollos vivos'),
        'Ventana ingreso de pollos vivos',
      );
      await _ventana(
        t,
        find.text('Muertos o descartados'),
        'Ventana muertos o descartados',
      );
      await _ventana(
        t,
        find.text('Faenamiento del día'),
        'Ventana faenamiento',
      );
    case 'Sobrantes':
      await _ventana(
        t,
        find.text('Publicar para venta'),
        'Ventana publicar sobrantes',
      );
    case 'Carga al camión':
      await _tocar(t, find.text('Carretilla (+15)'));
      await _tocar(t, find.text('Carretilla (+15)'));
      await _foto(t, 'Carga con dos carretillas');
      await _ventana(t, find.text('Guardar carga'), 'Ventana guardar carga');
  }
  if (ayuda.evaluate().isNotEmpty) {
    await _ventana(t, ayuda, 'Ayuda $apartado');
  }
}

const _orden = [
  Rol.repartidor,
  Rol.distribuidor,
  Rol.cargador,
  Rol.administradora,
  Rol.dueno,
  Rol.mantenimiento,
];

void main() {
  testWidgets('Fotos de todas las pantallas', (t) async {
    t.view
      ..physicalSize =
          const Size(618, 1372) // 412 × 915 a 1.5
      ..devicePixelRatio = 1.5;
    addTearDown(t.view.reset);
    await t.runAsync(_cargarLetras);
    simularDia();

    // Entrar: lista de nombres y PIN.
    await _abrir(t, null);
    await _fotosBajando(t, 'Entrar - quien eres');
    await _tocar(t, find.text('Repartidor 1'));
    await _foto(t, 'Entrar - PIN');

    for (final rol in _orden) {
      await _abrir(t, rol);
      await _fotosBajando(t, 'Menu ${rol.nombre}');
      final titulos = find
          .descendant(
            of: find.byKey(menuInicio),
            matching: find.byWidgetPredicate(
              (w) => w is Text && w.style?.fontSize == 20,
            ),
          )
          .evaluate()
          .map((e) => (e.widget as Text).data!)
          .toList();
      // También los que están más abajo en el menú.
      final todos = <String>{...titulos};
      final lista = find.descendant(
        of: find.byKey(menuInicio),
        matching: find.byType(Scrollable),
      );
      final pos = t.state<ScrollableState>(lista.first).position;
      while (pos.pixels < pos.maxScrollExtent - 1) {
        pos.jumpTo((pos.pixels + 400).clamp(0, pos.maxScrollExtent));
        await t.pumpAndSettle();
        todos.addAll(
          find
              .descendant(
                of: find.byKey(menuInicio),
                matching: find.byWidgetPredicate(
                  (w) => w is Text && w.style?.fontSize == 20,
                ),
              )
              .evaluate()
              .map((e) => (e.widget as Text).data!),
        );
      }
      for (final apartado in todos) {
        if (!_hechas.add(apartado)) continue;
        await _abrirApartado(t, apartado);
        await _fotosBajando(t, '${rol.nombre} - $apartado');
        await _detalles(t, apartado);
        await _volver(t);
      }
    }
  }, skip: !_activo);
}
