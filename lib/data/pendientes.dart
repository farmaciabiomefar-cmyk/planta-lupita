// Registro de cambios locales pendientes de enviar, campo por campo.
// Dart puro: se guarda en el equipo y sobrevive a reinicios.

import 'dart:convert';

/// Marca de "documento completo" (documento nuevo creado en este equipo).
const todoElDocumento = '*';

class Pendientes {
  Pendientes();

  /// "coleccion/id" → campos cambiados en este equipo y aún no confirmados.
  final Map<String, Set<String>> campos = {};

  /// Falso hasta la primera sincronización completa de este equipo.
  bool yaSincronizo = false;

  /// Último reinicio de datos de la planta que este equipo ya aplicó
  /// (ver config/reinicio). Si el servidor tiene otro, el equipo se limpia.
  String? reinicio;

  /// Cuándo fue ese reinicio. Pedidos, cobros y movimientos creados antes
  /// son datos borrados que un celular con la app vieja podría volver a
  /// subir: se ignoran.
  DateTime? reinicioCuando;

  /// Registros viejos que el reinicio dejó a propósito (cambiaron mientras se
  /// hacía la copia): se siguen mostrando.
  final Set<String> reinicioConservados = {};

  /// Por colección: hasta qué momento del servidor (milisegundos) ya se
  /// recibió todo. Así cada equipo baja solo lo que cambió desde entonces.
  final Map<String, int> marcas = {};

  /// Desde cuándo (milisegundos) hay cambios sin enviar. Se reinicia cada
  /// vez que todo quedó enviado y vuelve a aparecer un cambio.
  int? _desde;
  DateTime? get sinEnviarDesde => campos.isEmpty || _desde == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(_desde!);

  void _empieza() {
    if (campos.isEmpty) _desde = DateTime.now().millisecondsSinceEpoch;
  }

  bool get vacio => campos.isEmpty;
  int get cantidad => campos.length;

  static String _v(Object? x) => jsonEncode(x);

  /// Compara los documentos antes y después de una acción local y marca
  /// los campos que cambiaron.
  void marcar(
    Map<String, Map<String, Object?>> antes,
    Map<String, Map<String, Object?>> despues,
  ) {
    _empieza();
    despues.forEach((clave, doc) {
      final previo = antes[clave];
      if (previo == null) {
        campos.putIfAbsent(clave, () => {}).add(todoElDocumento);
        return;
      }
      for (final campo in {...doc.keys, ...previo.keys}) {
        if (_v(doc[campo]) != _v(previo[campo])) {
          campos.putIfAbsent(clave, () => {}).add(campo);
        }
      }
    });
  }

  void marcarCompleto(String clave) {
    _empieza();
    campos.putIfAbsent(clave, () => {}).add(todoElDocumento);
  }

  /// Lo que hay que enviar de un documento: el documento completo si es
  /// nuevo, o solo los campos cambiados (se escriben con merge).
  Map<String, Object?> porEnviar(String clave, Map<String, Object?> local) {
    final c = campos[clave];
    if (c == null || c.contains(todoElDocumento)) return Map.of(local);
    return {for (final f in c) f: local[f]};
  }

  /// Une un documento que llegó del servidor con los cambios locales que
  /// aún no se enviaron: esos campos locales se respetan.
  Map<String, dynamic> fusionar(
    String clave,
    Map<String, dynamic> remoto,
    Map<String, Object?>? local,
  ) {
    final c = campos[clave];
    if (c == null || local == null) return remoto;
    if (c.contains(todoElDocumento)) return {...remoto, ...local};
    return {...remoto, for (final f in c) f: local[f]};
  }

  /// El servidor confirmó lo enviado: se limpian los campos que no
  /// volvieron a cambiar mientras tanto.
  void confirmar(
    String clave,
    Map<String, Object?> enviado,
    Map<String, Object?>? actual,
  ) {
    final c = campos[clave];
    if (c == null) return;
    if (actual == null) {
      campos.remove(clave);
      return;
    }
    if (c.contains(todoElDocumento)) {
      final igual = enviado.keys.every((f) => _v(enviado[f]) == _v(actual[f]));
      if (igual) campos.remove(clave);
      return;
    }
    c.removeWhere(
      (f) => enviado.containsKey(f) && _v(enviado[f]) == _v(actual[f]),
    );
    if (c.isEmpty) campos.remove(clave);
  }

  Map<String, Object?> toJson() => {
    'yaSincronizo': yaSincronizo,
    'marcas': marcas,
    if (reinicio != null) 'reinicio': reinicio,
    if (reinicioCuando != null)
      'reinicioCuando': reinicioCuando!.toUtc().toIso8601String(),
    if (reinicioConservados.isNotEmpty)
      'reinicioConservados': reinicioConservados.toList(),
    if (_desde != null) 'desde': _desde,
    'campos': {for (final e in campos.entries) e.key: e.value.toList()},
  };

  factory Pendientes.fromJson(Map<String, dynamic> j) {
    final p = Pendientes()..yaSincronizo = j['yaSincronizo'] as bool? ?? false;
    final m = (j['marcas'] as Map?) ?? const {};
    m.forEach((k, v) {
      if (v is num) p.marcas[k as String] = v.toInt();
    });
    final r = j['reinicio'];
    if (r is String) p.reinicio = r;
    p.reinicioCuando = DateTime.tryParse('${j['reinicioCuando'] ?? ''}');
    final cons = j['reinicioConservados'];
    if (cons is List) p.reinicioConservados.addAll(cons.whereType<String>());
    final desde = j['desde'];
    if (desde is num) p._desde = desde.toInt();
    final c = (j['campos'] as Map?) ?? const {};
    c.forEach((k, v) {
      p.campos[k as String] = {...(v as List).cast<String>()};
    });
    // Datos de una versión anterior: había pendientes sin hora guardada.
    // Se toma la hora de ahora para que el aviso aparezca igual.
    if (p.campos.isNotEmpty && p._desde == null) {
      p._desde = DateTime.now().millisecondsSinceEpoch;
    }
    return p;
  }
}
