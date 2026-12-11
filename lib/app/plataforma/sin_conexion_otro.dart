import 'estado_sin_conexion.dart';

export 'estado_sin_conexion.dart';

/// Fuera de la web la app ya está instalada: siempre lista sin internet.
Future<EstadoSinConexion?> estadoSinConexion() async => null;
