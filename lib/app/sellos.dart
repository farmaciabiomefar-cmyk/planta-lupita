import '../data/modelos.dart';
import '../data/negocio.dart';
import 'formato.dart';

/// Fecha y hora: DD/MM/AAAA HH:MM.
String fechaHora(DateTime d) => '${fechaCorta(fechaDe(d))} ${hora(d)}';

/// "Agregado 09/12/2026 20:48 por Ana · Cambio 10/12/2026 07:15 por Luis".
/// Vacío para registros antiguos que no guardaron estos datos.
String sello(Negocio n, Sellos r) {
  final partes = <String>[
    if (r.creado != null)
      'Agregado ${fechaHora(r.creado!)}'
          '${r.creadoPor == null ? '' : ' por ${n.nombreUsuario(r.creadoPor)}'}',
    if (r.modificado != null && r.modificado != r.creado)
      'Cambio ${fechaHora(r.modificado!)}'
          '${r.modificadoPor == null ? '' : ' por ${n.nombreUsuario(r.modificadoPor)}'}',
  ];
  return partes.join(' · ');
}

/// Agrega el sello como segunda línea de un texto de lista.
String conSello(String texto, Negocio n, Sellos r) {
  final s = sello(n, r);
  if (s.isEmpty) return texto;
  return texto.isEmpty ? s : '$texto\n$s';
}
