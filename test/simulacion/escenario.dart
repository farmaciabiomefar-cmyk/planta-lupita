// Simulación de un día completo de la Planta Lupita, con todos los perfiles,
// usando las mismas reglas de negocio de la app. Cada número esperado está
// calculado a mano. Se ejecuta en pruebas, nunca sobre los datos reales.

import 'dart:convert';

import 'package:planta_lupita/core/calculos.dart';
import 'package:planta_lupita/data/modelos.dart';
import 'package:planta_lupita/data/negocio.dart';
import 'package:planta_lupita/data/pendientes.dart';

/// Resultado de la simulación: pasos revisados y fallas encontradas.
class Revision {
  final pasos = <String>[];
  final fallas = <String>[];

  void ver(String paso, Object? obtenido, Object? esperado) {
    final ok = obtenido is double && esperado is num
        ? (obtenido - esperado).abs() < 0.001
        : obtenido == esperado;
    pasos.add('${ok ? 'OK ' : 'MAL'} $paso: $obtenido');
    if (!ok) fallas.add('$paso: se obtuvo $obtenido, se esperaba $esperado');
  }

  void falla(String paso, void Function() accion) {
    try {
      accion();
      pasos.add('MAL $paso: debía rechazarse');
      fallas.add('$paso: debía rechazarse y se aceptó');
    } catch (e) {
      pasos.add('OK  $paso: rechazado ($e)');
    }
  }
}

