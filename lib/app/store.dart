import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'plataforma/almacen.dart';

import '../data/modelos.dart';
import '../data/negocio.dart';
import '../data/pendientes.dart';
import '../data/respaldo.dart';
import 'firebase_config.dart';
import 'sync.dart';

/// Estado de la app. Guarda todo en el equipo al instante (funciona sin
/// internet) y, si el equipo está conectado a la cuenta de la planta,
/// sincroniza con los demás equipos por Firebase.
class AppStore extends ChangeNotifier {
  AppStore._(this._prefs, this.negocio);

  static const _clave = 'planta_lupita_datos_v1';

  final Almacen _prefs;
  Negocio negocio;

  /// Usuario con la sesión abierta y el rol con el que entró.
  Usuario? get actual => _actual;
  set actual(Usuario? u) {
    _actual = u;
    _rolAlEntrar = u?.rol;
  }

  Usuario? _actual;
  Rol? _rolAlEntrar;

  /// Si otro equipo desactivó al usuario o le cambió el rol, su sesión ya
  /// no vale: se cierra y no puede registrar nada más.
  bool get sesionValida {
    final u = _actual;
    return u != null && u.activo && u.rol == _rolAlEntrar;
  }

  Sincronizador? _sync;

  /// Verdadero si la app tiene los datos del proyecto de Firebase.
  bool firebaseDisponible = false;

  /// Cambios guardados en este equipo que aún no se enviaron al servidor.
  int get porEnviar => _sync?.porEnviar ?? 0;

  /// Desde cuándo hay cambios sin enviar (null si todo está enviado o el
  /// equipo trabaja sin servidor).
  DateTime? get sinEnviarDesde =>
      _sync == null ? null : pendientes.sinEnviarDesde;

  /// Texto del SMS de respaldo con lo que falta enviar (null si nada).
  String? textoRespaldo() => crearRespaldo(
    negocio,
    pendientes,
    quien: actual?.nombre ?? 'Equipo sin sesión',
  );

  /// Aplica el respaldo pegado. Devuelve cuántos registros se aplicaron.
  /// Lanza [FormatException] si el código está dañado o no hay permiso.
  int recuperarRespaldo(Respaldo r) {
    if (!puedeRecuperarRespaldo(actual) || !sesionValida) {
      throw const FormatException('Tu usuario no puede recuperar respaldos.');
    }
    if (debeCambiarPin) {
      throw const FormatException('Primero elige tu PIN.');
    }
    final antes = negocio.documentos();
    // Si falla, lanza antes de cambiar nada.
    final n = negocio.recuperarRespaldo(
      uid,
      r.quien,
      r.docs,
      completos: r.completos,
    );
    pendientes.marcar(antes, negocio.documentos());
    // Todo lo del respaldo se envía, aunque este equipo ya tuviera el mismo
    // valor (puede ser un valor viejo que el servidor ya no tiene).
    for (final e in r.docs.entries) {
      if (r.completos.contains(e.key)) {
        pendientes.marcarCompleto(e.key);
      } else {
        pendientes.marcarCampos(e.key, e.value.keys.where((k) => k != 'id'));
      }
    }
    notifyListeners();
    _guardarLocal();
    _sync?.enviar();
    return n;
  }

  /// Verdadero si este equipo sincroniza con los demás.
  bool get servidorConfigurado => _sync != null;

  String? get errorSync => _sync?.error;

  /// El equipo debe conectarse a la cuenta de la planta antes de usarse.
  bool get debeConectarse =>
      firebaseDisponible && _sync == null && !_modoLocalElegido;
  bool _modoLocalElegido = false;

