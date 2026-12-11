// Modelos de datos de la Planta Lupita. Dart puro, sin Flutter.

import 'dart:math';

import '../core/calculos.dart';

final _rnd = Random();

/// Identificador único corto.
String nuevoId() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    _rnd.nextInt(1 << 30).toRadixString(36);

/// Fecha en formato AAAA-MM-DD.
String fechaDe(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String hoy() => fechaDe(DateTime.now());

double _d(Object? v) => v == null ? 0 : (v as num).toDouble();
int _i(Object? v) => v == null ? 0 : (v as num).toInt();

enum Rol {
  dueno,
  administradora,
  cargador,
  distribuidor,
  repartidor,
  mantenimiento,
}

extension RolTexto on Rol {
  String get nombre => switch (this) {
    Rol.dueno => 'Dueño',
    Rol.administradora => 'Administradora',
    Rol.cargador => 'Cargador',
    Rol.distribuidor => 'Distribuidor',
    Rol.repartidor => 'Repartidor',
    Rol.mantenimiento => 'Mantenimiento',
  };
}

enum Zona { guayzimi, fuera }

extension ZonaTexto on Zona {
  String get nombre => switch (this) {
    Zona.guayzimi => 'Guayzimi',
    Zona.fuera => 'Fuera de Guayzimi',
  };
}

/// Forma de un cobro. [saldoFavor] no es dinero nuevo: pasa a un pedido lo
/// que el cliente tenía a favor en otro (por ejemplo, un vuelto que no se le
/// pudo dar).
enum FormaPago { efectivo, transferencia, saldoFavor }

/// Formas que el repartidor elige al cobrar.
const formasDeCobro = [FormaPago.efectivo, FormaPago.transferencia];

extension FormaPagoTexto on FormaPago {
  String get nombre => switch (this) {
    FormaPago.efectivo => 'Efectivo',
    FormaPago.transferencia => 'Transferencia',
    FormaPago.saldoFavor => 'Saldo a favor',
  };
}

enum OrigenPedido { manual, whatsapp, link, ruta }

extension OrigenTexto on OrigenPedido {
  String get nombre => switch (this) {
    OrigenPedido.manual => 'Manual',
    OrigenPedido.whatsapp => 'WhatsApp',
    OrigenPedido.link => 'Link',
    OrigenPedido.ruta => 'Venta en ruta',
  };
}

enum EstadoCobro { sinValor, pendiente, abono, pagado }

extension EstadoCobroTexto on EstadoCobro {
  String get nombre => switch (this) {
    EstadoCobro.sinValor => 'Sin pesar',
    EstadoCobro.pendiente => 'Pendiente',
    EstadoCobro.abono => 'Abono',
    EstadoCobro.pagado => 'Pagado',
  };
}

T _enum<T extends Enum>(List<T> values, Object? name, T defecto) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return defecto;
}

/// Cuándo y quién agregó un registro, y cuándo y quién lo cambió por
/// última vez. Se muestra en las listas de todos los apartados.
mixin Sellos {
  DateTime? creado;
  String? creadoPor;
  DateTime? modificado;
  String? modificadoPor;

  void sellarAlta(String por) {
    final t = DateTime.now();
    creado = t;
    creadoPor = por;
    modificado = t;
    modificadoPor = por;
  }

  void sellarCambio(String por) {
    modificado = DateTime.now();
    modificadoPor = por;
  }

  // Fecha y autor del último cambio viajan en UN solo campo
  // ("fecha|usuario") para que la sincronización nunca los separe.
  Map<String, Object?> get sellosJson => {
    'creado': creado?.toIso8601String(),
    'creadoPor': creadoPor,
    'ultimoCambio': modificado == null
        ? null
        : '${modificado!.toIso8601String()}|${modificadoPor ?? ''}',
  };

  void leerSellos(Map<String, dynamic> j) {
    creado = DateTime.tryParse(j['creado'] as String? ?? '');
    creadoPor = j['creadoPor'] as String?;
    final u = (j['ultimoCambio'] as String? ?? '').split('|');
    modificado = DateTime.tryParse(u.first);
    modificadoPor = u.length > 1 && u[1].isNotEmpty ? u[1] : null;
  }

  void copiarSellos(Sellos o) {
    creado = o.creado;
    creadoPor = o.creadoPor;
    modificado = o.modificado;
    modificadoPor = o.modificadoPor;
  }
}

class Usuario with Sellos {
  Usuario({
    required this.id,
    required this.nombre,
    required this.rol,
    required this.pin,
    this.zona,
    this.activo = true,
    this.debeCambiarPin = false,
  });

