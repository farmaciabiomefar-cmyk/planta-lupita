// Simulación de un día completo: primero las reglas (todos los cálculos),
// luego todas las pantallas de cada perfil con esos datos, en computadora y
// en un teléfono. Nada de esto toca los datos reales.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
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

/// Abre y cierra cada apartado del menú del perfil.
Future<List<String>> _recorrerMenu(WidgetTester t) async {
  final abiertos = <String>[];
  final tarjetas = find.descendant(
    of: find.byType(GridView),
    matching: find.byType(InkWell),
  );
  final total = tarjetas.evaluate().length;
  for (var i = 0; i < total; i++) {
    final tarjeta = tarjetas.at(i);
    await t.ensureVisible(tarjeta);
    final titulo = t
        .widget<Text>(find.descendant(of: tarjeta, matching: find.byType(Text)))
        .data!;
    await t.tap(tarjeta);
    await t.pumpAndSettle();
    expect(find.byType(GridView), findsNothing, reason: 'No abrió $titulo');
    abiertos.add(titulo);
    await _volver(t);
  }
  return abiertos;
}

void main() {
  test('Día completo: todos los cálculos y reglas', () {
    final r = simularDia();
    // ignore: avoid_print
    print(r.pasos.join('\n'));
    expect(r.fallas, isEmpty, reason: r.fallas.join('\n'));
    expect(r.pasos.length, greaterThan(70));
  });

  final tamanos = {
    'computadora': const Size(1280, 800),
    'teléfono': const Size(360, 780),
  };
  final esperados = {
    Rol.mantenimiento: 16,
    Rol.dueno: 13,
    Rol.administradora: 5,
    Rol.cargador: 1,
    Rol.distribuidor: 3,
    Rol.repartidor: 3,
  };

  for (final tam in tamanos.entries) {
    for (final rol in esperados.keys) {
      testWidgets('Pantallas de ${rol.nombre} en ${tam.key}', (t) async {
        simularDia();
        t.view
          ..physicalSize = tam.value
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await _abrirComo(t, rol);
        final abiertos = await _recorrerMenu(t);
        expect(abiertos.length, esperados[rol], reason: abiertos.join(', '));

        // Detalles de un pedido con datos reales.
        if (abiertos.contains('Pedidos y reparto')) {
          await t.tap(find.text('Pedidos y reparto'));
          await t.pumpAndSettle();
          await t.tap(find.text('Doña Lupe').first);
          await t.pumpAndSettle();
          expect(find.text('Pedido #1'), findsOneWidget);
          await t.tap(find.byTooltip('Etiqueta'));
          await t.pumpAndSettle();
          await _volver(t);
          await _volver(t);
          await _volver(t);
        }
        if (abiertos.contains('Entregas')) {
          await t.tap(find.text('Entregas'));
          await t.pumpAndSettle();
          await t.tap(find.text('Doña Lupe').first);
          await t.pumpAndSettle();
          expect(find.textContaining('Doña Lupe'), findsWidgets);
          await _volver(t);
          await _volver(t);
        }
      });
    }
  }
}
