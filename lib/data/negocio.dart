// Reglas de negocio de la Planta Lupita. Dart puro: se prueba sin Flutter.

import 'dart:convert';

import '../core/calculos.dart';
import 'modelos.dart';

/// Resumen de ventas para un periodo.
class ResumenVentas {
  int pedidos = 0;
  int pollos = 0;
  double libras = 0;
  double valor = 0;
  double cobradoEfectivo = 0;
  double cobradoTransferencia = 0;
  double pendiente = 0;

  /// Saldo a favor de clientes usado para pagar pedidos (no es dinero nuevo).
  double saldoFavorUsado = 0;

  double get cobrado => redondear(cobradoEfectivo + cobradoTransferencia);
}

/// Rendimiento del faenamiento para un periodo.
class Rendimiento {
  int ingresados = 0;
  int faenados = 0;
  int bajas = 0;
  final Map<String, int> ingresadosPorProveedor = {};
  final Map<String, int> bajasPorMotivo = {};

  double get porcentajeBajas =>
      ingresados == 0 ? 0 : redondear(bajas * 100 / ingresados);
}

class Negocio {
  Negocio();

  final List<Usuario> usuarios = [];
  final List<Cliente> clientes = [];
  final List<Proveedor> proveedores = [];
  final List<Movimiento> movimientos = [];
  final List<Pedido> pedidos = [];
  final List<Pago> pagos = [];
  final List<Cambio> historial = [];
  Precios precios = Precios();
  Ajustes ajustes = Ajustes();
  int ultimoNumero = 0;

  /// Usuario "Dueño" que crea la app la primera vez (PIN 1234). Si al
  /// conectar el equipo la planta ya tiene dueño, este usuario semilla no
  /// se comparte.
  String? semillaId;

  /// Datos iniciales: un usuario dueño con PIN 1234 para empezar.
  factory Negocio.inicial() {
    final n = Negocio();
    final u = Usuario(
      id: nuevoId(),
      nombre: 'Dueño',
      rol: Rol.dueno,
      pin: '1234',
    );
    n.usuarios.add(u);
    n.semillaId = u.id;
    return n;
  }

  // ---------------------------------------------------------------- búsquedas

  Usuario? usuario(String? id) => _buscar(usuarios, id, (u) => u.id);
  Cliente? cliente(String? id) => _buscar(clientes, id, (c) => c.id);
  Proveedor? proveedor(String? id) => _buscar(proveedores, id, (p) => p.id);
  Pedido? pedido(String? id) => _buscar(pedidos, id, (p) => p.id);

  static T? _buscar<T>(List<T> lista, String? id, String Function(T) clave) {
    if (id == null) return null;
    for (final x in lista) {
      if (clave(x) == id) return x;
    }
    return null;
  }

  String nombreUsuario(String? id) => usuario(id)?.nombre ?? '—';
  String nombreCliente(String? id) => cliente(id)?.nombre ?? '—';

  List<Usuario> get repartidores =>
      usuarios.where((u) => u.activo && u.rol == Rol.repartidor).toList();

  /// PIN que se entrega a usuarios nuevos y que nunca se puede conservar.
  static const pinInicial = '1234';

  /// El usuario debe poner un PIN propio antes de usar la app.
  bool debeCambiarPin(Usuario u) => u.pin == pinInicial || u.debeCambiarPin;

  /// Valida un PIN nuevo elegido por la persona. Devuelve el error o null.
  String? errorPinNuevo(Usuario u, String nuevo) {
    if (!RegExp(r'^\d{4,6}$').hasMatch(nuevo)) {
      return 'El PIN debe tener de 4 a 6 números';
    }
    if (nuevo == pinInicial) return 'No puedes usar 1234';
    if (nuevo == u.pin) return 'Debe ser distinto del PIN anterior';
    return null;
  }

  /// La persona cambia su propio PIN (el valor no se guarda en el historial).
  void cambiarMiPin(Usuario u, String nuevo) {
    final error = errorPinNuevo(u, nuevo);
    if (error != null) throw ArgumentError(error);
    u
      ..pin = nuevo
      ..debeCambiarPin = false
      ..sellarCambio(u.id);
    _anotar(u.id, 'PIN cambiado por ${u.nombre}');
  }

  Usuario? login(String usuarioId, String pin) {
    final u = usuario(usuarioId);
    if (u == null || !u.activo || u.pin != pin) return null;
    return u;
  }

  // ---------------------------------------------------------------- historial

  void _anotar(String usuarioId, String que, [Object? antes, Object? despues]) {
    historial.add(
      Cambio(
        id: nuevoId(),
        usuarioId: usuarioId,
        que: que,
        antes: antes?.toString() ?? '',
        despues: despues?.toString() ?? '',
      ),
    );
  }

  // ---------------------------------------------------------- administración

  /// Hay al menos un perfil de Mantenimiento activo.
  bool get hayMantenimiento =>
      usuarios.any((u) => u.rol == Rol.mantenimiento && u.activo);

  /// Solo Mantenimiento crea, asigna o edita ese rol. Excepción controlada:
  /// mientras no exista ningún Mantenimiento activo, el dueño puede dar de
  /// alta el primero (instalación nueva o datos anteriores a este rol).
  bool puedeGestionarMantenimiento(String por) {
    final quien = usuario(por);
    if (quien == null || !quien.activo) return false;
    if (quien.rol == Rol.mantenimiento) return true;
    return quien.rol == Rol.dueno && !hayMantenimiento;
  }

  Usuario agregarUsuario(
    String por, {
    required String nombre,
    required Rol rol,
    required String pin,
    Zona? zona,
  }) {
    if (rol == Rol.mantenimiento && !puedeGestionarMantenimiento(por)) {
      throw StateError('Solo Mantenimiento puede crear ese perfil');
    }
    final u = Usuario(
      id: nuevoId(),
      nombre: nombre.trim(),
      rol: rol,
      pin: pin,
      zona: zona,
      // Un PIN puesto por otra persona es temporal.
      debeCambiarPin: true,
    );
    u.sellarAlta(por);
    usuarios.add(u);
    _anotar(por, 'Usuario creado: ${u.nombre} (${rol.nombre})');
    return u;
  }