  final String id;
  String nombre;
  Rol rol;
  String pin;
  Zona? zona; // solo repartidores
  bool activo;

  /// El PIN lo puso otra persona: se debe cambiar al entrar.
  bool debeCambiarPin;

  /// Copia los datos de otra versión del mismo usuario (de otro equipo).
  void copiarDe(Usuario o) {
    copiarSellos(o);
    nombre = o.nombre;
    rol = o.rol;
    pin = o.pin;
    zona = o.zona;
    activo = o.activo;
    debeCambiarPin = o.debeCambiarPin;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nombre': nombre,
    'rol': rol.name,
    'pin': pin,
    'zona': zona?.name,
    'activo': activo,
    'debeCambiarPin': debeCambiarPin,
    ...sellosJson,
  };

  factory Usuario.fromJson(Map<String, dynamic> j) => Usuario(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    rol: _enum(Rol.values, j['rol'], Rol.repartidor),
    pin: j['pin'] as String? ?? '',
    zona: j['zona'] == null
        ? null
        : _enum(Zona.values, j['zona'], Zona.guayzimi),
    activo: j['activo'] as bool? ?? true,
    debeCambiarPin: j['debeCambiarPin'] as bool? ?? false,
  )..leerSellos(j);
}

class Cliente with Sellos {
  Cliente({
    required this.id,
    required this.nombre,
    this.telefono = '',
    this.zona = Zona.guayzimi,
    this.notas = '',
    this.activo = true,
    this.eliminado = false,
  });

  final String id;
  String nombre;
  String telefono;
  Zona zona;
  String notas;
  bool activo;

  /// Eliminado de las listas. No se borra (queda en el historial y en sus
  /// pedidos anteriores).
  bool eliminado;

  void copiarDe(Cliente o) {
    copiarSellos(o);
    nombre = o.nombre;
    telefono = o.telefono;
    zona = o.zona;
    notas = o.notas;
    activo = o.activo;
    eliminado = o.eliminado;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nombre': nombre,
    'telefono': telefono,
    'zona': zona.name,
    'notas': notas,
    'activo': activo,
    'eliminado': eliminado,
    ...sellosJson,
  };

  factory Cliente.fromJson(Map<String, dynamic> j) => Cliente(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    telefono: j['telefono'] as String? ?? '',
    zona: _enum(Zona.values, j['zona'], Zona.guayzimi),
    notas: j['notas'] as String? ?? '',
    activo: j['activo'] as bool? ?? true,
    eliminado: j['eliminado'] == true,
  )..leerSellos(j);
}

class Proveedor with Sellos {
  Proveedor({required this.id, required this.nombre, this.telefono = ''});

  final String id;
  String nombre;
  String telefono;

  void copiarDe(Proveedor o) {
    copiarSellos(o);
    nombre = o.nombre;
    telefono = o.telefono;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nombre': nombre,
    'telefono': telefono,
    ...sellosJson,
  };

  factory Proveedor.fromJson(Map<String, dynamic> j) => Proveedor(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    telefono: j['telefono'] as String? ?? '',
  )..leerSellos(j);
}

class Precios {
  Precios({
    this.polloGuayzimi = 1.50,
    this.polloFuera = 1.55,
    this.menudencia = 1.50,
  });

  double polloGuayzimi;
  double polloFuera;
  double menudencia;

  double polloPara(Zona z) => z == Zona.guayzimi ? polloGuayzimi : polloFuera;

  Map<String, Object?> toJson() => {
    'polloGuayzimi': polloGuayzimi,
    'polloFuera': polloFuera,
    'menudencia': menudencia,
  };

  factory Precios.fromJson(Map<String, dynamic> j) => Precios(
    polloGuayzimi: _d(j['polloGuayzimi']),
    polloFuera: _d(j['polloFuera']),
    menudencia: _d(j['menudencia']),
  );
}

/// Campos de la etiqueta que se pueden activar o desactivar.
const camposEtiqueta = <String, String>{
  'cliente': 'Cliente',
  'repartidor': 'Repartidor que entrega',
  'valor': 'Valor a cobrar',
  'cantidadPeso': 'Cantidad de pollos y peso',
  'fechaNumero': 'Fecha y número de pedido',
  'qr': 'Código QR',
  'planta': 'Nombre o logo de la planta',
};

class Ajustes {
  Ajustes({
    this.nombrePlanta = 'Planta de Faenamiento "Lupita"',
    this.impresoraModelo = '',
    this.telefonoRespaldo = '',
    Map<String, bool>? etiqueta,
  }) : etiqueta = etiqueta ?? {for (final k in camposEtiqueta.keys) k: true};

  String nombrePlanta;
  String impresoraModelo;

