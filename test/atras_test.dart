// El botón "atrás" del Android: no debe perderse lo que se escribió.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/features/inicio/inicio_page.dart';
import 'package:planta_lupita/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Atrás con una carga sin guardar pregunta antes de salir', (
    t,
  ) async {
    t.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.cargar();
    final n = store.negocio;
    final carg =
        n.agregarUsuario(
            n.usuarios.first.id,
            nombre: 'Cargador',
            rol: Rol.cargador,
            pin: '1234',
          )
          ..pin = '5821'
          ..debeCambiarPin = false;
    store.actual = carg;
    await t.pumpWidget(
      StoreScope(store: store, child: const PlantaLupitaApp()),
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Carga al camión'));
    await t.pumpAndSettle();
    await t.tap(find.text('Carretilla (+15)'));
    await t.pumpAndSettle();

    // Atrás del teléfono: pregunta y, si cancela, sigue la cuenta.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);

    // Atrás otra vez y confirma: vuelve al menú sin guardar nada.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(find.byKey(menuInicio), findsOneWidget);
    expect(n.movimientos.where((m) => m.tipo == TipoMovimiento.carga), isEmpty);

    // Sin nada escrito, atrás sale directo sin preguntar.
    await t.tap(find.text('Carga al camión'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('¿Salir sin guardar?'), findsNothing);
    expect(find.byKey(menuInicio), findsOneWidget);
  });
}
