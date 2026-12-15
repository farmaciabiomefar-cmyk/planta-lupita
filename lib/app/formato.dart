import '../data/modelos.dart';

String dinero(double v) => '\$${v.toStringAsFixed(2)}';

/// Peso con hasta 2 decimales, sin ceros de sobra: 24 lb, 24.5 lb, 24.25 lb.
String lb(double v) {
  var t = v.toStringAsFixed(2);
  if (t.contains('.')) {
    t = t.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return '$t lb';
}

/// AAAA-MM-DD → DD/MM/AAAA
String fechaCorta(String f) {
  final p = f.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : f;
}

String hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Acepta coma o punto como decimal.
double? leerNumero(String s) => double.tryParse(s.replaceAll(',', '.').trim());

int? leerEntero(String s) => int.tryParse(s.trim());

/// Campo opcional: vacío = 0; mal escrito (por ejemplo "2..5") = null.
double? leerOpcional(String s) => s.trim().isEmpty ? 0 : leerNumero(s);

/// "Hoy · lunes 14/12/2026", "Ayer · domingo 13/12/2026" o
/// "viernes 11/12/2026", para encabezar las listas por día.
String diaConNombre(String f) {
  const dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  final d = DateTime.tryParse(f);
  if (d == null) return fechaCorta(f);
  final ahora = DateTime.now();
  final hoyTexto = fechaDe(ahora);
  final ayerTexto = fechaDe(ahora.subtract(const Duration(days: 1)));
  final nombre = '${dias[d.weekday - 1]} ${fechaCorta(f)}';
  if (f == hoyTexto) return 'Hoy · $nombre';
  if (f == ayerTexto) return 'Ayer · $nombre';
  return nombre[0].toUpperCase() + nombre.substring(1);
}