  /// Celular que recibe por SMS los respaldos de los equipos sin señal.
  String telefonoRespaldo;
  Map<String, bool> etiqueta;

  bool campo(String k) => etiqueta[k] ?? true;

  // Cada interruptor de la etiqueta es un campo propio ("etiqueta_qr"),
  // así dos equipos que cambian interruptores distintos no se pisan.
  Map<String, Object?> toJson() => {
    'nombrePlanta': nombrePlanta,
    'impresoraModelo': impresoraModelo,
    'telefonoRespaldo': telefonoRespaldo,
    for (final k in camposEtiqueta.keys) 'etiqueta_$k': campo(k),
  };

  factory Ajustes.fromJson(Map<String, dynamic> j) {
    // Compatibilidad con la versión 1, que guardaba un mapa "etiqueta".
    final viejo = (j['etiqueta'] as Map?)?.map(
      (k, v) => MapEntry(k as String, v as bool),
    );
    return Ajustes(
      nombrePlanta:
          j['nombrePlanta'] as String? ?? 'Planta de Faenamiento "Lupita"',
      impresoraModelo: j['impresoraModelo'] as String? ?? '',
      telefonoRespaldo: j['telefonoRespaldo'] as String? ?? '',
      etiqueta: {
        for (final k in camposEtiqueta.keys)
          k: j['etiqueta_$k'] as bool? ?? viejo?[k] ?? true,
      },
    );
  }
}

/// Destinos de los pollos sobrantes del día.
const destinoVenta = 'Venta';
const destinoFrio = 'Refrigeración';

/// Movimiento de pollos: ingreso vivo, baja, faenamiento, carga o sobrante.
enum TipoMovimiento { ingresoVivo, baja, faenamiento, carga, sobrante }

class Movimiento {
  Movimiento({
    required this.id,
    required this.tipo,
    required this.fecha,
    required this.cantidad,
    required this.usuarioId,
    this.proveedorId,
    this.detalle = '',
    DateTime? creado,
  }) : creado = creado ?? DateTime.now();

  final String id;
  final TipoMovimiento tipo;
  final String fecha;
  int cantidad;
  final String usuarioId;
  final String? proveedorId; // ingresos vivos
  String detalle; // motivo de baja o destino de sobrante
  final DateTime creado;

  Map<String, Object?> toJson() => {
    'id': id,
    'tipo': tipo.name,
    'fecha': fecha,
    'cantidad': cantidad,
    'usuarioId': usuarioId,
    'proveedorId': proveedorId,
    'detalle': detalle,
    'creado': creado.toIso8601String(),
  };

  factory Movimiento.fromJson(Map<String, dynamic> j) => Movimiento(
    id: j['id'] as String,
    tipo: _enum(TipoMovimiento.values, j['tipo'], TipoMovimiento.carga),
    fecha: j['fecha'] as String,
    cantidad: _i(j['cantidad']),
    usuarioId: j['usuarioId'] as String? ?? '',
    proveedorId: j['proveedorId'] as String?,
    detalle: j['detalle'] as String? ?? '',
    creado: DateTime.tryParse(j['creado'] as String? ?? ''),
  );
}

class Pedido with Sellos {
  Pedido({
    required this.id,
    required this.numero,
    required this.fecha,
    required this.clienteId,
    required this.origen,
    required this.pollos,
    required this.precioPollo,
    required this.precioMenudencia,
    this.librasPollo = 0,
    this.librasMenudencia = 0,
    this.repartidorId,
    this.entregado = false,
    this.entregadoPor,
    this.entregadoEn,
    this.librasOriginales,
    this.notas = '',
    this.anulado = false,
    this.motivoAnulacion = '',
  });

  final String id;
  final int numero;
  final String fecha;
  String clienteId;
  final OrigenPedido origen;
  int pollos;
  double librasPollo;
  double librasMenudencia;
  double precioPollo; // precio por libra usado (según zona)
  double precioMenudencia;
  String? repartidorId;
  bool entregado;
  String? entregadoPor;
  DateTime? entregadoEn;
  double? librasOriginales; // si el repartidor corrigió el peso
  String notas;
  // Un pedido no se borra: se anula y deja de contar en stock, repartos,
  // deudas y reportes, pero se conserva con su historial.
  bool anulado;
  String motivoAnulacion;

  double get valor => valorPedido(
    librasPollo: librasPollo,
    librasMenudencia: librasMenudencia,
    precioPollo: precioPollo,
    precioMenudencia: precioMenudencia,
  );