  void editarUsuario(
    String por,
    Usuario u, {
    required String nombre,
    required Rol rol,
    required String pin,
    Zona? zona,
    required bool activo,
  }) {
    if ((u.rol == Rol.mantenimiento || rol == Rol.mantenimiento) &&
        u.id != por &&
        !puedeGestionarMantenimiento(por)) {
      throw StateError('Solo Mantenimiento puede editar ese perfil');
    }
    _anotar(
      por,
      'Usuario editado: ${u.nombre}',
      '${u.nombre}, ${u.rol.nombre}, zona ${u.zona?.nombre ?? '—'}, ${u.activo ? 'activo' : 'desactivado'}',
      '${nombre.trim()}, ${rol.nombre}, zona ${zona?.nombre ?? '—'}, ${activo ? 'activo' : 'desactivado'}${u.pin == pin ? '' : ', PIN cambiado'}',
    );
    u
      ..nombre = nombre.trim()
      ..rol = rol
      ..debeCambiarPin = u.pin != pin && u.id != por ? true : u.debeCambiarPin
      ..pin = pin
      ..zona = zona
      ..activo = activo
      ..sellarCambio(por);
  }

  Cliente agregarCliente(
    String por, {
    required String nombre,
    String telefono = '',
    Zona zona = Zona.guayzimi,
    String notas = '',
  }) {
    final c = Cliente(
      id: nuevoId(),
      nombre: nombre.trim(),
      telefono: telefono.trim(),
      zona: zona,
      notas: notas.trim(),
    );
    c.sellarAlta(por);
    clientes.add(c);
    _anotar(por, 'Cliente creado: ${c.nombre}');
    return c;
  }

  void editarCliente(
    String por,
    Cliente c, {
    required String nombre,
    required String telefono,
    required Zona zona,
    required String notas,
    required bool activo,
  }) {
    if (c.eliminado) throw StateError('El cliente está eliminado');
    String resumen(String n, String t, Zona z, String no, bool a) =>
        'nombre: $n, teléfono: $t, zona: ${z.nombre}, notas: $no, ${a ? 'activo' : 'desactivado'}';
    _anotar(
      por,
      'Cliente editado: ${c.nombre}',
      resumen(c.nombre, c.telefono, c.zona, c.notas, c.activo),
      resumen(nombre.trim(), telefono.trim(), zona, notas.trim(), activo),
    );
    c
      ..nombre = nombre.trim()
      ..telefono = telefono.trim()
      ..zona = zona
      ..notas = notas.trim()
      ..activo = activo
      ..sellarCambio(por);
  }

  Proveedor agregarProveedor(
    String por, {
    required String nombre,
    String telefono = '',
  }) {
    final p = Proveedor(
      id: nuevoId(),
      nombre: nombre.trim(),
      telefono: telefono.trim(),
    );
    p.sellarAlta(por);
    proveedores.add(p);
    _anotar(por, 'Proveedor creado: ${p.nombre}');
    return p;
  }

  void editarProveedor(
    String por,
    Proveedor p, {
    required String nombre,
    required String telefono,
  }) {
    _anotar(
      por,
      'Proveedor editado: ${p.nombre}',
      '${p.nombre}, ${p.telefono}',
      '${nombre.trim()}, ${telefono.trim()}',
    );
    p
      ..nombre = nombre.trim()
      ..telefono = telefono.trim()
      ..sellarCambio(por);
  }

  /// Importa una lista pegada: una línea por registro,
  /// "nombre; teléfono; zona" (zona: guayzimi o fuera). Devuelve cuántos agregó.
  /// Solo la Dueña, la Administradora y Mantenimiento eliminan clientes.
  bool puedeEliminarClientes(String por) {
    final u = usuario(por);
    return u != null &&
        u.activo &&
        (u.rol == Rol.dueno ||
            u.rol == Rol.administradora ||
            u.rol == Rol.mantenimiento);
  }

  /// Motivo por el que no se puede eliminar, o null si se puede.
  String? errorEliminarCliente(Cliente c) {
    if (c.eliminado) return 'El cliente ya está eliminado';
    final deuda = deudaDe(c.id);
    if (deuda > 0) {
      return '${c.nombre} debe ${deuda.toStringAsFixed(2)} dólares; '
          'cóbralo antes de eliminarlo';
    }
    if (vigentes.any((p) => p.clienteId == c.id && !p.entregado)) {
      return '${c.nombre} tiene pedidos sin entregar; entrégalos o anúlalos antes';
    }
    return null;
  }

  /// Elimina un cliente de las listas. No se borra: queda en el historial y
  /// sus pedidos anteriores siguen mostrando su nombre.
  void eliminarCliente(String por, Cliente c) {
    if (!puedeEliminarClientes(por)) {
      throw StateError(
        'Solo la Dueña o la Administradora pueden eliminar clientes',
      );
    }
    final error = errorEliminarCliente(c);
    if (error != null) throw StateError(error);
    _anotar(
      por,
      'Cliente eliminado: ${c.nombre}',
      '${c.nombre}, ${c.telefono}, ${c.zona.nombre}',
      'eliminado',
    );
    c
      ..eliminado = true
      ..activo = false
      ..sellarCambio(por);
  }

  int importarClientes(String por, String texto) {
    var n = 0;
    for (final linea in texto.split('\n')) {
      final partes = linea
          .split(RegExp('[;,\t]'))
          .map((s) => s.trim())
          .toList();
      if (partes.isEmpty || partes[0].isEmpty) continue;
      final zonaTxt = partes.length > 2 ? partes[2].toLowerCase() : '';
      final zona = zonaTxt.startsWith('f') ? Zona.fuera : Zona.guayzimi;
      final existe = clientes.any(
        (c) =>
            !c.eliminado && c.nombre.toLowerCase() == partes[0].toLowerCase(),
      );
      if (existe) continue;
      agregarCliente(
        por,
        nombre: partes[0],
        telefono: partes.length > 1 ? partes[1] : '',
        zona: zona,
      );
      n++;
    }
    return n;
  }

  int importarProveedores(String por, String texto) {
    var n = 0;
    for (final linea in texto.split('\n')) {
      final partes = linea
          .split(RegExp('[;,\t]'))
          .map((s) => s.trim())
          .toList();
      if (partes.isEmpty || partes[0].isEmpty) continue;
      final existe = proveedores.any(
        (p) => p.nombre.toLowerCase() == partes[0].toLowerCase(),
      );
      if (existe) continue;
      agregarProveedor(
        por,
        nombre: partes[0],
        telefono: partes.length > 1 ? partes[1] : '',
      );
      n++;
    }
    return n;
  }

