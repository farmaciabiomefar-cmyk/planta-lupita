// Respaldo por SMS de los cambios que un equipo todavía no pudo enviar.
//
// Si un teléfono trabaja sin datos y se pierde o se daña antes de volver a
// tener señal, sus cambios solo existían en él. Con poca señal (o sin plan
// de datos) casi siempre sí se puede mandar un SMS: este archivo arma ese
// mensaje (texto legible + código) y lo vuelve a leer en otro equipo para
// aplicar exactamente esos cambios. Dart puro, sin paquetes externos.

import 'dart:convert';

import 'modelos.dart';
import 'negocio.dart';
import 'pendientes.dart';

/// Colecciones que viajan en el respaldo, en el orden en que se aplican.
/// No van usuarios (llevan PINes) ni la configuración. El historial sí va
/// completo: cada corrección con su valor anterior, el nuevo y quién.
const coleccionesRespaldo = [
  'clientes',
  'proveedores',
  'movimientos',
  'pedidos',
  'pagos',
  'historial',
];

const _marca = 'LUPITA1.';
const _completo = '*';

// Nombres de campo abreviados para que el SMS sea más corto. Solo se
// pueden AGREGAR al final (cambiar el orden rompería respaldos ya enviados).
const _campos = [
  'activo',
  'anulado',
  'cantidad',
  'clienteId',
  'creado',
  'creadoPor',
  'detalle',
  'eliminado',
  'entregado',
  'entregadoEn',
  'entregadoPor',
  'fecha',
  'forma',
  'librasMenudencia',
  'librasOriginales',
  'librasPollo',
  'monto',
  'motivoAnulacion',
  'nombre',
  'notas',
  'numero',
  'origen',
  'origenId',
  'pedidoId',
  'pollos',
  'precioMenudencia',
  'precioPollo',
  'proveedorId',
  'repartidorId',
  'telefono',
  'tipo',
  'ultimoCambio',
  'usuarioId',
  'zona',
];

String _corto(String campo) {
  final i = _campos.indexOf(campo);
  return i < 0 ? campo : String.fromCharCode(65 + i); // A, B, C…
}

String _largo(String k) {
  if (k.length == 1) {
    final i = k.codeUnitAt(0) - 65;
    if (i >= 0 && i < _campos.length) return _campos[i];
  }
  return k;
}

/// Quita tildes y eñes del texto legible: así el SMS usa el alfabeto
/// básico y cada parte lleva 160 letras en vez de 70.
String _sinTildes(String t) {
  const de = 'áéíóúÁÉÍÓÚñÑüÜ';
  const a = 'aeiouAEIOUnNuU';
  final b = StringBuffer();
  for (final ch in t.split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : a[i]);
  }
  return b.toString();
}

/// Mensaje listo para enviar por SMS, o null si no hay nada que respaldar.
String? crearRespaldo(
  Negocio n,
  Pendientes p, {
  required String quien,
  DateTime? cuando,
}) {
  final docs = <String, Map<String, Object?>>{};
  for (final clave in p.campos.keys) {
    if (!coleccionesRespaldo.contains(clave.split('/').first)) continue;
    final local = n.documento(clave);
    if (local == null) continue;
    docs[clave] = {
      for (final e in p.porEnviar(clave, local).entries)
        // El id ya va en la clave "coleccion/id".
        if (e.key != 'id') _corto(e.key): e.value,
      // Registro nuevo y completo (no solo los campos cambiados).
      if (p.campos[clave]!.contains(todoElDocumento)) _completo: 1,
    };
  }
  if (docs.isEmpty) return null;
  final c = cuando ?? DateTime.now();
  final lineas = [
    for (final e in docs.entries)
      // El historial va en el código; no hace falta leerlo en el SMS.
      if (!e.key.startsWith('historial/'))
        '- ${_describir(n, e.key, {for (final f in e.value.entries)
          if (f.key != _completo) _largo(f.key): f.value})}',
  ];
  final codigo = base64Url
      .encode(
        utf8.encode(
          jsonEncode({'q': quien, 't': c.toIso8601String(), 'd': docs}),
        ),
      )
      .replaceAll('=', '');
  return _sinTildes(
        'Respaldo Planta Lupita\n'
        '$quien, ${_dosDig(c.day)}/${_dosDig(c.month)} '
        '${_dosDig(c.hour)}:${_dosDig(c.minute)}\n'
        '${lineas.join('\n')}\n'
        'Codigo para recuperar:\n',
      ) +
      '$_marca$codigo';
}

