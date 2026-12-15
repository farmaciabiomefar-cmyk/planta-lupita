import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../data/negocio.dart';
import '../data/pendientes.dart';
import 'firebase_config.dart';

/// Sincroniza los datos entre todos los equipos de la planta con Firestore.
///
/// - Cada acción local marca, campo por campo, qué cambió (`Pendientes`).
///   Esa lista se guarda en el equipo y sobrevive a reinicios.
/// - Solo se envían los campos cambiados (escritura con merge), así dos
///   equipos que cambian campos distintos de un mismo pedido no se pisan.
/// - Lo que llega de otros equipos se aplica sin tocar los campos locales
///   que todavía no se enviaron.
/// - Nada se borra: los documentos solo se crean o actualizan.
class Sincronizador {
  Sincronizador({
    required Negocio Function() negocio,
    required this.pendientes,
    this.alReiniciar,
    required void Function() guardar,
    required void Function() avisar,
    required void Function(String id) alQuitarSemilla,
    FirebaseFirestore? db,
  }) : _dbInyectada = db,
       _negocio = negocio,
       _guardar = guardar,
       _avisar = avisar,
       _alQuitarSemilla = alQuitarSemilla;

  final Negocio Function() _negocio;
  final Pendientes pendientes;

  /// Se llama cuando la planta reinició sus datos (config/reinicio): el
  /// equipo debe dejar sus datos locales vacíos para bajar todo de nuevo.
  final void Function(String id)? alReiniciar;

  /// Lo que un reinicio de la planta conserva.
  static const _seConservan = {'usuarios', 'clientes', 'config'};

  /// Margen por si el reloj de un celular está un poco atrasado: lo creado
  /// hasta 2 horas antes del reinicio se trata como nuevo (no se pierde).
  static const _margenReloj = Duration(hours: 2);

  /// Fecha de creación de un registro (pedidos y cobros tienen "creado";
  /// el historial, "cuando").
  static DateTime? _creadoDe(Map<String, Object?> doc) =>
      DateTime.tryParse('${doc['creado'] ?? doc['cuando'] ?? ''}');

  /// ¿Es un registro borrado en el reinicio que alguien volvió a subir (por
  /// ejemplo, un celular que todavía tenía la app vieja)? Se ignora.
  bool _borradoEnReinicio(String col, String id, Map<String, Object?> doc) {
    final cuando = pendientes.reinicioCuando;
    if (cuando == null || _seConservan.contains(col)) return false;
    if (pendientes.reinicioConservados.contains('$col/$id')) return false;
    final t = _creadoDe(doc);
    return t == null || t.isBefore(cuando.subtract(_margenReloj));
  }

  /// Deja el equipo listo para bajar todo de nuevo tras un reinicio: sin
  /// los datos viejos (ya se borraron en la planta) ni marcas.
  ///
  /// Lo que este equipo tenía sin enviar NO se pierde si sigue valiendo:
  /// - lo registrado DESPUÉS del reinicio ([cuando]), por ejemplo ventas
  ///   hechas sin señal;
  /// - cambios a lo que la planta conserva (clientes, usuarios, ajustes),
  ///   como un teléfono de cliente corregido sin señal.
  /// Se rescata en los datos nuevos con sus mismos campos pendientes y se
  /// envía en cuanto haya señal.
  void _reiniciar(String id, DateTime? cuando, [List<Object?>? conservados]) {
    final viejo = _negocio();
    final rescatar = <String, Map<String, Object?>>{};
    final campos = <String, Set<String>>{};
    // Un equipo que nunca terminó de conectarse tiene datos de ejemplo
    // (usuario inicial, precios por defecto): eso no se rescata. Lo que
    // registró de verdad después del reinicio, sí.
    final conectado = pendientes.yaSincronizo;
    final semilla = 'usuarios/${viejo.semillaId}';
    for (final e in pendientes.campos.entries) {
      if (!conectado && (e.key == semilla || e.key.startsWith('config/'))) {
        continue;
      }
      final doc = viejo.documento(e.key);
      if (doc == null) continue;
      final coleccion = e.key.split('/').first;
      final t = _creadoDe(doc);
      final nuevoDespues =
          cuando != null &&
          t != null &&
          t.isAfter(cuando.subtract(_margenReloj));
      // Un cliente eliminado sin señal (la baja sigue pendiente) también
      // se rescata, para no deshacer esa baja. Los eliminados de antes ya se
      // borraron en la planta.
      final bajaPendiente =
          doc['eliminado'] == true && e.value.contains('eliminado');
      final seConserva =
          conectado &&
          _seConservan.contains(coleccion) &&
          (doc['eliminado'] != true || bajaPendiente);
      // Lo que el reinicio dejó a propósito también recibe sus cambios.
      final conservadoAdrede = (conservados ?? const []).contains(e.key);
      if (nuevoDespues || seConserva || conservadoAdrede) {
        rescatar[e.key] = doc;
        campos[e.key] = {...e.value};
      }
    }
    pendientes
      ..campos.clear()
      ..marcas.clear()
      ..yaSincronizo = true
      ..reinicio = id
      ..reinicioCuando = cuando;
    pendientes.reinicioConservados
      ..clear()
      ..addAll(conservados?.whereType<String>() ?? const <String>[]);
    alReiniciar?.call(id);
    final nuevo = _negocio();
    // Primero lo que otros usan (clientes antes que pedidos y cobros).
    const orden = Negocio.colecciones;
    final claves = rescatar.keys.toList()
      ..sort(
        (a, b) => orden
            .indexOf(a.split('/').first)
            .compareTo(orden.indexOf(b.split('/').first)),
      );
    for (final clave in claves) {
      final p = clave.split('/');
      final doc = rescatar[clave]!;
      // Un cobro de un pedido que ya no existe (se borró en el reinicio)
      // quedaría suelto: no se rescata.
      final pedidoId = doc['pedidoId'];
      final cons = conservados ?? const [];
      if (p[0] == 'pagos' &&
          pedidoId is String &&
          nuevo.pedido(pedidoId) == null &&
          !cons.contains('pedidos/$pedidoId') &&
          !cons.contains(clave)) {
        continue;
      }
      try {
        nuevo.aplicarRemoto(p[0], p[1], doc);
        pendientes
          ..marcarCompleto(clave)
          ..campos[clave] = campos[clave]!;
      } catch (_) {
        // Un registro que no se puede leer no detiene el rescate.
      }
    }
    _guardar();
  }