  void cambiarPrecios(
    String por, {
    required double polloGuayzimi,
    required double polloFuera,
    required double menudencia,
  }) {
    _anotar(
      por,
      'Precios por libra',
      'Guayzimi ${precios.polloGuayzimi}, fuera ${precios.polloFuera}, menudencia ${precios.menudencia}',
      'Guayzimi $polloGuayzimi, fuera $polloFuera, menudencia $menudencia',
    );
    precios = Precios(
      polloGuayzimi: polloGuayzimi,
      polloFuera: polloFuera,
      menudencia: menudencia,
    );
  }

  void guardarAjustes(String por, Ajustes nuevos) {
    String resumen(Ajustes a) {
      final activos = camposEtiqueta.entries
          .where((e) => a.campo(e.key))
          .map((e) => e.value)
          .join(', ');
      return 'planta: ${a.nombrePlanta}; impresora: '
          '${a.impresoraModelo.isEmpty ? '—' : a.impresoraModelo}; etiqueta: $activos';
    }

    _anotar(por, 'Ajustes', resumen(ajustes), resumen(nuevos));
    ajustes = nuevos;
  }

  // ------------------------------------------------------------- movimientos

  Movimiento registrarMovimiento(
    String por,
    TipoMovimiento tipo,
    int cantidad, {
    String? fecha,
    String? proveedorId,
    String detalle = '',
  }) {
    if (cantidad <= 0) {
      throw ArgumentError('La cantidad debe ser mayor que cero');
    }
    final m = Movimiento(
      id: nuevoId(),
      tipo: tipo,
      fecha: fecha ?? hoy(),
      cantidad: cantidad,
      usuarioId: por,
      proveedorId: proveedorId,
      detalle: detalle,
    );
    movimientos.add(m);
    _anotar(
      por,
      'Registro ${tipo.name}: $cantidad pollos ${detalle.isEmpty ? '' : '($detalle)'}'
          .trim(),
    );
    return m;
  }

  int totalMovimientos(
    TipoMovimiento tipo, {
    String? fecha,
    String? desde,
    String? hasta,
  }) {
    var t = 0;
    for (final m in movimientos) {
      if (m.tipo != tipo) continue;
      if (fecha != null && m.fecha != fecha) continue;
      if (desde != null && m.fecha.compareTo(desde) < 0) continue;
      if (hasta != null && m.fecha.compareTo(hasta) > 0) continue;
      t += m.cantidad;
    }
    return t;
  }

  /// Pollos faenados: son los mismos que el cargador sube al camión (se
  /// pelan y se cargan). Así Administradora, Cargador y Distribuidor ven
  /// siempre el mismo número, sin registrarlo dos veces.
  int faenados({String? fecha, String? hasta}) =>
      totalMovimientos(TipoMovimiento.carga, fecha: fecha, hasta: hasta);

  /// Pollos vivos que quedan en el camal (todo el historial).
  int get stockVivoActual => stockVivo(
    ingresados: totalMovimientos(TipoMovimiento.ingresoVivo),
    faenados: faenados(),
    bajas: totalMovimientos(TipoMovimiento.baja),
  );

  /// Pollos vivos que quedaban en el camal al terminar el día [fecha].
  int stockVivoAl(String fecha) => stockVivo(
    ingresados: totalMovimientos(TipoMovimiento.ingresoVivo, hasta: fecha),
    faenados: faenados(hasta: fecha),
    bajas: totalMovimientos(TipoMovimiento.baja, hasta: fecha),
  );

  /// Stock del día = pollos cargados al camión ese día.
  int stockDelDia(String fecha) =>
      totalMovimientos(TipoMovimiento.carga, fecha: fecha);

  int asignadosDelDia(String fecha) =>
      pedidosDe(fecha).fold(0, (s, p) => s + p.pollos);

  /// Positivo = sobrantes; negativo = faltantes.
  /// Los refrigerados salen del camión, así que se descuentan del stock.
  int diferenciaDelDia(String fecha) => diferenciaReparto(
    stock: stockDelDia(fecha) - sobrantesRegistrados(fecha, destinoFrio),
    asignados: asignadosDelDia(fecha),
  );

  // ----------------------------------------------------------------- pedidos

  /// Pedidos que cuentan (los anulados se conservan pero no cuentan).
  Iterable<Pedido> get vigentes => pedidos.where((p) => !p.anulado);