String _dosDig(int x) => x.toString().padLeft(2, '0');

String _dinero(Object? v) => v is num ? '\$${v.toStringAsFixed(2)}' : '';

/// Una línea entendible para quien lea el SMS.
String _describir(Negocio n, String clave, Map<String, Object?> d) {
  final p = clave.split('/');
  final id = p.length > 1 ? p[1] : '';
  String clienteDePedido(String? pedidoId) {
    final ped = n.pedido(pedidoId);
    if (ped == null) return '';
    return '#${n.numeroDe(ped)} ${n.cliente(ped.clienteId)?.nombre ?? ''}'
        .trim();
  }

  switch (p[0]) {
    case 'pedidos':
      final ped = n.pedido(id);
      final quien = clienteDePedido(id);
      if (d['entregado'] == true && ped != null) {
        return 'Entrega $quien: ${ped.librasPollo} lb pollo, '
            '${ped.librasMenudencia} lb menud., ${_dinero(ped.valor)}';
      }
      if (d['anulado'] == true) return 'Pedido anulado $quien';
      if (d.containsKey('numero')) return 'Pedido nuevo $quien';
      return 'Pedido cambiado $quien';
    case 'pagos':
      final forma = switch (d['forma']) {
        'transferencia' => 'transferencia',
        'saldoFavor' => 'saldo a favor',
        _ => 'efectivo',
      };
      return 'Cobro ${_dinero(d['monto'])} $forma '
          '${clienteDePedido(d['pedidoId'] as String?)}';
    case 'clientes':
      return 'Cliente ${n.cliente(id)?.nombre ?? ''}';
    case 'proveedores':
      return 'Proveedor ${n.proveedor(id)?.nombre ?? ''}';
    case 'movimientos':
      return 'Movimiento de pollos (${d['cantidad'] ?? ''})';
  }
  return clave;
}

/// Contenido de un respaldo pegado (el SMS completo o solo el código).
class Respaldo {
  Respaldo(this.quien, this.cuando, this.docs, this.completos);
  final String quien;
  final DateTime? cuando;

  /// "coleccion/id" → campos a aplicar.
  final Map<String, Map<String, Object?>> docs;

  /// Registros que van completos (creados en ese equipo). Los demás traen
  /// solo lo cambiado y necesitan que el registro ya exista aquí.
  final Set<String> completos;
}

/// Lee un respaldo. Lanza [FormatException] si el código está incompleto
/// o dañado (por ejemplo, si no se copió entero).
Respaldo leerRespaldo(String texto) {
  final i = texto.indexOf(_marca);
  if (i < 0) {
    throw const FormatException('No se encontró el código LUPITA1.');
  }
  // El código va al final del mensaje: se ignoran saltos de línea o
  // espacios que la app de mensajes haya metido al copiarlo.
  final codigo = texto
      .substring(i + _marca.length)
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  Map<String, dynamic> j;
  try {
    j = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(codigo))),
    ) as Map<String, dynamic>;
  } catch (_) {
    throw const FormatException(
      'El código está incompleto o dañado. Copia el mensaje entero.',
    );
  }
  final crudo = j['d'];
  if (crudo is! Map) {
    throw const FormatException('El código no es un respaldo de la planta.');
  }
  final docs = <String, Map<String, Object?>>{};
  final completos = <String>{};
  crudo.forEach((clave, v) {
    final p = '$clave'.split('/');
    if (p.length != 2 || !coleccionesRespaldo.contains(p[0]) || v is! Map) {
      throw const FormatException('El respaldo trae datos no permitidos.');
    }
    if (v[_completo] == 1) completos.add('$clave');
    docs['$clave'] = {
      for (final e in v.entries)
        if (e.key != _completo) _largo('${e.key}'): e.value,
      'id': p[1],
    };
  });
  return Respaldo(
    j['q'] is String ? j['q'] as String : '',
    DateTime.tryParse(j['t'] is String ? j['t'] as String : ''),
    docs,
    completos,
  );
}

/// Quién puede aplicar un respaldo de otro equipo.
bool puedeRecuperarRespaldo(Usuario? u) =>
    u != null &&
    u.activo &&
    (u.rol == Rol.dueno ||
        u.rol == Rol.administradora ||
        u.rol == Rol.mantenimiento);
