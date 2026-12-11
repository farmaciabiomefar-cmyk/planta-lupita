// Pruebas de funcionamiento: usan las pantallas como lo haría una persona.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planta_lupita/app/store.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:planta_lupita/features/distribuidor/reparto_page.dart';
import 'package:planta_lupita/features/repartidor/entrega_page.dart';
import 'package:planta_lupita/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _envolver(AppStore store, Widget pagina) => StoreScope(
  store: store,
  child: MaterialApp(home: pagina),
);

Future<void> _escribir(WidgetTester t, String etiqueta, String texto) async {
  final campo = find.widgetWithText(TextField, etiqueta);
  await t.ensureVisible(campo);
  await t.enterText(campo, texto);
  await t.pumpAndSettle();
}

Future<void> _tocar(WidgetTester t, String texto) async {
  final boton = find.text(texto).last;
  await t.ensureVisible(boton);
  await t.pumpAndSettle();
  await t.tap(boton);
  await t.pumpAndSettle();
}

/// Usuario que ya eligió su PIN propio (si no, la app no deja trabajar).
Usuario? _listo(Usuario? u) => u
  ?..pin = '5821'
  ..debeCambiarPin = false;

void main() {
  testWidgets('El dueño entra con su PIN y ve su menú', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.cargar();
    await t.pumpWidget(
      StoreScope(store: store, child: const PlantaLupitaApp()),
    );
    await t.pumpAndSettle();

    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Dueño · Dueño').last);
    await t.pumpAndSettle();
    await _escribir(t, 'PIN', '1234');
    await _tocar(t, 'Entrar');

    expect(store.actual?.rol, Rol.dueno);
    // Primer ingreso con 1234: debe cambiar el PIN antes de seguir.
    expect(find.text('Hola Dueño: cambia tu PIN'), findsOneWidget);
    await _escribir(t, 'PIN nuevo', '1234');
    await _escribir(t, 'Repite el PIN nuevo', '1234');
    await _tocar(t, 'Guardar PIN');
    expect(find.text('No puedes usar 1234'), findsOneWidget);
    await _escribir(t, 'PIN nuevo', '5821');
    await _escribir(t, 'Repite el PIN nuevo', '5821');
    await _tocar(t, 'Guardar PIN');
    expect(store.actual!.pin, '5821');
    expect(store.negocio.debeCambiarPin(store.actual!), isFalse);
    expect(find.text('Panel del día'), findsOneWidget);

    // Otro equipo restablece su PIN mientras tiene una pantalla abierta:
    // la pantalla se cierra y ninguna acción se registra hasta cambiarlo.
    Navigator.of(t.element(find.text('Panel del día'))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Pantalla abierta')),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Pantalla abierta'), findsOneWidget);
    store.hacer((n) => n.usuario(store.uid)!.debeCambiarPin = true);
    await t.pumpAndSettle();
    expect(find.text('Pantalla abierta'), findsNothing);
    expect(find.text('Hola Dueño: cambia tu PIN'), findsOneWidget);
    final clientes = store.negocio.clientes.length;
    store.hacer((n) => n.agregarCliente(store.uid, nombre: 'No debe entrar'));
    expect(store.negocio.clientes.length, clientes);
  });

  testWidgets('PIN incorrecto no deja entrar', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.cargar();
    await t.pumpWidget(
      StoreScope(store: store, child: const PlantaLupitaApp()),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Dueño · Dueño').last);
    await t.pumpAndSettle();
    await _escribir(t, 'PIN', '9999');
    await _tocar(t, 'Entrar');
    expect(store.actual, isNull);
    expect(find.text('PIN incorrecto'), findsOneWidget);
  });

  testWidgets('Distribuidor pesa, repartidor cobra con vuelto', (t) async {
    final n = Negocio.inicial();
    final dueno = n.usuarios.first.id;
    final rep = n.agregarUsuario(
      dueno,
      nombre: 'Repartidor 2',
      rol: Rol.repartidor,
      pin: '2222',
      zona: Zona.fuera,
    );
    final mina = n.agregarCliente(
      dueno,
      nombre: 'Mina Armendi',
      zona: Zona.fuera,
    );
    final p = n.crearPedido(
      dueno,
      clienteId: mina.id,
      pollos: 15,
      repartidorId: rep.id,
    );
    SharedPreferences.setMockInitialValues({
      'planta_lupita_datos_v1': n.serializar(),
    });
    final store = await AppStore.cargar();
    store.actual = _listo(store.negocio.usuarios.first);

    // Distribuidor: 24 lb fuera de Guayzimi a $1.55 = $37.20
    await t.pumpWidget(_envolver(store, RepartoPage(pedidoId: p.id)));
    await t.pumpAndSettle();
    await _escribir(t, 'Peso en la balanza', '24');
    expect(find.text('\$37.20'), findsOneWidget);
    await _tocar(t, 'Guardar');
    final guardado = store.negocio.pedido(p.id)!;
    expect(guardado.librasPollo, 24);
    expect(guardado.valor, 37.2);

    // Repartidor: el cliente paga $40, vuelto $2.80
    store.actual = _listo(store.negocio.usuario(rep.id));
    await t.pumpWidget(_envolver(store, EntregaPage(pedidoId: p.id)));
    await t.pumpAndSettle();
    await _escribir(t, 'Monto que entrega el cliente', '40');
    expect(find.text('Vuelto: \$2.80'), findsOneWidget);
    await _tocar(t, 'Entregar y cobrar');
    await _tocar(t, 'Confirmar');

    expect(guardado.entregado, isTrue);
    expect(guardado.entregadoPor, rep.id);
    expect(store.negocio.saldoDe(guardado), 0);
    expect(store.negocio.estadoDe(guardado), EstadoCobro.pagado);
  });

  testWidgets('Abono deja saldo pendiente por pedido', (t) async {
    final n = Negocio.inicial();
    final dueno = n.usuarios.first.id;
    final lupe = n.agregarCliente(dueno, nombre: 'Doña Lupe');
    final p = n.crearPedido(dueno, clienteId: lupe.id, pollos: 10);
    n.repartir(dueno, p, pollos: 10, librasPollo: 27, librasMenudencia: 0);
    SharedPreferences.setMockInitialValues({
      'planta_lupita_datos_v1': n.serializar(),
    });
    final store = await AppStore.cargar();
    store.actual = _listo(store.negocio.usuarios.first);

    await t.pumpWidget(_envolver(store, EntregaPage(pedidoId: p.id)));
    await t.pumpAndSettle();
    await _escribir(t, 'Monto que entrega el cliente', '20');
    expect(find.text('Abono: queda debiendo \$20.50'), findsOneWidget);
    await _tocar(t, 'Entregar y cobrar');
    await _tocar(t, 'Confirmar');

    final x = store.negocio.pedido(p.id)!;
    expect(store.negocio.estadoDe(x), EstadoCobro.abono);
    expect(store.negocio.saldoDe(x), 20.5);
    expect(store.negocio.deudaDe(lupe.id), 20.5);
  });

  testWidgets('No se entrega ni cobra un pedido sin pesar', (t) async {
    final n = Negocio.inicial();
    final dueno = n.usuarios.first.id;
    final c = n.agregarCliente(dueno, nombre: 'Tienda Juan');
    final p = n.crearPedido(
      dueno,
      clienteId: c.id,
      pollos: 7,
      librasMenudencia: 2,
    );
    SharedPreferences.setMockInitialValues({
      'planta_lupita_datos_v1': n.serializar(),
    });
    final store = await AppStore.cargar();
    store.actual = _listo(store.negocio.usuarios.first);

    await t.pumpWidget(_envolver(store, EntregaPage(pedidoId: p.id)));
    await t.pumpAndSettle();
    expect(find.textContaining('Falta pesar este pedido'), findsOneWidget);
    expect(find.text('Entregar y cobrar'), findsNothing);
    expect(find.text('Entregar y dejar pendiente'), findsNothing);
    expect(find.text('Marcar como entregado'), findsNothing);
  });

  testWidgets(
    'Si desactivan al usuario desde otro equipo, se cierra su sesión',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final store = await AppStore.cargar();
      final n = store.negocio;
      final d = n.usuarios.first.id;
      final dist = _listo(
        n.agregarUsuario(d, nombre: 'Dist', rol: Rol.distribuidor, pin: '1234'),
      )!;
      store.actual = dist;
      await t.pumpWidget(
        StoreScope(store: store, child: const PlantaLupitaApp()),
      );
      await t.pumpAndSettle();
      expect(find.text('Pedidos y reparto'), findsOneWidget);
      // Llega del servidor: desactivado.
      final datos = dist.toJson()..['activo'] = false;
      n.aplicarRemoto('usuarios', dist.id, datos);
      final clientes = n.clientes.length;
      store.hacer((x) => x.agregarCliente(dist.id, nombre: 'No debe entrar'));
      expect(n.clientes.length, clientes, reason: 'no registra nada');
      store.reintentarEnvio(); // avisa a las pantallas
      await t.pumpAndSettle();
      expect(store.actual, isNull);
      expect(find.text('Entrar'), findsOneWidget);
    },
  );
}
