import '../data/modelos.dart';
import '../data/negocio.dart';
import 'formato.dart';

/// Fecha y hora: DD/MM/AAAA HH:MM.
String fechaHora(DateTime d) => '${fechaCorta(fechaDe(d))} ${hora(d)}';

/// Lo último que pasó con un registro, en una línea corta:
/// "Cambio 10/12 07:15 · Luis" o "Agregado 09/12 20:48 · Ana" (con el año
/// solo si no es el actual). El detalle completo está en el Historial.
/// Vacío para registros antiguos que no guardaron estos datos.
String sello(Negocio n, Sellos r) {
  String corta(DateTime d) {
    final dia =
        '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}';
    final anio = d.year == DateTime.now().year ? '' : '/${d.year}';
    return '$dia$anio ${hora(d)}';
  }

  final cambio = r.modificado != null && r.modificado != r.creado;
  final cuando = cambio ? r.modificado : r.creado;
  if (cuando == null) return '';
  final quien = cambio ? r.modificadoPor : r.creadoPor;
  return '${cambio ? 'Cambio' : 'Agregado'} ${corta(cuando)}'
      '${quien == null ? '' : ' · ${n.nombreUsuario(quien)}'}';
}

/// Agrega el sello como segunda línea de un texto de lista.
String conSello(String texto, Negocio n, Sellos r) {
  final s = sello(n, r);
  if (s.isEmpty) return texto;
  return texto.isEmpty ? s : '$texto\n$s';
}
