// Simulación de un día completo: primero las reglas (todos los cálculos),
// luego todas las pantallas de cada perfil con esos datos, en computadora y
// en un teléfono. Nada de esto toca los datos reales.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/features/inicio/inicio_page.dart';
import 'package:planta_lupita/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'simulacion/escenario.dart';

Future<AppStore> _abrirComo(WidgetTester t, Rol rol) async {
  SharedPreferences.setMockInitialValues({
    'planta_lupita_datos_v1': negocioSimulado.serializar(),
  });
  final store = await AppStore.cargar();
  store.actual = store.negocio.usuario(usuariosSimulados[rol]);
  await t.pumpWidget(StoreScope(store: store, child: const PlantaLupitaApp()));
  await t.pumpAndSettle();
  return store;
}

Future<void> _volver(WidgetTester t) async {
  await t.pageBack();
  await t.pumpAndSettle();
}

const _dueno = [
  'Panel del día',
  'Pedidos y reparto',
  'Entregas',
  'Resumen de entregas',
  'Cobranza',
  'Pollos vivos y faenamiento',
  'Carga al camión',
  'Sobrantes',
  'Reportes',
  'Clientes',
  'Proveedores',
  'Usuarios',
  'Precios',
  'Ajustes',
  'Historial de cambios',
];

/// Apartados que debe tener el menú de cada perfil.
const _menus = {
  Rol.mantenimiento: ['Mantenimiento', ..._dueno, 'Venta en ruta'],
  Rol.dueno: _dueno,
  Rol.administradora: [
    'Pollos vivos y faenamiento',
    'Pedidos y reparto',
    'Resumen de entregas',
    'Cobranza',
    'Clientes',
    'Proveedores',
    'Reportes',
  ],
  Rol.cargador: ['Carga al camión'],
  Rol.distribuidor: [
    'Pedidos y reparto',
    'Resumen de entregas',
    'Sobrantes',
    'Clientes',
  ],
  Rol.repartidor: ['Entregas', 'Venta en ruta', 'Resumen de entregas'],
};

/// Busca un apartado en el menú (desplazándose si hace falta) y lo abre.
Future<void> _abrirApartado(WidgetTester t, String titulo) async {
  final tarjeta = find.descendant(
    of: find.byKey(menuInicio),
    matching: find.text(titulo),
  );
  final menu = find
      .descendant(of: find.byKey(menuInicio), matching: find.byType(Scrollable))
      .first;
  // Siempre desde arriba del menú y hacia abajo.
  t.state<ScrollableState>(menu).position.jumpTo(0);
  await t.pumpAndSettle();
  await t.scrollUntilVisible(tarjeta, 200, scrollable: menu);
  await t.ensureVisible(tarjeta);
  await t.pumpAndSettle();
  await t.tap(tarjeta);
  await t.pumpAndSettle();
  expect(find.byKey(menuInicio), findsNothing, reason: 'No abrió $titulo');
}

/// Desplaza la lista principal de la pantalla hasta ver [texto] y lo toca.
Future<void> _bajarYTocar(WidgetTester t, String texto) async {
  final f = find.text(texto);
  await t.scrollUntilVisible(
    f,
    200,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

void main() {
  test('Día completo: todos los cálculos y reglas', () {
    final r = simularDia();
    // ignore: avoid_print
    print(r.pasos.join('\n'));
    expect(r.fallas, isEmpty, reason: r.fallas.join('\n'));
    expect(r.pasos.length, greaterThan(70));
  });

  // (tamaño de pantalla, letra del teléfono). En Android la letra puede
  // estar agrandada hasta el doble en Ajustes → Pantalla.
  final tamanos = {
    'computadora': (const Size(1280, 800), 1.0),
    'teléfono': (const Size(360, 780), 1.0),
    'teléfono con letra grande': (const Size(360, 780), 1.3),
    'teléfono con letra al máximo': (const Size(360, 780), 2.0),
  };
  for (final tam in tamanos.entries) {
    for (final rol in _menus.keys) {
      testWidgets('Pantallas de ${rol.nombre} en ${tam.key}', (t) async {
        simularDia();
        t.view
          ..physicalSize = tam.value.$1
          ..devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = tam.value.$2;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await _abrirComo(t, rol);
        final menu = _menus[rol]!;
        // Abre uno por uno todos los apartados del menú del perfil.
        final tarjetas = find.descendant(
          of: find.byKey(menuInicio),
          matching: find.byType(InkWell),
        );
        expect(tarjetas, findsWidgets);
        for (final titulo in menu) {
          await _abrirApartado(t, titulo);
          await _volver(t);
        }
        final abiertos = menu;

        // Detalles de un pedido con datos reales.
        if (abiertos.contains('Pedidos y reparto')) {
          await _abrirApartado(t, 'Pedidos y reparto');
          await _bajarYTocar(t, 'Doña Lupe');
          expect(find.text('Pedido #1'), findsOneWidget);
          await t.tap(find.byTooltip('Etiqueta'));
          await t.pumpAndSettle();
          await _volver(t);
          await _volver(t);
          await _volver(t);
        }
        if (abiertos.contains('Entregas')) {
          await _abrirApartado(t, 'Entregas');
          await _bajarYTocar(t, 'Doña Lupe');
          expect(find.textContaining('Doña Lupe'), findsWidgets);
          await _volver(t);
          await _volver(t);
        }
      });
    }
  }
}