  static Future<AppStore> cargar() async {
    final prefs = await Almacen.abrir([_clave, _clavePendientes]);
    final texto = prefs.leer(_clave);
    Negocio n;
    String? aviso;
    try {
      n = texto == null ? Negocio.inicial() : Negocio.desdeJson(texto);
    } catch (_) {
      // Nunca se pierden datos: se guarda una copia exacta de lo que no se
      // pudo leer antes de empezar con datos nuevos.
      final copia = '$_respaldo${DateTime.now().millisecondsSinceEpoch}';
      prefs.escribir(copia, texto!);
      n = Negocio.inicial();
      aviso =
          'No se pudieron leer los datos guardados. Se guardó una copia de '
          'respaldo ($copia) para recuperarlos; avisa al dueño.';
    }
    final store = AppStore._(prefs, n)..avisoCarga = aviso;
    prefs.alCambiar = store.notifyListeners;
    try {
      final ps = prefs.leer(_clavePendientes);
      if (ps != null) {
        store.pendientes = Pendientes.fromJson(
          jsonDecode(ps) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      // Si no se puede leer, todo lo local se volverá a enviar completo.
      store.pendientes = Pendientes();
    }
    if (aviso != null) {
      // Los datos del equipo se reiniciaron: hay que volver a bajar todo
      // del servidor (no solo lo nuevo), como un equipo recién conectado.
      store.pendientes
        ..marcas.clear()
        ..yaSincronizo = false;
    }
    if (FirebaseConfig.configurado) {
      // Si Firebase tarda (señal lenta), la app abre igual con lo guardado
      // en el equipo y la sincronización empieza sola cuando termine.
      final inicio = Sincronizador.iniciarFirebase();
      final listo = await Future.any<bool?>([
        inicio,
        Future<bool?>.delayed(const Duration(seconds: 8)),
      ]);
      if (listo == null) {
        unawaited(
          inicio.then((ok) {
            if (ok) store._firebaseListo();
          }),
        );
      } else if (listo) {
        await store._firebaseListo();
      }
    }
    return store;
  }

  /// Firebase ya inició: si el equipo está conectado, empieza a sincronizar
  /// por detrás (sin señal, se reintenta cada 30 segundos).
  Future<void> _firebaseListo() async {
    firebaseDisponible = true;
    if (_sync == null && await Sincronizador.equipoConectadoAlAbrir()) {
      unawaited(_empezarSync());
    } else if (_sync == null) {
      // La sesión guardada del equipo puede llegar más tarde: en cuanto
      // llegue, se empieza a sincronizar sin que nadie haga nada.
      _esperaSesion ??= FirebaseAuth.instance.authStateChanges().listen((u) {
        if (u != null && _sync == null) {
          _esperaSesion?.cancel();
          _esperaSesion = null;
          unawaited(_empezarSync());
        }
      });
    }
    notifyListeners();
  }

  StreamSubscription<User?>? _esperaSesion;

  /// Arranca la sincronización una sola vez, la pida quien la pida
  /// (apertura, sesión recuperada tarde o 'Conectar este equipo').
  Future<void> _empezarSync() => _inicioSync ??= _crearSync();
  Future<void>? _inicioSync;

  Future<void> _crearSync() async {
    _esperaSesion?.cancel();
    _esperaSesion = null;
    final s = Sincronizador(
      negocio: () => negocio,
      pendientes: pendientes,
      guardar: _guardarLocal,
      avisar: notifyListeners,
      alQuitarSemilla: (id) {
        if (actual?.id == id) actual = null;
      },
    );
    _sync = s;
    await s.empezar();
    notifyListeners();
  }

  /// Conecta este equipo a la cuenta de la planta. Devuelve un error o null.
  Future<String?> conectarEquipo(String correo, String clave) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: correo.trim(),
        password: clave,
      );
    } on FirebaseAuthException catch (e) {
      return switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Correo o clave incorrectos',
        'network-request-failed' =>
          'Sin internet. Conecta el equipo una vez con datos o WiFi.',
        _ => 'No se pudo conectar (${e.code})',
      };
    }
    await _empezarSync();
    return errorSync;
  }

  /// Usar este equipo sin sincronizar (por ejemplo, para probar).
  void usarModoLocal() {
    _modoLocalElegido = true;
    notifyListeners();
  }

  static const _clavePendientes = 'planta_lupita_pendientes_v1';

  /// Cambios hechos en este equipo y aún no confirmados por el servidor.
  Pendientes pendientes = Pendientes();

  void _guardarLocal() {
    _prefs.escribir(_clave, negocio.serializar());
    _prefs.escribir(_clavePendientes, jsonEncode(pendientes.toJson()));
  }

  static const _respaldo = 'planta_lupita_respaldo_';

  /// Mensaje para mostrar si hubo un problema al leer los datos.
  String? avisoCarga;

  String get uid => actual?.id ?? '';

  /// Si no se pudo guardar en el equipo (por ejemplo, sin espacio).
  String? get errorGuardado => _prefs.error;

  bool get esDueno =>
      actual?.rol == Rol.dueno || actual?.rol == Rol.mantenimiento;

  /// Mantenimiento: marca todos los datos para volver a enviarlos completos.
  /// Reintenta ya el envío de los cambios pendientes de este equipo.
  /// Solo envía campos realmente modificados aquí, para no pisar con datos
  /// viejos lo que otro equipo cambió mientras este estaba sin conexión.
  void reintentarEnvio() {
    _sync?.enviar();
    notifyListeners();
  }

  /// Envía lo pendiente y trae lo de los demás equipos desde el servidor.
  /// true = el servidor respondió; false = sin conexión (o equipo sin
  /// conectar); null = este equipo trabaja solo, sin servidor.
  Future<bool?> actualizarDatos() async {
    final s = _sync;
    if (s == null) return firebaseDisponible ? false : null;
    final ok = await s.actualizar();
    notifyListeners();
    return ok;
  }

  /// Ejecuta un cambio, lo guarda en el teléfono y avisa a las pantallas.
  /// El usuario activo tiene que elegir su PIN antes de seguir trabajando.
  bool get debeCambiarPin {
    final u = actual;
    return u != null && negocio.debeCambiarPin(u);
  }

  /// Única acción permitida mientras [debeCambiarPin].
  void cambiarMiPin(String nuevo) {
    final u = actual;
    if (u == null) return;
    _aplicar((n) => n.cambiarMiPin(u, nuevo));
  }

  void hacer(void Function(Negocio n) accion) {
    // Si otro equipo restableció el PIN, ninguna pantalla abierta puede
    // seguir registrando cambios hasta elegir uno nuevo.
    if (debeCambiarPin || !sesionValida) return;
    _aplicar(accion);
  }

  void _aplicar(void Function(Negocio n) accion) {
    final antes = negocio.documentos();
    accion(negocio);
    pendientes.marcar(antes, negocio.documentos());
    notifyListeners();
    _guardarLocal();
    _sync?.enviar();
  }

  bool entrar(String usuarioId, String pin) {
    final u = negocio.login(usuarioId, pin);
    if (u == null) return false;
    actual = u;
    notifyListeners();
    return true;
  }

  void salir() {
    actual = null;
    notifyListeners();
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Para usar en botones y acciones (fuera de build).
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