  /// Número para mostrar. Si dos equipos sin conexión crearon pedidos con
  /// el mismo número, el primero (por hora de creación) queda "20" y el
  /// siguiente "20-2": así nunca se confunden, sin cambiar lo guardado.
  String numeroDe(Pedido p) {
    final iguales = pedidos.where((x) => x.numero == p.numero).toList();
    if (iguales.length < 2) return '${p.numero}';
    final inicio = DateTime.fromMillisecondsSinceEpoch(0);
    iguales.sort((a, b) {
      final c = (a.creado ?? inicio).compareTo(b.creado ?? inicio);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    final i = iguales.indexWhere((x) => x.id == p.id);
    return i <= 0 ? '${p.numero}' : '${p.numero}-${i + 1}';
  }

  List<Pedido> pedidosDe(String fecha) =>
      vigentes.where((p) => p.fecha == fecha).toList()
        ..sort((a, b) => a.numero.compareTo(b.numero));

  /// Pedidos de días anteriores a [hoy] que no se entregaron ni se
  /// anularon: plata que se puede olvidar si nadie los cierra.
  List<Pedido> pedidosSinCerrar(String hoy) =>
      vigentes.where((p) => !p.entregado && p.fecha.compareTo(hoy) < 0).toList()
        ..sort((a, b) {
          final f = a.fecha.compareTo(b.fecha);
          return f != 0 ? f : a.numero.compareTo(b.numero);
        });

  /// Un cliente (no eliminado) con nombre igual o muy parecido a [nombre],
  /// para avisar antes de crear uno repetido ("ARMENDI" y "armendi
  /// conguimi"). [excepto] es el id del cliente que se está editando.
  Cliente? clienteParecido(String nombre, {String? excepto}) {
    String limpio(String t) {
      const de = 'áéíóúüñ';
      const a = 'aeiouun';
      final b = StringBuffer();
      for (final ch in t.toLowerCase().split('')) {
        final i = de.indexOf(ch);
        final c = i < 0 ? ch : a[i];
        if (RegExp(r'[a-z0-9 ]').hasMatch(c)) b.write(c);
      }
      return b.toString().replaceAll(RegExp(r' +'), ' ').trim();
    }

    // Se ignoran títulos como "doña" o "don".
    String base(String t) =>
        limpio(t).replaceAll(RegExp(r'^(dona|don|sra|sr|senora|senor) '), '');
    final buscado = base(nombre);
    if (buscado.length < 3) return null;
    for (final c in clientes) {
      if (c.eliminado || c.id == excepto) continue;
      final otro = base(c.nombre);
      if (otro.isEmpty) continue;
      if (otro == buscado) return c;
      final corto = otro.length < buscado.length ? otro : buscado;
      final largo = otro.length < buscado.length ? buscado : otro;
      // "armendi" dentro de "armendi conguimi" (palabra completa).
      if (corto.length >= 4 &&
          RegExp('(^| )${RegExp.escape(corto)}( |\$)').hasMatch(largo)) {
        return c;
      }
    }
    return null;
  }

  void _noAnulado(Pedido p) {
    if (p.anulado) throw StateError('El pedido #${p.numero} está anulado');
  }

  /// Motivo por el que no se puede anular, o null si se puede.
  String? errorAnular(Pedido p) {
    if (p.anulado) return 'El pedido ya está anulado';
    if (pagos.any((x) => x.pedidoId == p.id)) {
      return 'El pedido tiene cobros registrados; devuelve el dinero antes de anularlo';
    }
    return null;
  }

  /// Anula un pedido (no se borra). Deja de contar en stock, reparto,
  /// deudas y reportes, y queda en el historial con su motivo.
  void anularPedido(String por, Pedido p, String motivo) {
    final error = errorAnular(p);
    if (error != null) throw StateError(error);
    final m = motivo.trim();
    if (m.isEmpty) throw ArgumentError('Falta el motivo');
    _anotar(
      por,
      'Pedido #${p.numero} anulado (${nombreCliente(p.clienteId)}): $m',
      '${p.pollos} pollos, ${p.librasPollo} lb, menudencia ${p.librasMenudencia} lb, \$${p.valor.toStringAsFixed(2)}',
      'anulado',
    );
    p
      ..anulado = true
      ..motivoAnulacion = m
      ..sellarCambio(por);
  }

  Pedido crearPedido(
    String por, {
    required String clienteId,
    required int pollos,
    OrigenPedido origen = OrigenPedido.manual,
    double librasPollo = 0,
    double librasMenudencia = 0,
    String? repartidorId,
    String? fecha,
    String notas = '',
  }) {
    final c = cliente(clienteId);
    if (c == null) throw ArgumentError('Cliente no encontrado');
    if (c.eliminado) throw StateError('${c.nombre} fue eliminado');
    ultimoNumero++;
    final p = Pedido(
      id: nuevoId(),
      numero: ultimoNumero,
      fecha: fecha ?? hoy(),
      clienteId: clienteId,
      origen: origen,
      pollos: pollos,
      librasPollo: redondear(librasPollo),
      librasMenudencia: redondear(librasMenudencia),
      precioPollo: precios.polloPara(c.zona),
      precioMenudencia: precios.menudencia,
      repartidorId: repartidorId,
      notas: notas,
    );
    p.sellarAlta(por);
    pedidos.add(p);
    _anotar(
      por,
      'Pedido #${p.numero} creado para ${c.nombre}: $pollos pollos (${origen.nombre})',
    );
    return p;
  }

  /// El distribuidor reparte: cantidad, peso de la balanza, menudencia y repartidor.
  /// El precio se toma de la zona del cliente al momento de repartir.
  void repartir(
    String por,
    Pedido p, {
    required int pollos,
    required double librasPollo,
    required double librasMenudencia,
    String? repartidorId,
  }) {
    _noAnulado(p);
    if (p.entregado) {
      throw StateError('No se cambia el reparto de un pedido entregado');
    }
    final c = cliente(p.clienteId);
    String resumen() =>
        '${p.pollos} pollos, ${p.librasPollo} lb a \$${p.precioPollo}/lb, '
        'menudencia ${p.librasMenudencia} lb a \$${p.precioMenudencia}/lb, '
        'valor \$${p.valor}, repartidor ${nombreUsuario(p.repartidorId)}';
    final antes = resumen();
    p
      ..pollos = pollos
      ..librasPollo = redondear(librasPollo)
      ..librasMenudencia = redondear(librasMenudencia)
      ..repartidorId = repartidorId;
    if (c != null && !p.entregado) {
      p.precioPollo = precios.polloPara(c.zona);
      p.precioMenudencia = precios.menudencia;
    }
    p.sellarCambio(por);
    _anotar(por, 'Reparto pedido #${p.numero}', antes, resumen());
  }

  /// Corrección de mantenimiento de un pedido (incluso ya entregado).
  /// Queda en el historial con todos los valores anteriores y nuevos.
  void corregirPedido(
    String por,
    Pedido p, {
    required int pollos,
    required double librasPollo,
    required double librasMenudencia,
    required double precioPollo,
    required double precioMenudencia,
    required String motivo,
  }) {
    _noAnulado(p);
    String resumen() =>
        '${p.pollos} pollos, ${p.librasPollo} lb a \$${p.precioPollo}/lb, '
        'menudencia ${p.librasMenudencia} lb a \$${p.precioMenudencia}/lb, '
        'valor \$${p.valor}';
    final antes = resumen();
    p
      ..pollos = pollos
      ..librasPollo = redondear(librasPollo)
      ..librasMenudencia = redondear(librasMenudencia)
      ..precioPollo = precioPollo
      ..precioMenudencia = precioMenudencia
      ..sellarCambio(por);
    _anotar(
      por,
      'Corrección de mantenimiento pedido #${p.numero}: $motivo',
      antes,
      resumen(),
    );
  }

  /// El repartidor corrige el peso en la entrega: se guarda el peso original.
  void corregirPeso(String por, Pedido p, double nuevasLibras) {
    _noAnulado(p);
    if (p.entregado || pagadoDe(p) > 0) {
      throw StateError(
        'No se corrige el peso de un pedido entregado o con pagos',
      );
    }
    p.librasOriginales ??= p.librasPollo;
    _anotar(
      por,
      'Peso corregido pedido #${p.numero}',
      '${p.librasPollo} lb, valor \$${p.valor}',
      '${redondear(nuevasLibras)} lb, valor \$${valorPedido(librasPollo: redondear(nuevasLibras), librasMenudencia: p.librasMenudencia, precioPollo: p.precioPollo, precioMenudencia: p.precioMenudencia)}',
    );
    p
      ..librasPollo = redondear(nuevasLibras)
      ..sellarCambio(por);
  }

  List<Pago> pagosDe(Pedido p) =>
      pagos.where((x) => x.pedidoId == p.id).toList();

  /// Lo pagado en un pedido: dinero (efectivo, transferencia, devoluciones)
  /// más el saldo a favor que de verdad le alcanzó (ver [_validoDe]).
  double pagadoDe(Pedido p) => _pagado(p, const {});

  double _pagado(Pedido p, Set<String> visitados) {
    if (visitados.contains(p.id)) return 0;
    final v = {...visitados, p.id};
    var t = 0.0;
    for (final x in pagos) {
      if (x.pedidoId != p.id) continue;
      t += x.forma == FormaPago.saldoFavor ? _validoDe(x, v) : x.monto;
    }
    return redondear(t);
  }

  double _valorEfectivo(Pedido p) => p.anulado ? 0 : p.valor;

  /// Usos del saldo a favor que salió de [origen], en orden.
  List<Pago> _consumosDe(Pedido origen) =>
      pagos
          .where(
            (x) =>
                x.forma == FormaPago.saldoFavor &&
                x.origenId == origen.id &&
                x.monto > 0,
          )
          .toList()
        ..sort((a, b) {
          final c = a.creado.compareTo(b.creado);
          return c != 0 ? c : a.id.compareTo(b.id);
        });

  /// Cuánto de un pago con saldo a favor vale de verdad. Si dos equipos sin
  /// conexión usaron el mismo saldo, al sincronizar el primero (por hora)
  /// vale completo y el siguiente solo hasta donde alcanzaba: lo que no
  /// alcanzó queda como deuda en ESE pedido, nunca en el pedido de origen.
  double _validoDe(Pago x, Set<String> visitados) {
    final origen = x.origenId == null ? null : pedido(x.origenId!);
    if (origen == null) return 0;
    return _repartoDe(origen, visitados)[x.id] ?? 0;
  }

  /// Reparte, en una sola pasada y en orden, el saldo a favor de [origen]
  /// entre sus usos: cada uno vale hasta donde todavía alcanzaba.
  Map<String, double> _repartoDe(Pedido origen, Set<String> visitados) {
    var disponible = _pagado(origen, visitados) - _valorEfectivo(origen);
    final r = <String, double>{};
    for (final c in _consumosDe(origen)) {
      final v = c.monto < disponible ? c.monto : disponible;
      final valido = v > 0 ? redondear(v) : 0.0;
      r[c.id] = valido;
      disponible -= valido;
    }
    return r;
  }

  double _consumidoDe(Pedido p) =>
      redondear(_repartoDe(p, const {}).values.fold(0.0, (s, v) => s + v));

  double saldoDe(Pedido p) {
    // Un anulado no se cobra, salvo que se le haya devuelto al cliente más
    // de lo que pagó (por ejemplo, dos devoluciones sin conexión): eso sí
    // lo debe.
    if (p.anulado) {
      final pagado = pagadoDe(p);
      return pagado < 0 ? redondear(-pagado) : 0;
    }
    final s = redondear(p.valor - pagadoDe(p));
    return s < 0 ? 0 : s;
  }

  /// Dinero cobrado de más en un pedido (por ejemplo, dos repartidores
  /// cobraron lo mismo sin conexión). Nunca se oculta: se muestra para que
  /// el dueño lo devuelva o lo aplique a otra deuda.
  ///
  /// En un pedido anulado todo lo cobrado se devuelve (puede pasar si se
  /// cobró sin conexión mientras otro equipo lo anulaba).
  double excedenteDe(Pedido p) {
    // También en pedidos que quedaron en $0 (por ejemplo, corregidos):
    // si tenían cobros, ese dinero es del cliente.
    final e = redondear(pagadoDe(p) - _valorEfectivo(p) - _consumidoDe(p));
    return e > 0 ? e : 0;
  }

  /// Pedidos con cobros de más.
  List<Pedido> pedidosConExcedente() =>
      pedidos.where((p) => excedenteDe(p) > 0).toList()
        ..sort((a, b) => a.fecha.compareTo(b.fecha));

  /// Registra que se le dio al cliente, en efectivo, lo que tenía a favor
  /// (pago de ajuste negativo; los cobros originales se conservan). Cada
  /// devolución es un registro propio: si dos repartidores la entregan sin
  /// conexión, al sincronizar quedan las dos y el pedido muestra que el
  /// cliente recibió de más, para que se arregle con él.
  ///
  /// [monto] es lo que el repartidor confirmó haber entregado; se registra
  /// tal cual aunque mientras tanto otro equipo haya usado parte de ese
  /// saldo (si fue de más, el pedido mostrará la diferencia como deuda).
  void devolverExcedente(
    String por,
    Pedido p,
    FormaPago forma, {
    double? monto,
  }) {
    final e = monto == null ? excedenteDe(p) : redondear(monto);
    if (e <= 0) return;
    pagos.add(
      Pago(
        id: nuevoId(),
        pedidoId: p.id,
        monto: -e,
        forma: forma,
        usuarioId: por,
        fecha: hoy(),
      ),
    );
    _anotar(
      por,
      'Devolución de cobro de más, pedido #${p.numero}',
      'excedente $e',
      'devuelto',
    );
    p.sellarCambio(por);
  }

  EstadoCobro estadoDe(Pedido p) {
    if (p.valor <= 0) return EstadoCobro.sinValor;
    if (saldoDe(p) == 0) return EstadoCobro.pagado;
    if (pagadoDe(p) > 0) return EstadoCobro.abono;
    return EstadoCobro.pendiente;
  }

  /// Registra un cobro y devuelve lo aplicado. Se aplica hasta el saldo del pedido; si el cliente
  /// entregó de más y no se le pudo dar todo el vuelto, [vueltoPendiente]
  /// queda guardado como saldo a favor del cliente (se descuenta en su
  /// próxima entrega o se le da después en efectivo).
  double registrarPago(
    String por,
    Pedido p,
    double monto,
    FormaPago forma, {
    double vueltoPendiente = 0,
  }) {
    // Un anulado solo se cobra si el cliente recibió de más al devolverle.
    if (!(p.anulado && saldoDe(p) > 0)) _noAnulado(p);
    if (forma == FormaPago.saldoFavor) {
      throw ArgumentError('El saldo a favor se aplica con aplicarSaldoAFavor');
    }
    final saldo = saldoDe(p);
    final aplicado = redondear(monto > saldo ? saldo : monto);
    // Con transferencia no hay vuelto en efectivo: todo lo transferido de
    // más queda a favor del cliente (en cualquier cobro).
    final pendiente = forma == FormaPago.transferencia
        ? redondear(monto - aplicado)
        : redondear(vueltoPendiente);
    if (pendiente < 0 || pendiente > redondear(monto - aplicado)) {
      throw ArgumentError(
        'El vuelto pendiente no puede ser mayor que el vuelto',
      );
    }
    // Sin saldo y sin nada de más que guardar: no hay cobro que registrar.
    if (aplicado <= 0 && pendiente <= 0) return 0;
    pagos.add(
      Pago(
        id: nuevoId(),
        pedidoId: p.id,
        monto: redondear(aplicado + pendiente),
        forma: forma,
        usuarioId: por,
        fecha: hoy(),
      ),
    );
    _anotar(
      por,
      'Pago ${forma.nombre} pedido #${p.numero} de ${nombreCliente(p.clienteId)}'
          '${pendiente > 0 ? ' · vuelto pendiente ${pendiente.toStringAsFixed(2)} a favor del cliente' : ''}',
      'saldo $saldo',
      'saldo ${saldoTrasPago(saldo, aplicado)}',
    );
    p.sellarCambio(por);
    return aplicado;
  }

  /// Lo que el cliente tiene a favor: vueltos que no se le dieron y cobros
  /// de más, en cualquiera de sus pedidos.
  double saldoAFavorDe(String clienteId) => redondear(
    pedidos
        .where((p) => p.clienteId == clienteId)
        .fold(0.0, (s, p) => s + excedenteDe(p)),
  );

  /// Vueltos pendientes y cobros de más por devolver, opcionalmente de un
  /// repartidor (el que entregó o cobró ese pedido).
  List<Pedido> vueltosPendientes({String? repartidorId}) =>
      pedidosConExcedente()
          .where(
            (p) =>
                repartidorId == null ||
                p.repartidorId == repartidorId ||
                p.entregadoPor == repartidorId ||
                pagosDe(p).any((x) => x.usuarioId == repartidorId),
          )
          .toList();

  /// true si [p] recibió saldo a favor que salió (directa o
  /// indirectamente) de [origenId]: usarlo para pagar a [origenId] haría
  /// un círculo y el dinero se contaría mal.
  bool _recibioDe(Pedido p, String origenId, Set<String> visitados) {
    if (!visitados.add(p.id)) return false;
    for (final x in pagos) {
      if (x.pedidoId != p.id ||
          x.forma != FormaPago.saldoFavor ||
          x.origenId == null) {
        continue;
      }
      if (x.origenId == origenId) return true;
      final o = pedido(x.origenId!);
      if (o != null && _recibioDe(o, origenId, visitados)) return true;
    }
    return false;
  }

  /// Pedidos del cliente cuyo saldo a favor sí se puede usar para pagar
  /// [destino] (sin círculos), del más antiguo al más nuevo.
  List<Pedido> _origenesPara(Pedido destino) =>
      pedidos
          .where(
            (p) =>
                p.clienteId == destino.clienteId &&
                p.id != destino.id &&
                !_recibioDe(p, destino.id, {}) &&
                excedenteDe(p) > 0,
          )
          .toList()
        ..sort((a, b) {
          final f = a.fecha.compareTo(b.fecha);
          return f != 0 ? f : a.numero.compareTo(b.numero);
        });

  /// Cuánto saldo a favor del cliente se descontaría de [destino] ahora
  /// (lo mismo que haría [aplicarSaldoAFavor]).
  double saldoAFavorPara(Pedido destino) {
    final disponible = redondear(
      _origenesPara(destino).fold(0.0, (t, p) => t + excedenteDe(p)),
    );
    final saldo = saldoDe(destino);
    return disponible < saldo ? disponible : saldo;
  }

  /// Usa el saldo a favor del cliente para pagar [destino], empezando por el
  /// más antiguo. Devuelve cuánto se descontó.
  double aplicarSaldoAFavor(String por, Pedido destino) {
    _noAnulado(destino);
    var falta = saldoDe(destino);
    if (falta <= 0) return 0;
    final origenes = _origenesPara(destino);
    var total = 0.0;
    for (final o in origenes) {
      if (falta <= 0) break;
      final e = excedenteDe(o);
      final t = redondear(e < falta ? e : falta);
      if (t <= 0) continue;
      // Un solo registro en el pedido que se paga, con el pedido de origen:
      // así, si otro equipo usó el mismo saldo sin conexión, al sincronizar
      // no se gasta dos veces (ver _validoDe).
      pagos.add(
        Pago(
          id: nuevoId(),
          pedidoId: destino.id,
          monto: t,
          forma: FormaPago.saldoFavor,
          usuarioId: por,
          fecha: hoy(),
          origenId: o.id,
        ),
      );
      destino.sellarCambio(por);
      o.sellarCambio(por);
      _anotar(
        por,
        'Saldo a favor de ${nombreCliente(destino.clienteId)} usado: '
        '${t.toStringAsFixed(2)} del pedido #${o.numero} al #${destino.numero}',
      );
      falta = redondear(falta - t);
      total = redondear(total + t);
    }
    return total;
  }

  void marcarEntregado(String por, Pedido p) {
    _noAnulado(p);
    if (p.entregado) return;
    p
      ..entregado = true
      ..entregadoPor = por
      ..entregadoEn = DateTime.now()
      ..sellarCambio(por);
    _anotar(
      por,
      'Pedido #${p.numero} entregado a ${nombreCliente(p.clienteId)}',
    );
  }

  /// Deudas de un cliente: pedidos ya entregados con saldo, del más antiguo al más nuevo.
  List<Pedido> pendientesDe(String clienteId, {String? excepto}) =>
      pedidos
          .where(
            (p) =>
                p.clienteId == clienteId &&
                p.id != excepto &&
                (p.entregado || p.anulado) &&
                saldoDe(p) > 0,
          )
          .toList()
        ..sort((a, b) {
          final f = a.fecha.compareTo(b.fecha);
          return f != 0 ? f : a.numero.compareTo(b.numero);
        });

  double deudaDe(String clienteId) =>
      redondear(pendientesDe(clienteId).fold(0.0, (s, p) => s + saldoDe(p)));

  /// Días desde que se entregó el pedido (o desde su fecha) hasta hoy.
  int diasSinPagar(Pedido p, {DateTime? ahora}) {
    final desde = DateTime.parse(
      p.entregadoEn == null ? p.fecha : fechaDe(p.entregadoEn!),
    );
    final h = DateTime.parse(fechaDe(ahora ?? DateTime.now()));
    final d = h.difference(desde).inDays;
    return d < 0 ? 0 : d;
  }

  /// Entregas sin pagar (o con abono) de todos los clientes, agrupadas por
  /// cliente; primero quien lleva más días sin pagar.
  List<MapEntry<Cliente, List<Pedido>>> cobranza() {
    final porCliente = <String, List<Pedido>>{};
    for (final p in pedidos) {
      if ((p.entregado || p.anulado) && saldoDe(p) > 0) {
        porCliente.putIfAbsent(p.clienteId, () => []).add(p);
      }
    }
    final l = <MapEntry<Cliente, List<Pedido>>>[];
    for (final e in porCliente.entries) {
      final c = cliente(e.key);
      if (c == null) continue;
      e.value.sort((a, b) => diasSinPagar(b).compareTo(diasSinPagar(a)));
      l.add(MapEntry(c, e.value));
    }
    l.sort(
      (a, b) =>
          diasSinPagar(b.value.first).compareTo(diasSinPagar(a.value.first)),
    );
    return l;
  }

  /// Clientes con deuda, de mayor a menor.
  List<MapEntry<Cliente, double>> deudores() {
    final l = <MapEntry<Cliente, double>>[];
    for (final c in clientes) {
      final d = deudaDe(c.id);
      if (d > 0) l.add(MapEntry(c, d));
    }
    l.sort((a, b) => b.value.compareTo(a.value));
    return l;
  }

  // ---------------------------------------------------------------- reportes

  ResumenVentas ventas({
    required String desde,
    required String hasta,
    String? repartidorId,
  }) {
    final r = ResumenVentas();
    for (final p in vigentes) {
      if (p.fecha.compareTo(desde) < 0 || p.fecha.compareTo(hasta) > 0) {
        continue;
      }
      if (repartidorId != null && p.repartidorId != repartidorId) continue;
      r.pedidos++;
      r.pollos += p.pollos;
      r.libras += p.librasPollo;
      r.valor += p.valor;
      r.pendiente += saldoDe(p);
    }
    for (final x in pagos) {
      if (x.fecha.compareTo(desde) < 0 || x.fecha.compareTo(hasta) > 0) {
        continue;
      }
      if (repartidorId != null && x.usuarioId != repartidorId) continue;
      switch (x.forma) {
        case FormaPago.efectivo:
          r.cobradoEfectivo += x.monto;
        case FormaPago.transferencia:
          r.cobradoTransferencia += x.monto;
        case FormaPago.saldoFavor:
          r.saldoFavorUsado += _validoDe(x, const {});
      }
    }
    r
      ..libras = redondear(r.libras)
      ..valor = redondear(r.valor)
      ..pendiente = redondear(r.pendiente)
      ..cobradoEfectivo = redondear(r.cobradoEfectivo)
      ..cobradoTransferencia = redondear(r.cobradoTransferencia)
      ..saldoFavorUsado = redondear(r.saldoFavorUsado);
    return r;
  }

  Rendimiento rendimiento({required String desde, required String hasta}) {
    final r = Rendimiento();
    for (final m in movimientos) {
      if (m.fecha.compareTo(desde) < 0 || m.fecha.compareTo(hasta) > 0) {
        continue;
      }
      switch (m.tipo) {
        case TipoMovimiento.ingresoVivo:
          r.ingresados += m.cantidad;
          final prov = proveedor(m.proveedorId)?.nombre ?? 'Sin proveedor';
          r.ingresadosPorProveedor[prov] =
              (r.ingresadosPorProveedor[prov] ?? 0) + m.cantidad;
        case TipoMovimiento.carga:
          // Lo cargado al camión es lo faenado.
          r.faenados += m.cantidad;
        case TipoMovimiento.baja:
          r.bajas += m.cantidad;
          final motivo = m.detalle.isEmpty ? 'Sin motivo' : m.detalle;
          r.bajasPorMotivo[motivo] =
              (r.bajasPorMotivo[motivo] ?? 0) + m.cantidad;
        // Registros viejos de faenamiento aparte ya no cuentan: se contarían
        // dos veces con la carga.
        case TipoMovimiento.faenamiento:
        case TipoMovimiento.sobrante:
          break;
      }
    }
    return r;
  }

  /// Sobrantes del día: cuántos siguen en el camión, cuántos se publicaron
  /// para venta y cuántos quedan sin destino. Los refrigerados salen del
  /// stock del día y ya no se pueden vender en ruta.
  ({int disponibles, int publicados, int sinDestino, int refrigerados})
  sobrantesDe(String fecha) {
    final frio = sobrantesRegistrados(fecha, destinoFrio);
    final dif = diferenciaDelDia(fecha);
    final disponibles = dif < 0 ? 0 : dif;
    final venta = sobrantesRegistrados(fecha, destinoVenta);
    final publicados = venta < disponibles ? venta : disponibles;
    return (
      disponibles: disponibles,
      publicados: publicados,
      sinDestino: disponibles - publicados,
      refrigerados: frio,
    );
  }

  /// Registra el destino de sobrantes sin pasar de lo que realmente sobra.
  void registrarSobrante(
    String por,
    int cantidad,
    String destino, {
    String? fecha,
  }) {
    final f = fecha ?? hoy();
    final s = sobrantesDe(f);
    final maximo = destino == destinoVenta ? s.sinDestino : s.disponibles;
    if (cantidad <= 0 || cantidad > maximo) {
      throw ArgumentError('Solo hay $maximo pollos para $destino');
    }
    registrarMovimiento(
      por,
      TipoMovimiento.sobrante,
      cantidad,
      fecha: f,
      detalle: destino,
    );
  }

  int sobrantesRegistrados(String fecha, String destino) => movimientos
      .where(
        (m) =>
            m.tipo == TipoMovimiento.sobrante &&
            m.fecha == fecha &&
            m.detalle == destino,
      )
      .fold(0, (s, m) => s + m.cantidad);

  // ------------------------------------------------------------- persistencia

  Map<String, Object?> toJson() => {
    'version': 1,
    'usuarios': usuarios.map((x) => x.toJson()).toList(),
    'clientes': clientes.map((x) => x.toJson()).toList(),
    'proveedores': proveedores.map((x) => x.toJson()).toList(),
    'movimientos': movimientos.map((x) => x.toJson()).toList(),
    'pedidos': pedidos.map((x) => x.toJson()).toList(),
    'pagos': pagos.map((x) => x.toJson()).toList(),
    'historial': historial.map((x) => x.toJson()).toList(),
    'precios': precios.toJson(),
    'ajustes': ajustes.toJson(),
    'ultimoNumero': ultimoNumero,
    'semillaId': semillaId,
  };

  String serializar() => jsonEncode(toJson());

  // ----------------------------------------------------------- sincronizar

  /// Colecciones que se sincronizan entre equipos (una por tipo de dato).
  static const colecciones = [
    'usuarios',
    'clientes',
    'proveedores',
    'movimientos',
    'pedidos',
    'pagos',
    'historial',
    'config',
  ];

  /// Todos los datos como documentos "colección/id" → contenido.
  Map<String, Map<String, Object?>> documentos() => {
    for (final x in usuarios) 'usuarios/${x.id}': x.toJson(),
    for (final x in clientes) 'clientes/${x.id}': x.toJson(),
    for (final x in proveedores) 'proveedores/${x.id}': x.toJson(),
    for (final x in movimientos) 'movimientos/${x.id}': x.toJson(),
    for (final x in pedidos) 'pedidos/${x.id}': x.toJson(),
    for (final x in pagos) 'pagos/${x.id}': x.toJson(),
    for (final x in historial) 'historial/${x.id}': x.toJson(),
    'config/precios': precios.toJson(),
    'config/ajustes': ajustes.toJson(),
  };

  /// Aplica un documento que llegó de otro equipo.
  void aplicarRemoto(String coleccion, String id, Map<String, dynamic> j) {
    // Los registros que ya existen se actualizan en el mismo objeto, para
    // que una pantalla abierta siga trabajando sobre el dato vigente.
    void poner<T>(
      List<T> lista,
      T x,
      String Function(T) clave, [
      void Function(T existente, T nuevo)? copiar,
    ]) {
      final i = lista.indexWhere((e) => clave(e) == id);
      if (i < 0) {
        lista.add(x);
      } else if (copiar != null) {
        copiar(lista[i], x);
      } else {
        lista[i] = x;
      }
    }

    switch (coleccion) {
      case 'usuarios':
        poner(
          usuarios,
          Usuario.fromJson(j),
          (x) => x.id,
          (a, b) => a.copiarDe(b),
        );
      case 'clientes':
        poner(
          clientes,
          Cliente.fromJson(j),
          (x) => x.id,
          (a, b) => a.copiarDe(b),
        );
      case 'proveedores':
        poner(
          proveedores,
          Proveedor.fromJson(j),
          (x) => x.id,
          (a, b) => a.copiarDe(b),
        );
      case 'movimientos':
        poner(movimientos, Movimiento.fromJson(j), (x) => x.id);
      case 'pedidos':
        final p = Pedido.fromJson(j);
        poner(pedidos, p, (x) => x.id, (a, b) => a.copiarDe(b));
        if (p.numero > ultimoNumero) ultimoNumero = p.numero;
      case 'pagos':
        poner(pagos, Pago.fromJson(j), (x) => x.id);
      case 'historial':
        poner(historial, Cambio.fromJson(j), (x) => x.id);
      case 'config':
        if (id == 'precios') precios = Precios.fromJson(j);
        if (id == 'ajustes') ajustes = Ajustes.fromJson(j);
    }
  }

  /// Un documento por su clave "coleccion/id" (null si no existe).
  Map<String, Object?>? documento(String clave) {
    final p = clave.split('/');
    final id = p.length > 1 ? p[1] : '';
    T? buscar<T>(List<T> l, String Function(T) k) {
      for (final x in l) {
        if (k(x) == id) return x;
      }
      return null;
    }

    return switch (p[0]) {
      'usuarios' => buscar(usuarios, (x) => x.id)?.toJson(),
      'clientes' => buscar(clientes, (x) => x.id)?.toJson(),
      'proveedores' => buscar(proveedores, (x) => x.id)?.toJson(),
      'movimientos' => buscar(movimientos, (x) => x.id)?.toJson(),
      'pedidos' => buscar(pedidos, (x) => x.id)?.toJson(),
      'pagos' => buscar(pagos, (x) => x.id)?.toJson(),
      'historial' => buscar(historial, (x) => x.id)?.toJson(),
      'config' when id == 'precios' => precios.toJson(),
      'config' when id == 'ajustes' => ajustes.toJson(),
      _ => null,
    };
  }

  /// Guarda en el historial el valor que tenía este equipo antes de tomar
  /// el del servidor en su primera conexión.
  void anotarRespaldo(String clave, String antes, Map<String, Object?>? ahora) {
    _anotar(
      '',
      'Valor de este equipo reemplazado al conectar: $clave',
      antes,
      jsonEncode(ahora),
    );
  }

  /// Quita el usuario semilla de este equipo (cuando la planta ya tiene
  /// dueño en el servidor). Devuelve su id si lo quitó.
  String? quitarSemilla() {
    final id = semillaId;
    if (id == null) return null;
    usuarios.removeWhere((u) => u.id == id);
    semillaId = null;
    return id;
  }

  factory Negocio.desdeJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    List<Map<String, dynamic>> lista(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    final n = Negocio();
    n.usuarios.addAll(lista('usuarios').map(Usuario.fromJson));
    n.clientes.addAll(lista('clientes').map(Cliente.fromJson));
    n.proveedores.addAll(lista('proveedores').map(Proveedor.fromJson));
    n.movimientos.addAll(lista('movimientos').map(Movimiento.fromJson));
    n.pedidos.addAll(lista('pedidos').map(Pedido.fromJson));
    n.pagos.addAll(lista('pagos').map(Pago.fromJson));
    n.historial.addAll(lista('historial').map(Cambio.fromJson));
    if (j['precios'] != null) {
      n.precios = Precios.fromJson(j['precios'] as Map<String, dynamic>);
    }
    if (j['ajustes'] != null) {
      n.ajustes = Ajustes.fromJson(j['ajustes'] as Map<String, dynamic>);
    }
    n.ultimoNumero = (j['ultimoNumero'] as num?)?.toInt() ?? 0;
    n.semillaId = j['semillaId'] as String?;
    if (n.usuarios.isEmpty) {
      final u = Usuario(
        id: nuevoId(),
        nombre: 'Dueño',
        rol: Rol.dueno,
        pin: '1234',
      );
      n.usuarios.add(u);
      n.semillaId = u.id;
    }
    return n;
  }
}
