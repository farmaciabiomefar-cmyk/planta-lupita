import 'dart:async';
import 'dart:js_interop';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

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

  /// Último error al guardar (null si todo bien).
  String? error;

  static Future<Almacen> abrir(List<String> claves) async {
    final prefs = await SharedPreferences.getInstance();
    web.IDBDatabase? db;
    try {
      db = await _abrirDb().timeout(const Duration(seconds: 10));
    } catch (_) {
      db = null; // sin IndexedDB (modo privado viejo): se usa lo simple
    }
    final a = Almacen._(db, prefs);
    for (final k in claves) {
      String? v;
      if (db != null) {
        try {
          v = await _leer(db, k);
        } catch (_) {}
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
            (ok) => error = ok ? null : 'No se pudo guardar en este equipo',
            onError: (Object e) =>
                error = 'No se pudo guardar en este equipo: $e',
          );
      return;
    }
    _porEscribir[clave] = valor;
    if (!_escribiendo) _vaciar(db);
  }

  Future<void> _vaciar(web.IDBDatabase db) async {
    _escribiendo = true;
    try {
      while (_porEscribir.isNotEmpty) {
        final k = _porEscribir.keys.first;
        final v = _porEscribir.remove(k)!;
        try {
          await _escribir(db, k, v);
          error = null;
        } catch (e) {
          error = 'No se pudo guardar en este equipo: $e';
        }
      }
    } finally {
      _escribiendo = false;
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
}
