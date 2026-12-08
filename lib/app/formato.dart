String dinero(double v) => '\$${v.toStringAsFixed(2)}';

String lb(double v) =>
    '${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)} lb';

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