  final void Function() _guardar;
  final void Function() _avisar;
  final void Function(String id) _alQuitarSemilla;

  /// Base de datos para pruebas (si no, la de Firebase).
  final FirebaseFirestore? _dbInyectada;

  /// Campo con la hora del servidor de la última escritura de cada
  /// documento: permite pedir solo lo que cambió.
  static const campoMarca = '_mod';

  /// Se vuelve a pedir un poco antes de la marca, por seguridad (cuesta
  /// pocas lecturas y cubre escrituras que se confirmaron casi a la vez).
  static const _margen = Duration(minutes: 10);

  /// Consulta de una colección: todo, la primera vez en este equipo; luego,
  /// solo lo que cambió desde la última marca recibida.
  Query<Map<String, dynamic>> _consulta(FirebaseFirestore db, String col) {
    final m = pendientes.marcas[col];
    final q = db.collection(col);
    if (m == null) return q;
    return q.where(
      campoMarca,
      isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(
        m - _margen.inMilliseconds,
      ),
    );
  }

  /// Datos de un documento del servidor sin la marca, y la marca aparte.
  /// La marca se anota en [marcas] (por defecto, las del equipo); quien
  /// descarga varias colecciones las anota aparte y solo las pasa al
  /// equipo después de aplicar todos los datos.
  Map<String, dynamic> _sinMarca(
    String col,
    Map<String, dynamic> datos, [
    Map<String, int>? marcas,
  ]) {
    final destino = marcas ?? pendientes.marcas;
    final copia = Map<String, dynamic>.of(datos);
    final marca = copia.remove(campoMarca);
    if (marca is Timestamp) {
      final ms = marca.millisecondsSinceEpoch;
      if (ms > (destino[col] ?? pendientes.marcas[col] ?? 0)) {
        destino[col] = ms;
      }
    }
    return copia;
  }

  final _escuchas = <StreamSubscription<Object?>>[];
  final _enVuelo = <String, String>{};
  FirebaseFirestore? _db;

  bool listo = false;
  bool _yaSincronizabaAntes = true;
  String? error;

  int get porEnviar => pendientes.cantidad;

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

  /// Al abrir la app, la sesión del equipo se recupera de lo guardado (no
  /// necesita internet), pero en la web tarda un instante: se espera un
  /// poco antes de decidir que el equipo no está conectado.
  static Future<bool> equipoConectadoAlAbrir() async {
    if (Firebase.apps.isEmpty) return false;
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return true;
    try {
      final u = await auth.authStateChanges().first.timeout(
        const Duration(seconds: 5),
      );
      return u != null;
    } catch (_) {
      return auth.currentUser != null;
    }
  }

