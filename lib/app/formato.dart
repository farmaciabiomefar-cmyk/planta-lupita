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
