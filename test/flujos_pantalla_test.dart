// Un día completo usando las pantallas como lo haría cada persona: se
// tocan botones y se escriben números; luego se revisa lo guardado.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/features/inicio/inicio_page.dart';
import 'package:planta_lupita/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _como(WidgetTester t, AppStore store, Usuario u) async {
  store.actual = u;
  await t.pumpWidget(
    StoreScope(
      store: store,
      child: PlantaLupitaApp(key: UniqueKey()),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _escribir(WidgetTester t, String etiqueta, String texto) async {
  final campo = find.widgetWithText(TextField, etiqueta).last;
  await t.ensureVisible(campo);
  await t.enterText(campo, texto);
  await t.pumpAndSettle();
}

Future<void> _tocar(WidgetTester t, String texto) async {
  await _sinMensajes(t);
  final boton = find.text(texto).last;
  await t.ensureVisible(boton);
  await t.pumpAndSettle();
  await t.tap(boton);
  await t.pumpAndSettle();
}

/// Toca la primera entrega del cliente (las que faltan entregar van arriba).
Future<void> _tocarPrimera(WidgetTester t, String texto) async {
  final item = find.text(texto).first;
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

/// Quita los mensajes de abajo (duran 6 s) para que no tapen botones.
Future<void> _sinMensajes(WidgetTester t) async {
  for (final m in find.byType(ScaffoldMessenger).evaluate()) {
    final estado = (m as StatefulElement).state as ScaffoldMessengerState;
    estado.removeCurrentSnackBar();
  }
  await t.pumpAndSettle();
}

Future<void> _abrir(WidgetTester t, String apartado) async {
  await _sinMensajes(t);
  if (find.byKey(menuInicio).evaluate().isEmpty) {
    // Ayuda a entender una falla: qué pantalla quedó abierta.
    final textos = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .take(30)
        .join(' | ');
    fail('No está el menú al abrir "$apartado". Pantalla: $textos');
  }
  final tarjeta = find.descendant(
    of: find.byKey(menuInicio),
    matching: find.text(apartado),
  );
  // Sin arrastrar el dedo (así no se activa "bajar para actualizar"):
  // se mueve la lista desde arriba hasta que aparezca el apartado.
  final posicion = t
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(menuInicio),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  posicion.jumpTo(0);
  await t.pump();
  while (tarjeta.evaluate().isEmpty &&
      posicion.pixels < posicion.maxScrollExtent) {
    posicion.jumpTo(
      (posicion.pixels + 200).clamp(0, posicion.maxScrollExtent).toDouble(),
    );
    await t.pump();
  }
  await t.ensureVisible(tarjeta);
  await t.pumpAndSettle();
  await t.tap(tarjeta);
  await t.pumpAndSettle();
}

Usuario _listo(Usuario u) => u
  ..pin = '5821'
  ..debeCambiarPin = false;

void main() {
  testWidgets('Un día por pantallas: pedido, reparto, entrega con vuelto '
      'pendiente, descuento, cobranza y resumen', (t) async {
    t.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.cargar();
    final n = store.negocio;
    final d = n.usuarios.first.id;
    final dist = _listo(
      n.agregarUsuario(
        d,
        nombre: 'Distribuidor',
        rol: Rol.distribuidor,
        pin: '1234',
      ),
    );
    final rep = _listo(
      n.agregarUsuario(
        d,
        nombre: 'Repartidor 1',
        rol: Rol.repartidor,
        pin: '1234',
        zona: Zona.guayzimi,
      ),
    );
    final adm = _listo(
      n.agregarUsuario(
        d,
        nombre: 'Administradora',
        rol: Rol.administradora,
        pin: '1234',
      ),
    );
    final lupe = n.agregarCliente(
      d,
      nombre: 'Doña Lupe',
      telefono: '0991234567',
    );
    n.registrarMovimiento(d, TipoMovimiento.carga, 20);

    // 1. El distribuidor crea el pedido desde la pantalla.
    await _como(t, store, dist);
    await _abrir(t, 'Pedidos y reparto');
    await _tocar(t, 'Nuevo pedido');
    await _tocar(t, 'Elige el cliente');
    await _tocar(t, 'Doña Lupe · Guayzimi');
    await _escribir(t, 'Pollos', '7');
    await _tocar(t, 'Crear');
    expect(n.pedidos, hasLength(1));
    final p = n.pedidos.single;
    expect(p.pollos, 7);
    expect(find.text('Doña Lupe'), findsWidgets);

    // 2. Lo pesa y le asigna repartidor.
    await _tocar(t, 'Doña Lupe');
    await _escribir(t, 'Peso en la balanza', '24');
    // El repartidor de la zona del cliente ya viene asignado.
    expect(find.text('Repartidor 1 · Guayzimi'), findsOneWidget);
    await _tocar(t, 'Guardar');
    expect(p.librasPollo, 24);
    expect(p.valor, 36);
    expect(p.repartidorId, rep.id);

    // 3. El repartidor entrega: el cliente paga con 40 y solo hay 2.50 de
    //    vuelto (de 4): 1.50 queda a favor del cliente.
    await _como(t, store, rep);
    await _abrir(t, 'Entregas');
    await _tocar(t, 'Doña Lupe');
    await _escribir(t, 'Monto que entrega el cliente', '40');
    expect(find.text('Vuelto: \$4.00'), findsOneWidget);
    await _tocar(t, 'No tengo todo el vuelto');
    await _escribir(t, 'Vuelto que sí le doy', '2.50');
    expect(find.textContaining('Queda pendiente: \$1.50'), findsOneWidget);
    await _tocar(t, 'Entregar y cobrar');
    expect(find.textContaining('Vuelto pendiente: \$1.50'), findsOneWidget);
    await _tocar(t, 'Confirmar');
    expect(p.entregado, isTrue);
    expect(n.saldoDe(p), 0);
    expect(n.saldoAFavorDe(lupe.id), 1.50);

    // 4. Siguiente entrega de 20: se descuenta el 1.50 y paga 18.50.
    final p2 = n.crearPedido(dist.id, clienteId: lupe.id, pollos: 5);
    n.repartir(
      dist.id,
      p2,
      pollos: 5,
      librasPollo: 13.33,
      librasMenudencia: 0,
      repartidorId: rep.id,
    );
    expect(p2.valor, 20);
    await _como(t, store, rep);
    await _abrir(t, 'Entregas');
    // La entrega anterior sigue en la lista por su vuelto pendiente.
    // (la segunda puede quedar más abajo de la pantalla)
    expect(find.text('Doña Lupe', skipOffstage: false), findsNWidgets(2));
    await _tocarPrimera(t, 'Doña Lupe');
    expect(find.text('−\$1.50'), findsOneWidget);
    expect(find.text('\$18.50'), findsOneWidget);
    await _escribir(t, 'Monto que entrega el cliente', '18.50');
    await _tocar(t, 'Entregar y cobrar');
    await _tocar(t, 'Confirmar');
    expect(n.saldoDe(p2), 0);
    expect(n.saldoAFavorDe(lupe.id), 0);

    // 5. Una tercera entrega queda pendiente: aparece en Cobranza.
    final p3 = n.crearPedido(dist.id, clienteId: lupe.id, pollos: 2);
    n.repartir(
      dist.id,
      p3,
      pollos: 2,
      librasPollo: 8,
      librasMenudencia: 0,
      repartidorId: rep.id,
    );
    await _como(t, store, rep);
    await _abrir(t, 'Entregas');
    await _tocarPrimera(t, 'Doña Lupe');
    await _tocar(t, 'Entregar y dejar pendiente');
    await _tocar(t, 'Confirmar');
    expect(n.deudaDe(lupe.id), 12);

    await _como(t, store, adm);
    await _abrir(t, 'Cobranza');
    await t.scrollUntilVisible(
      find.text('Escribir por WhatsApp'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Doña Lupe'), findsOneWidget);
    expect(find.text('Debe \$12.00'), findsOneWidget);
    expect(find.text('Escribir por WhatsApp'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    // 6. Resumen de entregas de la administradora: todo cuadra.
    await _abrir(t, 'Resumen de entregas');
    expect(find.text('Entregas hechas'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    final v = n.ventas(desde: hoy(), hasta: hoy());
    expect(v.valor, 68);
    expect(v.cobradoEfectivo, 37.50 + 18.50);
    expect(v.pendiente, 12);
    expect(find.text('\$68.00'), findsWidgets);
  });
}
