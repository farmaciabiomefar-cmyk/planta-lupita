/// Cuánto de la app está guardado en el equipo para abrir sin internet.
class EstadoSinConexion {
  const EstadoSinConexion({
    required this.listo,
    required this.guardados,
    required this.total,
    this.soportado = true,
  });

  final bool listo;
  final int guardados;
  final int total;

  /// El navegador no permite guardar la app (modo incógnito, navegador muy
  /// viejo o integrado en otra app).
  final bool soportado;

  factory EstadoSinConexion.desdeJson(Map<String, dynamic> j) =>
      EstadoSinConexion(
        listo: j['listo'] == true,
        guardados: (j['guardados'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        soportado: j['soportado'] != false,
      );
}