  Future<void> empezar() async {
    final db = _db = _dbInyectada ?? FirebaseFirestore.instance;
    try {
      // ¿La planta reinició sus datos? Se revisa ANTES de todo: si no, este
      // equipo volvería a subir los datos viejos que tiene guardados.
      final r = await db
          .collection('config')
          .doc('reinicio')
          .get(const GetOptions(source: Source.server));
      final rid = r.data()?['id'];
      if (rid is String && rid != pendientes.reinicio) {
        _reiniciar(
          rid,
          DateTime.tryParse('${r.data()?['cuando'] ?? ''}'),
          r.data()?['conservados'] as List<Object?>?,
        );
      }
    } catch (e) {
      _fallo(e);
      return;
    }
    final n = _negocio();
    try {
      // La primera vez en este equipo se baja todo una sola vez; después,
      // solo lo que cambió (muchas menos lecturas del servidor).
      final completa =
          !pendientes.yaSincronizo ||
          Negocio.colecciones.any((c) => !pendientes.marcas.containsKey(c));
      final servidor = <String, Map<String, dynamic>>{};
      // Marcas nuevas: se pasan al equipo solo cuando todo está aplicado (si
      // la conexión se corta a mitad, se vuelve a pedir desde la anterior).
      final nuevas = <String, int>{};
      for (final col in Negocio.colecciones) {
        // Del servidor (sin señal falla al instante y se reintenta luego;
        // mientras tanto se trabaja con lo guardado en el equipo).
        final q = await (completa ? db.collection(col) : _consulta(db, col))
            .get(const GetOptions(source: Source.server));
        for (final d in q.docs) {
          final datos = _sinMarca(col, d.data(), nuevas);
          if (_borradoEnReinicio(col, d.id, datos)) continue;
          servidor['$col/${d.id}'] = datos;
        }
      }

      _yaSincronizabaAntes = pendientes.yaSincronizo;
      if (!pendientes.yaSincronizo) {
        // Primera conexión de este equipo: si la planta ya tiene dueño,
        // el usuario semilla de este equipo no se comparte.
        final hayDueno = servidor.entries.any(
          (e) => e.key.startsWith('usuarios/') && e.value['rol'] == 'dueno',
        );
        if (hayDueno) {
          final quitado = n.quitarSemilla();
          if (quitado != null) {
            pendientes.campos.remove('usuarios/$quitado');
            _alQuitarSemilla(quitado);
          }
        }
        pendientes.yaSincronizo = true;
      }

      // Lo del servidor se aplica respetando los cambios locales pendientes.
      // En la primera conexión, si un dato de este equipo era distinto, su
      // valor anterior queda guardado en el historial (nada se pierde).
      final primera = !_yaSincronizabaAntes;
      final conservados = <String, String>{};
      servidor.forEach((clave, remoto) {
        final p = clave.split('/');
        final local = n.documento(clave);
        final unido = pendientes.fusionar(clave, remoto, local);
        if (primera &&
            local != null &&
            p[0] != 'historial' &&
            _firma(unido) != _firma(local)) {
          conservados[clave] = jsonEncode(local);
        }
        n.aplicarRemoto(p[0], p[1], unido);
      });
      conservados.forEach((clave, antes) {
        n.anotarRespaldo(clave, antes, n.documento(clave));
      });
      // Ya aplicado todo: ahora sí avanzan las marcas.
      for (final col in Negocio.colecciones) {
        final m = nuevas[col];
        final actual = pendientes.marcas[col];
        if (m != null && (actual == null || m > actual)) {
          pendientes.marcas[col] = m;
        }
        // Documentos viejos sin marca: desde el comienzo de las marcas.
        pendientes.marcas.putIfAbsent(col, () => 0);
      }

      // Lo que solo existe en este equipo se sube completo (solo se sabe
      // cuando se bajó todo).
      if (completa) {
        for (final clave in n.documentos().keys) {
          if (!servidor.containsKey(clave)) pendientes.marcarCompleto(clave);
        }
      }

      _guardar();
      enviar();
      _escuchar(db);
      // Las escuchas se renuevan con la marca más reciente: si el equipo
      // pasa mucho tiempo sin señal, al volver solo pide lo nuevo.
      _renovar?.cancel();
      _renovar = Timer.periodic(const Duration(minutes: 30), (_) {
        final d = _db;
        if (d != null && listo) _escuchar(d);
      });
      listo = true;
      error = null;
      _avisar();
    } catch (e) {
      _fallo(e);
    }
  }

  Timer? _reintento;
  Timer? _renovar;

  /// (Re)crea las escuchas de todas las colecciones con la marca actual.
  void _escuchar(FirebaseFirestore db) {
    for (final s in _escuchas) {
      s.cancel();
    }
    _escuchas.clear();
    for (final col in Negocio.colecciones) {
      _escuchas.add(
        _consulta(db, col)
            .snapshots(includeMetadataChanges: true)
            .listen((q) => _recibir(col, q), onError: _fallo),
      );
    }
  }

