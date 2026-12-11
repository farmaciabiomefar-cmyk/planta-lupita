// Estado del modo sin internet: solo existe en la versión web (las apps
// instaladas ya traen todo dentro).
export 'sin_conexion_otro.dart'
    if (dart.library.js_interop) 'sin_conexion_web.dart';
