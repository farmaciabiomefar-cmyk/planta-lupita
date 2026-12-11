import 'dart:async';
import 'dart:js_interop';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

@JS('lupitaUnicaPestana')
external JSFunction? get _funcionUnicaPestana;

/// true si esta es la única pestaña de la app (o el navegador no permite
/// saberlo).
Future<bool> _unicaPestana() async {
  final f = _funcionUnicaPestana;
  if (f == null) return true;
  try {
    final r = await (f.callAsFunction() as JSPromise<JSBoolean>).toDart.timeout(
      const Duration(seconds: 5),
    );
    return r.toDart;
  } catch (_) {
    return true;
  }
}

const _base = 'planta_lupita';
const _tabla = 'datos';

/// Almacén de textos en IndexedDB. Lee todo al abrir (queda en memoria) y
/// escribe por detrás, siempre la última versión de cada clave.
class Almacen {
  Almacen._(this._db, this._prefs);

  final web.IDBDatabase? _db;
  final SharedPreferences _prefs;
  final _memoria = <String, String>{};
  final _porEscribir = <String, String>{};
  var _escribiendo = false;

  /// Último error al guardar (null si todo bien). Al cambiar, avisa.
  String? get error => _error;
  set error(String? e) {
    if (e == _error) return;
    _error = e;
    alCambiar?.call();
  }

  String? _error;

  /// Se llama cuando el estado de guardado cambia (para avisar a pantallas).
  void Function()? alCambiar;

  static const _usaIdb = 'planta_lupita_usa_indexeddb';

  static Future<Almacen> abrir(List<String> claves) async {
    if (!await _unicaPestana()) {
      throw StateError(
        'La app ya está abierta en otra pestaña o ventana de este equipo. '
        'Ciérrala y usa una sola, para no guardar una encima de la otra.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    web.IDBDatabase? db;
    for (var intento = 0; intento < 3 && db == null; intento++) {
      try {
        db = await _abrirDb().timeout(const Duration(seconds: 10));
      } catch (_) {
        db = null;
      }
    }
    if (db == null && prefs.getBool(_usaIdb) == true) {
      // Los datos de este equipo están en IndexedDB: nunca se abre vacío ni
      // con una copia vieja; se pide volver a abrir la app.
      throw StateError(
        'No se pudieron abrir los datos guardados en este equipo. Cierra '
        'la app por completo y vuelve a abrirla. No se perdió nada.',
      );
    }
    // Sin IndexedDB desde siempre (navegador sin soporte): almacenamiento
    // simple. Con IndexedDB: se marca antes de migrar.
    if (db != null) await prefs.setBool(_usaIdb, true);
    final a = Almacen._(db, prefs);
    for (final k in claves) {
      String? v;
      if (db != null) {
        try {
          v = await _leer(db, k);
        } catch (_) {
          // Nunca se confunde un error de lectura con "no hay datos".
          throw StateError(
            'No se pudieron leer los datos guardados en este equipo. Cierra '
            'la app por completo y vuelve a abrirla. No se perdió nada.',
          );
        }
      }
      // Migración: lo que estaba en el almacenamiento simple pasa a IndexedDB.
      final viejo = prefs.getString(k);
      if (v == null && viejo != null) {
        v = viejo;
        if (db != null) {
          try {
            await _escribir(db, k, viejo);
            await prefs.remove(k);
          } catch (_) {}
        }
      }
      if (v != null) a._memoria[k] = v;
    }
    return a;
  }

  String? leer(String clave) => _memoria[clave] ?? _prefs.getString(clave);

  void escribir(String clave, String valor) {
    _memoria[clave] = valor;
    final db = _db;
    if (db == null) {
      _prefs
          .setString(clave, valor)
          .then(
            (ok) => _resultado(clave, ok ? null : 'sin espacio'),
            onError: (Object e) => _resultado(clave, '$e'),
          );
      return;
    }
    _porEscribir[clave] = valor;
    if (!_escribiendo) _vaciar(db);
  }

  /// Claves que no se pudieron guardar (con su error).
  final _fallidas = <String, String>{};

  Future<void> _vaciar(web.IDBDatabase db) async {
    _escribiendo = true;
    var fallo = false;
    try {
      while (_porEscribir.isNotEmpty) {
        final k = _porEscribir.keys.first;
        final v = _porEscribir.remove(k)!;
        try {
          await _escribir(db, k, v);
          _fallidas.remove(k);
        } catch (e) {
          _fallidas[k] = '$e';
          // Se vuelve a intentar con la versión más nueva de esa clave.
          _porEscribir.putIfAbsent(k, () => v);
          fallo = true;
          break;
        }
      }
    } finally {
      _escribiendo = false;
      error = _fallidas.isEmpty
          ? null
          : 'No se pudo guardar en este equipo: ${_fallidas.values.first}';
      if (fallo) {
        Timer(const Duration(seconds: 5), () {
          if (!_escribiendo && _porEscribir.isNotEmpty) _vaciar(db);
        });
      }
    }
  }

  static Future<web.IDBDatabase> _abrirDb() {
    final c = Completer<web.IDBDatabase>();
    final req = web.window.indexedDB.open(_base, 1);
    req.onupgradeneeded = ((web.Event _) {
      (req.result as web.IDBDatabase).createObjectStore(_tabla);
    }).toJS;
    req.onsuccess = ((web.Event _) {
      if (!c.isCompleted) c.complete(req.result as web.IDBDatabase);
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!c.isCompleted) c.completeError('No se pudo abrir IndexedDB');
    }).toJS;
    return c.future;
  }

  static Future<String?> _leer(web.IDBDatabase db, String k) {
    final c = Completer<String?>();
    final req = db
        .transaction(_tabla.toJS, 'readonly')
        .objectStore(_tabla)
        .get(k.toJS);
    req.onsuccess = ((web.Event _) {
      final r = req.result;
      c.complete(r == null ? null : (r as JSString).toDart);
    }).toJS;
    req.onerror = ((web.Event _) => c.completeError('lectura')).toJS;
    return c.future;
  }

  static Future<void> _escribir(web.IDBDatabase db, String k, String v) {
    final c = Completer<void>();
    final tx = db.transaction(_tabla.toJS, 'readwrite');
    tx.objectStore(_tabla).put(v.toJS, k.toJS);
    tx.oncomplete = ((web.Event _) => c.complete()).toJS;
    tx.onerror = ((web.Event _) {
      if (!c.isCompleted) c.completeError(tx.error?.message ?? 'escritura');
    }).toJS;
    tx.onabort = ((web.Event _) {
      if (!c.isCompleted) {
        c.completeError(tx.error?.message ?? 'escritura cancelada');
      }
    }).toJS;
    return c.future;
  }

  /// Claves que no se pudieron guardar. El aviso solo se quita cuando se
  /// guarda la misma clave que falló.
  final _fallidasSimple = <String, String>{};

  void _resultado(String clave, String? fallo) {
    if (fallo == null) {
      _fallidasSimple.remove(clave);
    } else {
      _fallidasSimple[clave] = fallo;
    }
    error = _fallidasSimple.isEmpty
        ? null
        : 'No se pudo guardar en este equipo: ${_fallidasSimple.values.first}';
  }
}
