import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../data/negocio.dart';
import 'firebase_config.dart';

/// Sincroniza los datos entre todos los equipos de la planta con Firestore.
///
/// - Cada cambio se guarda primero en el equipo; Firestore lo envía solo
///   cuando hay datos móviles o WiFi (persistencia sin conexión).
/// - Los cambios de otros equipos llegan por escuchas en tiempo real.
/// - Nada se borra: cada dato es un documento que solo se crea o actualiza.
class Sincronizador {
  Sincronizador(this._negocio, this._alCambiar);

  Negocio Function() _negocio;
  final void Function({required bool desdeServidor}) _alCambiar;

  final _firmas = <String, String>{};
  final _pendientes = <String, bool>{};
  final _escuchas = <StreamSubscription<Object?>>[];
  FirebaseFirestore? _db;

  bool listo = false;
  String? error;

  int get porEnviar => _pendientes.values.where((v) => v).length;

  static Future<bool> iniciarFirebase() async {
    if (!FirebaseConfig.configurado) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: FirebaseConfig.opciones);
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      return true;
    } catch (e) {
      debugPrint('Firebase no inició: $e');
      return false;
    }
  }

  static bool get equipoConectado =>
      Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;

  /// Primera sincronización: si este equipo es nuevo y el servidor ya tiene
  /// datos, toma los del servidor; luego envía lo local y escucha cambios.
  Future<void> empezar({required void Function(Negocio) reemplazar}) async {
    final db = _db = FirebaseFirestore.instance;
    try {
      final servidor = <String, Map<String, dynamic>>{};
      for (final col in Negocio.colecciones) {
        final q = await db.collection(col).get();
        for (final d in q.docs) {
          servidor['$col/${d.id}'] = d.data();
        }
      }
      if (servidor.isNotEmpty && _negocio().esNuevo) {
        final n = Negocio();
        servidor.forEach((k, v) {
          final p = k.split('/');
          n.aplicarRemoto(p[0], p[1], v);
        });
        if (n.usuarios.isNotEmpty) reemplazar(n);
      } else {
        servidor.forEach((k, v) {
          final p = k.split('/');
          final local = _negocio().documentos()[k];
          if (local == null) _negocio().aplicarRemoto(p[0], p[1], v);
        });
      }
      for (final e in servidor.entries) {
        _firmas[e.key] = _firma(e.value);
      }
      _alCambiar(desdeServidor: true);
      enviar();
      for (final col in Negocio.colecciones) {
        _escuchas.add(
          db
              .collection(col)
              .snapshots(includeMetadataChanges: true)
              .listen((q) => _recibir(col, q), onError: _fallo),
        );
      }
      listo = true;
      error = null;
    } catch (e) {
      _fallo(e);
    }
  }

  void _fallo(Object e) {
    error = 'No se pudo sincronizar: $e';
    debugPrint(error);
    _alCambiar(desdeServidor: true);
  }

  void _recibir(String col, QuerySnapshot<Map<String, dynamic>> q) {
    var cambio = false;
    for (final d in q.docs) {
      final clave = '$col/${d.id}';
      _pendientes[clave] = d.metadata.hasPendingWrites;
      final datos = d.data();
      final firma = _firma(datos);
      if (_firmas[clave] == firma) continue;
      _firmas[clave] = firma;
      if (d.metadata.hasPendingWrites) continue; // es un cambio propio
      _negocio().aplicarRemoto(col, d.id, datos);
      cambio = true;
    }
    _alCambiar(desdeServidor: cambio);
  }

  /// Envía los documentos que cambiaron en este equipo.
  void enviar() {
    final db = _db;
    if (db == null) return;
    for (final e in _negocio().documentos().entries) {
      final firma = _firma(e.value);
      if (_firmas[e.key] == firma) continue;
      _firmas[e.key] = firma;
      _pendientes[e.key] = true;
      final p = e.key.split('/');
      db.collection(p[0]).doc(p[1]).set(e.value).catchError(_fallo);
    }
  }

  void cambiarNegocio(Negocio Function() n) => _negocio = n;

  Future<void> detener() async {
    for (final s in _escuchas) {
      await s.cancel();
    }
    _escuchas.clear();
  }

  static String _firma(Map<String, Object?> datos) =>
      jsonEncode(_ordenar(datos));

  static Object? _ordenar(Object? v) {
    if (v is Map) {
      final claves = v.keys.map((k) => k.toString()).toList()..sort();
      return {for (final k in claves) k: _ordenar(v[k])};
    }
    if (v is List) return v.map(_ordenar).toList();
    if (v is num) return v.toDouble();
    return v;
  }
}
