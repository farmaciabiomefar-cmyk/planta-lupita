// Dónde se guardan los datos en el equipo. En la web se usa IndexedDB
// (mucha más capacidad que el almacenamiento simple del navegador, que se
// llenaría en unos dos meses de trabajo); en las apps instaladas, el
// almacenamiento normal del teléfono o la computadora.
export 'almacen_otro.dart' if (dart.library.js_interop) 'almacen_web.dart';