  void copiarDe(Pedido o) {
    copiarSellos(o);
    clienteId = o.clienteId;
    pollos = o.pollos;
    librasPollo = o.librasPollo;
    librasMenudencia = o.librasMenudencia;
    precioPollo = o.precioPollo;
    precioMenudencia = o.precioMenudencia;
    repartidorId = o.repartidorId;
    entregado = o.entregado;
    entregadoPor = o.entregadoPor;
    entregadoEn = o.entregadoEn;
    librasOriginales = o.librasOriginales;
    notas = o.notas;
    anulado = o.anulado;
    motivoAnulacion = o.motivoAnulacion;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'numero': numero,
    'fecha': fecha,
    'clienteId': clienteId,
    'origen': origen.name,
    'pollos': pollos,
    'librasPollo': librasPollo,
    'librasMenudencia': librasMenudencia,
    'precioPollo': precioPollo,
    'precioMenudencia': precioMenudencia,
    'repartidorId': repartidorId,
    'entregado': entregado,
    'entregadoPor': entregadoPor,
    'entregadoEn': entregadoEn?.toIso8601String(),
    'librasOriginales': librasOriginales,
    'notas': notas,
    'anulado': anulado,
    'motivoAnulacion': motivoAnulacion,
    ...sellosJson,
  };

  factory Pedido.fromJson(Map<String, dynamic> j) => Pedido(
    id: j['id'] as String,
    numero: _i(j['numero']),
    fecha: j['fecha'] as String,
    clienteId: j['clienteId'] as String,
    origen: _enum(OrigenPedido.values, j['origen'], OrigenPedido.manual),
    pollos: _i(j['pollos']),
    librasPollo: _d(j['librasPollo']),
    librasMenudencia: _d(j['librasMenudencia']),
    precioPollo: _d(j['precioPollo']),
    precioMenudencia: _d(j['precioMenudencia']),
    repartidorId: j['repartidorId'] as String?,
    entregado: j['entregado'] as bool? ?? false,
    entregadoPor: j['entregadoPor'] as String?,
    entregadoEn: j['entregadoEn'] == null
        ? null
        : DateTime.tryParse(j['entregadoEn'] as String),
    librasOriginales: j['librasOriginales'] == null
        ? null
        : _d(j['librasOriginales']),
    notas: j['notas'] as String? ?? '',
    anulado: j['anulado'] == true,
    motivoAnulacion: j['motivoAnulacion'] as String? ?? '',
  )..leerSellos(j);
}

class Pago {
  Pago({
    required this.id,
    required this.pedidoId,
    required this.monto,
    required this.forma,
    required this.usuarioId,
    required this.fecha,
    this.origenId,
    DateTime? creado,
  }) : creado = creado ?? DateTime.now();

  final String id;
  final String pedidoId;
  final double monto;
  final FormaPago forma;

  /// Pago con saldo a favor: pedido de donde sale ese saldo.
  final String? origenId;
  final String usuarioId;
  final String fecha;
  final DateTime creado;

  Map<String, Object?> toJson() => {
    'id': id,
    'pedidoId': pedidoId,
    'monto': monto,
    'forma': forma.name,
    'usuarioId': usuarioId,
    'fecha': fecha,
    'origenId': origenId,
    'creado': creado.toIso8601String(),
  };

  factory Pago.fromJson(Map<String, dynamic> j) => Pago(
    id: j['id'] as String,
    pedidoId: j['pedidoId'] as String,
    monto: _d(j['monto']),
    forma: _enum(FormaPago.values, j['forma'], FormaPago.efectivo),
    usuarioId: j['usuarioId'] as String? ?? '',
    fecha: j['fecha'] as String,
    origenId: j['origenId'] as String?,
    creado: DateTime.tryParse(j['creado'] as String? ?? ''),
  );
}

/// Registro de cambios: nada se borra sin dejar rastro.
class Cambio {
  Cambio({
    required this.id,
    required this.usuarioId,
    required this.que,
    this.antes = '',
    this.despues = '',
    DateTime? cuando,
  }) : cuando = cuando ?? DateTime.now();

  final String id;
  final String usuarioId;
  final String que;
  final String antes;
  final String despues;
  final DateTime cuando;

  Map<String, Object?> toJson() => {
    'id': id,
    'usuarioId': usuarioId,
    'que': que,
    'antes': antes,
    'despues': despues,
    'cuando': cuando.toIso8601String(),
  };

  factory Cambio.fromJson(Map<String, dynamic> j) => Cambio(
    id: j['id'] as String,
    usuarioId: j['usuarioId'] as String? ?? '',
    que: j['que'] as String? ?? '',
    antes: j['antes'] as String? ?? '',
    despues: j['despues'] as String? ?? '',
    cuando: DateTime.tryParse(j['cuando'] as String? ?? ''),
  );
}