  /// Botón Actualizar: envía lo pendiente y trae del servidor lo de los
  /// demás equipos. Si la conexión inicial había fallado, la reintenta ya.
  /// Devuelve true solo si el servidor respondió (hay internet).
  Future<bool> actualizar() async {
    if (!listo) {
      _reintento?.cancel();
      _reintento = null;
      await empezar();
      return listo;
    }
    final db = _db;
    if (db == null) return false;
    try {
      enviar();
      for (final col in Negocio.colecciones) {
        final q = await _consulta(db, col)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 20));
        _recibir(col, q);
        // Llegó un reinicio de la planta: ya se está bajando todo de nuevo.
        if (!listo) return true;
      }
      _escuchar(db); // con la marca recién actualizada
      error = null;
      _avisar();
      return true;
    } catch (e) {
      _fallo(e);
      return false;
    }
  }

  void _fallo(Object e) {
    final texto = '$e'.toLowerCase();
    error =
        texto.contains('offline') ||
            texto.contains('unavailable') ||
            texto.contains('network')
        ? 'Sin conexión. Todo se guarda en este equipo y se enviará solo '
              'cuando haya internet.'
        : 'No se pudo sincronizar: $e';
    debugPrint(error);
    _avisar();
    // Si la conexión inicial falló, se reintenta sola cada 30 segundos.
    if (!listo && _reintento == null) {
      _reintento = Timer(const Duration(seconds: 30), () {
        _reintento = null;
        if (!listo) empezar();
      });
    }
  }

  void _recibir(String col, QuerySnapshot<Map<String, dynamic>> q) {
    final n = _negocio();
    var cambio = false;
    final marcaAntes = pendientes.marcas[col];
    final nuevas = <String, int>{};
    for (final c in q.docChanges) {
      final d = c.doc;
      if (d.metadata.hasPendingWrites) continue; // es un cambio propio
      final crudo = d.data();
      if (crudo == null) continue;
      if (col == 'config' && d.id == 'reinicio') {
        // Reinicio de la planta mientras la app está abierta: se limpia el
        // equipo y se vuelve a empezar (bajando todo de nuevo).
        final id = crudo['id'];
        if (id is String && id != pendientes.reinicio) {
          for (final e in _escuchas) {
            e.cancel();
          }
          _escuchas.clear();
          // Si la bajada que sigue falla, que se reintente sola.
          listo = false;
          _reiniciar(
            id,
            DateTime.tryParse('${crudo['cuando'] ?? ''}'),
            crudo['conservados'] as List<Object?>?,
          );
          unawaited(empezar());
          return;
        }
        continue;
      }
      final datos = _sinMarca(col, crudo, nuevas);
      if (_borradoEnReinicio(col, d.id, datos)) continue;
      final clave = '$col/${d.id}';
      final local = n.documento(clave);
      final unido = pendientes.fusionar(clave, datos, local);
      if (local != null && _firma(unido) == _firma(local)) continue;
      n.aplicarRemoto(col, d.id, unido);
      cambio = true;
    }
    // La marca avanza recién después de aplicar todo lo recibido.
    final m = nuevas[col];
    if (m != null && m > (pendientes.marcas[col] ?? 0)) {
      pendientes.marcas[col] = m;
    }
    // También se guarda si avanzó la marca, para no volver a pedirlo.
    if (cambio || pendientes.marcas[col] != marcaAntes) _guardar();
    _avisar();
  }

  /// Envía los campos pendientes. Al confirmarse en el servidor, se limpian.
  void enviar() {
    final db = _db;
    if (db == null) return;
    final n = _negocio();
    for (final clave in List.of(pendientes.campos.keys)) {
      final local = n.documento(clave);
      if (local == null) {
        pendientes.campos.remove(clave);
        continue;
      }
      final datos = pendientes.porEnviar(clave, local);
      final firma = _firma(datos);
      if (_enVuelo[clave] == firma) continue;
      _enVuelo[clave] = firma;
      final p = clave.split('/');
      db
          .collection(p[0])
          .doc(p[1])
          .set({
            ...datos,
            campoMarca: FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .then((_) {
            if (_enVuelo[clave] == firma) _enVuelo.remove(clave);
            pendientes.confirmar(clave, datos, _negocio().documento(clave));
            _guardar();
            _avisar();
          })
          .catchError((Object e) {
            _enVuelo.remove(clave);
            _fallo(e);
          });
    }
  }

  Future<void> detener() async {
    _reintento?.cancel();
    _renovar?.cancel();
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