Map<String, dynamic> _json(Map<String, Object?> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

/// Documentos en orden fijo (el orden de llegada no importa).
String _ordenado(Map<String, Map<String, Object?>> docs) {
  final claves = docs.keys.toList()..sort();
  return jsonEncode({for (final k in claves) k: docs[k]});
}

/// Datos de la simulación para revisar también las pantallas.
late Negocio negocioSimulado;
late Map<Rol, String> usuariosSimulados;

Revision simularDia() {
  final r = Revision();
  final n = Negocio.inicial();
  final f = hoy();
  final dueno = n.usuarios.first;
  final d = dueno.id;

  // ---------------------------------------------------- 1. Preparación
  final mant = n.agregarUsuario(
    d,
    nombre: 'Mantenimiento',
    rol: Rol.mantenimiento,
    pin: '1234',
  );
  final adm = n.agregarUsuario(
    d,
    nombre: 'Administradora',
    rol: Rol.administradora,
    pin: '1234',
  );
  final carg = n.agregarUsuario(
    d,
    nombre: 'Cargador',
    rol: Rol.cargador,
    pin: '1234',
  );
  final dist = n.agregarUsuario(
    d,
    nombre: 'Distribuidor',
    rol: Rol.distribuidor,
    pin: '1234',
  );
  final rep1 = n.agregarUsuario(
    d,
    nombre: 'Repartidor 1',
    rol: Rol.repartidor,
    pin: '1234',
    zona: Zona.guayzimi,
  );
  final rep2 = n.agregarUsuario(
    d,
    nombre: 'Repartidor 2',
    rol: Rol.repartidor,
    pin: '1234',
    zona: Zona.fuera,
  );
  r.ver('Nuevos usuarios deben cambiar PIN', n.debeCambiarPin(rep1), true);
  r.ver(
    'No acepta 1234 como PIN propio',
    n.errorPinNuevo(rep1, '1234') != null,
    true,
  );
  var pin = 5000;
  for (final u in n.usuarios) {
    n.cambiarMiPin(u, '${pin++}');
  }
  r.ver('Todos con PIN propio', n.usuarios.any(n.debeCambiarPin), false);
  r.ver('Entrar con PIN correcto', n.login(rep1.id, rep1.pin)?.id, rep1.id);
  r.ver('Entrar con PIN incorrecto', n.login(rep1.id, '0000'), null);
  r.falla(
    'Un segundo Mantenimiento creado por el dueño',
    () => n.agregarUsuario(d, nombre: 'X', rol: Rol.mantenimiento, pin: '1234'),
  );

  final prov = n.agregarProveedor(adm.id, nombre: 'Avícola El Valle');
  final lupe = n.agregarCliente(adm.id, nombre: 'Doña Lupe', telefono: '0991');
  final rosa = n.agregarCliente(
    adm.id,
    nombre: 'Rosa',
    zona: Zona.fuera,
    telefono: '0992',
  );
  final pedro = n.agregarCliente(dist.id, nombre: 'Pedro');
  final ana = n.agregarCliente(rep1.id, nombre: 'Ana');
  r.ver('Precio pollo Guayzimi', n.precios.polloPara(Zona.guayzimi), 1.50);
  r.ver('Precio pollo fuera', n.precios.polloPara(Zona.fuera), 1.55);
  r.ver('Precio menudencia', n.precios.menudencia, 1.50);
  r.ver('Cliente guarda quién lo creó', lupe.creadoPor, adm.id);

  // ---------------------------------------- 2. Pollos vivos (Administradora)
  n.registrarMovimiento(
    adm.id,
    TipoMovimiento.ingresoVivo,
    120,
    proveedorId: prov.id,
    fecha: f,
  );
  n.registrarMovimiento(
    adm.id,
    TipoMovimiento.baja,
    4,
    detalle: 'asfixia',
    fecha: f,
  );
  r.ver('Vivos antes de cargar: 120 - 4', n.stockVivoActual, 116);
  final rend = n.rendimiento(desde: f, hasta: f);
  r.ver('Rendimiento: ingresados', rend.ingresados, 120);
  r.ver('Rendimiento: % bajas', rend.porcentajeBajas, 3.33);
  r.ver(
    'Rendimiento por proveedor',
    rend.ingresadosPorProveedor['Avícola El Valle'],
    120,
  );

  // ------------------------------------------------ 3. Pedidos (Distribuidor)
  final pLupe = n.crearPedido(
    dist.id,
    clienteId: lupe.id,
    pollos: 7,
    librasMenudencia: 2,
    origen: OrigenPedido.whatsapp,
    fecha: f,
  );
  final pRosa = n.crearPedido(
    dist.id,
    clienteId: rosa.id,
    pollos: 10,
    origen: OrigenPedido.whatsapp,
    fecha: f,
  );
  final pPedro = n.crearPedido(
    dist.id,
    clienteId: pedro.id,
    pollos: 5,
    fecha: f,
  );
  r.ver('Pollos asignados', n.asignadosDelDia(f), 22);
  r.ver('Precio de Rosa (fuera)', pRosa.precioPollo, 1.55);

  // ------------------------------------------------- 4. Carga (Cargador)
  n.registrarMovimiento(carg.id, TipoMovimiento.carga, 26, fecha: f);
  r.ver('Stock del día', n.stockDelDia(f), 26);
  r.ver('Sobran 26 - 22', n.diferenciaDelDia(f), 4);
  r.ver('Faenados = cargados', n.faenados(fecha: f), 26);
  r.ver('Vivos: 120 - 26 faenados - 4', n.stockVivoActual, 90);
  r.ver(
    'Rendimiento: faenados',
    n.rendimiento(desde: f, hasta: f).faenados,
    26,
  );

  // --------------------------------------------- 5. Reparto (Distribuidor)
  n.repartir(
    dist.id,
    pLupe,
    pollos: 7,
    librasPollo: 24,
    librasMenudencia: 2,
    repartidorId: rep1.id,
  );
  n.repartir(
    dist.id,
    pRosa,
    pollos: 10,
    librasPollo: 35,
    librasMenudencia: 0,
    repartidorId: rep2.id,
  );
  n.repartir(
    dist.id,
    pPedro,
    pollos: 5,
    librasPollo: 17.5,
    librasMenudencia: 0,
    repartidorId: rep1.id,
  );
  r.ver('Valor Lupe 24×1.50 + 2×1.50', pLupe.valor, 39.00);
  r.ver('Valor Rosa 35×1.55', pRosa.valor, 54.25);
  r.ver('Valor Pedro 17.5×1.50', pPedro.valor, 26.25);

  // Sobrantes: 1 a refrigeración y 2 publicados para venta.
  n.registrarSobrante(dist.id, 1, destinoFrio, fecha: f);
  n.registrarSobrante(dist.id, 2, destinoVenta, fecha: f);
  final s = n.sobrantesDe(f);
  r.ver('Sobrantes disponibles (26-1-22)', s.disponibles, 3);
  r.ver('Sobrantes publicados', s.publicados, 2);
  r.ver('Sobrantes refrigerados', s.refrigerados, 1);
  r.falla(
    'Publicar más sobrantes de los que hay',
    () => n.registrarSobrante(dist.id, 5, destinoVenta, fecha: f),
  );

  // ------------------------------------- 6. Entregas y cobros (Repartidores)
  n.marcarEntregado(rep1.id, pLupe);
  final aplicado = n.registrarPago(rep1.id, pLupe, 50, FormaPago.efectivo);
  r.ver('Lupe paga con 50: se aplica', aplicado, 39.00);
  r.ver('Vuelto a Lupe', vuelto(50, pLupe.valor), 11.00);
  r.ver('Lupe: estado', n.estadoDe(pLupe), EstadoCobro.pagado);

  n.marcarEntregado(rep1.id, pPedro);
  n.registrarPago(rep1.id, pPedro, 10, FormaPago.efectivo);
  r.ver('Pedro abona 10: saldo', n.saldoDe(pPedro), 16.25);
  r.ver('Pedro: estado', n.estadoDe(pPedro), EstadoCobro.abono);

  n.corregirPeso(rep2.id, pRosa, 34);
  r.ver('Rosa: peso corregido', pRosa.librasPollo, 34.0);
  r.ver('Rosa: peso original guardado', pRosa.librasOriginales, 35.0);
  r.ver('Rosa: valor 34×1.55', pRosa.valor, 52.70);
  n.marcarEntregado(rep2.id, pRosa);
  r.ver('Rosa: estado', n.estadoDe(pRosa), EstadoCobro.pendiente);
  r.falla(
    'Cambiar reparto de un pedido entregado',
    () => n.repartir(
      dist.id,
      pRosa,
      pollos: 1,
      librasPollo: 1,
      librasMenudencia: 0,
    ),
  );
  r.falla(
    'Corregir peso de un pedido con pagos',
    () => n.corregirPeso(rep1.id, pPedro, 10),
  );

  // Venta en ruta de 2 sobrantes a Ana.
  final pAna = n.crearPedido(
    rep1.id,
    clienteId: ana.id,
    pollos: 2,
    origen: OrigenPedido.ruta,
    repartidorId: rep1.id,
    fecha: f,
  );
  n.repartir(
    rep1.id,
    pAna,
    pollos: 2,
    librasPollo: 7,
    librasMenudencia: 0,
    repartidorId: rep1.id,
  );
  n.marcarEntregado(rep1.id, pAna);
  n.registrarPago(rep1.id, pAna, 10.50, FormaPago.transferencia);
  r.ver('Venta en ruta Ana 7×1.50', pAna.valor, 10.50);
  r.ver('Quedan sobrantes en el camión', n.sobrantesDe(f).disponibles, 1);

  // Vuelto pendiente: Ana paga una entrega con un billete grande y no hay
  // todo el vuelto; lo que falta queda a su favor para la próxima.
  final pAna2 = n.crearPedido(dist.id, clienteId: ana.id, pollos: 1, fecha: f);
  n.repartir(
    dist.id,
    pAna2,
    pollos: 1,
    librasPollo: 4,
    librasMenudencia: 0,
    repartidorId: rep1.id,
  );
  n.marcarEntregado(rep1.id, pAna2);
  n.registrarPago(
    rep1.id,
    pAna2,
    10,
    FormaPago.efectivo,
    vueltoPendiente: 1.50,
  );
  r.ver('Ana: vuelto de 4 que se dio 2.50', n.saldoAFavorDe(ana.id), 1.50);
  r.ver(
    'Vuelto pendiente en el resumen del repartidor',
    n.vueltosPendientes(repartidorId: rep1.id).length,
    1,
  );
  final pAna3 = n.crearPedido(dist.id, clienteId: ana.id, pollos: 1, fecha: f);
  n.repartir(
    dist.id,
    pAna3,
    pollos: 1,
    librasPollo: 4,
    librasMenudencia: 0,
    repartidorId: rep1.id,
  );
  r.ver(
    'Próxima entrega descuenta el saldo a favor',
    n.aplicarSaldoAFavor(rep1.id, pAna3),
    1.50,
  );
  n.registrarPago(rep1.id, pAna3, 4.50, FormaPago.efectivo);
  n.marcarEntregado(rep1.id, pAna3);
  r.ver('Ana ya no tiene saldo a favor', n.saldoAFavorDe(ana.id), 0.0);

  // --------------------------------------------------- 7. Cierre del día
  final v = n.ventas(desde: f, hasta: f);
  r.ver('Ventas: pedidos', v.pedidos, 6);
  r.ver('Ventas: pollos', v.pollos, 26);
  r.ver('Ventas: libras', v.libras, 90.5);
  r.ver('Ventas: valor', v.valor, 140.45);
  r.ver(
    'Cobrado efectivo (10 − 2.50 de vuelto + 4.50)',
    v.cobradoEfectivo,
    61.00,
  );
  r.ver('Pagado con saldo a favor', v.saldoFavorUsado, 1.50);
  r.ver('Cobrado transferencia', v.cobradoTransferencia, 10.50);
  r.ver('Pendiente por cobrar', v.pendiente, 68.95);
  r.ver(
    'Valor = cobrado + pendiente',
    redondear(v.cobrado + v.pendiente),
    v.valor,
  );
  final v1 = n.ventas(desde: f, hasta: f, repartidorId: rep1.id);
  r.ver('Repartidor 1: pedidos', v1.pedidos, 5);
  r.ver('Repartidor 1: cobrado', v1.cobrado, 71.50);
  final deud = n.deudores();
  r.ver(
    'Deudores en orden',
    deud.map((e) => e.key.nombre).join(', '),
    'Rosa, Pedro',
  );
  r.ver('Deuda de Rosa', n.deudaDe(rosa.id), 52.70);

  // Cobranza: quién no ha pagado, con días sin pagar.
  final cob = n.cobranza();
  r.ver(
    'Cobranza: clientes que deben',
    (cob.map((e) => e.key.nombre).toList()..sort()).join(', '),
    'Pedro, Rosa',
  );
  r.ver('Cobranza: entregado hoy = 0 días', n.diasSinPagar(pRosa), 0);
  r.ver(
    'Cobranza: a los 2 días',
    n.diasSinPagar(pRosa, ahora: DateTime.now().add(const Duration(days: 2))),
    2,
  );

  // ------------------------------------- 8. Cobro de deudas al día siguiente
  final aPedro = n.registrarPago(rep1.id, pPedro, 20, FormaPago.efectivo);
  r.ver('Pedro paga 20: solo se aplica su saldo', aPedro, 16.25);
  r.ver('Pedro: pagado', n.estadoDe(pPedro), EstadoCobro.pagado);
  n.registrarPago(rep2.id, pRosa, 30, FormaPago.efectivo);
  r.ver('Rosa abona 30: debe', n.deudaDe(rosa.id), 22.70);

  // ------------------------------------------- 9. Correcciones y limpieza
  n.corregirPedido(
    mant.id,
    pLupe,
    pollos: 7,
    librasPollo: 25,
    librasMenudencia: 2,
    precioPollo: 1.50,
    precioMenudencia: 1.50,
    motivo: 'balanza mal calibrada',
  );
  r.ver('Corrección de Mantenimiento: nuevo valor', pLupe.valor, 40.50);
  r.ver('Lupe queda debiendo la diferencia', n.deudaDe(lupe.id), 1.50);

  final pPrueba = n.crearPedido(
    dist.id,
    clienteId: pedro.id,
    pollos: 3,
    fecha: f,
  );
  final asignadosAntes = n.asignadosDelDia(f);
  n.anularPedido(d, pPrueba, 'pedido de prueba');
  r.ver('Anular: deja de contar', n.asignadosDelDia(f), asignadosAntes - 3);
  r.ver('Anular: no se borra', n.pedidos.contains(pPrueba), true);
  r.falla(
    'Repartir un pedido anulado',
    () => n.repartir(
      dist.id,
      pPrueba,
      pollos: 1,
      librasPollo: 1,
      librasMenudencia: 0,
    ),
  );

  r.falla(
    'Distribuidor elimina un cliente',
    () => n.eliminarCliente(dist.id, ana),
  );
  r.falla('Eliminar a Rosa, que debe', () => n.eliminarCliente(adm.id, rosa));
  n.eliminarCliente(adm.id, ana);
  r.ver(
    'Ana eliminada y conservada',
    ana.eliminado && n.clientes.contains(ana),
    true,
  );
  r.ver('Su pedido conserva el nombre', n.nombreCliente(pAna.clienteId), 'Ana');
  r.falla(
    'Pedido para cliente eliminado',
    () => n.crearPedido(dist.id, clienteId: ana.id, pollos: 1),
  );

  // ------------------------------------------------------- 10. Historial
  final textos = n.historial.map((c) => c.que).join('\n');
  for (final esperado in [
    'Usuario creado',
    'PIN cambiado',
    'Cliente creado',
    'Pedido #',
    'Reparto pedido',
    'Peso corregido',
    'entregado',
    'Pago',
    'Corrección de mantenimiento',
    'anulado',
    'Cliente eliminado',
  ]) {
    r.ver('Historial registra "$esperado"', textos.contains(esperado), true);
  }
  r.ver('El PIN nunca aparece en el historial', textos.contains('5005'), false);

  // ---------------------------------- 11. Guardar y volver a abrir (respaldo)
  final copia = Negocio.desdeJson(n.serializar());
  r.ver(
    'Respaldo idéntico al reabrir',
    jsonEncode(copia.documentos()),
    jsonEncode(n.documentos()),
  );

  // -------------------- 12. Dos equipos sin señal que luego se sincronizan
  final equipoB = Negocio.desdeJson(n.serializar());
  final pendA = Pendientes();
  final pendB = Pendientes();
  final antesA = n.documentos();
  final antesB = equipoB.documentos();
  // Planta (A): cambia el teléfono de Rosa. Repartidor 2 (B): cobra a Rosa.
  n.editarCliente(
    d,
    rosa,
    nombre: rosa.nombre,
    telefono: '0999',
    zona: rosa.zona,
    notas: rosa.notas,
    activo: true,
  );
  final rosaB = equipoB.pedido(pRosa.id)!;
  equipoB.registrarPago(rep2.id, rosaB, 22.70, FormaPago.efectivo);
  pendA.marcar(antesA, n.documentos());
  pendB.marcar(antesB, equipoB.documentos());
  // Cada equipo envía solo lo suyo; el otro lo recibe.
  void enviar(Negocio desde, Pendientes p, Negocio hacia) {
    for (final clave in List.of(p.campos.keys)) {
      final doc = desde.documento(clave)!;
      final partes = clave.split('/');
      final actual = hacia.documento(clave) ?? {};
      hacia.aplicarRemoto(
        partes[0],
        partes[1],
        _json({...actual, ...p.porEnviar(clave, doc)}),
      );
    }
  }

  enviar(n, pendA, equipoB);
  enviar(equipoB, pendB, n);
  r.ver(
    'Sincronizado: teléfono nuevo en el repartidor',
    equipoB.cliente(rosa.id)!.telefono,
    '0999',
  );
  r.ver('Sincronizado: cobro llega a la planta', n.deudaDe(rosa.id), 0.0);
  r.ver(
    'Los dos equipos quedan iguales',
    _ordenado(equipoB.documentos()),
    _ordenado(n.documentos()),
  );

  negocioSimulado = n;
  usuariosSimulados = {
    Rol.dueno: d,
    Rol.mantenimiento: mant.id,
    Rol.administradora: adm.id,
    Rol.cargador: carg.id,
    Rol.distribuidor: dist.id,
    Rol.repartidor: rep1.id,
  };
  return r;
}
