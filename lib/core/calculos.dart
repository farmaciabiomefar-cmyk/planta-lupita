// Cálculos de negocio de la Planta Lupita. Funciones puras, sin Flutter.

/// Redondea a centavos.
double redondear(double v) => (v * 100).roundToDouble() / 100;

/// Valor de un pedido: libras de pollo por el precio de la zona del cliente
/// más libras de menudencia por su precio.
double valorPedido({
  required double librasPollo,
  required double librasMenudencia,
  required double precioPollo,
  required double precioMenudencia,
}) =>
    redondear(librasPollo * precioPollo + librasMenudencia * precioMenudencia);

/// Vuelto que se entrega al cliente. Negativo si el cliente entregó menos.
double vuelto(double entregado, double valor) => redondear(entregado - valor);

/// Saldo que queda en un pedido después de un pago. Nunca negativo.
double saldoTrasPago(double saldo, double pago) {
  final s = redondear(saldo - pago);
  return s < 0 ? 0 : s;
}

/// Pollos vivos que quedan en el camal.
int stockVivo({
  required int ingresados,
  required int faenados,
  required int bajas,
}) => ingresados - faenados - bajas;

/// Diferencia entre lo cargado al camión y lo asignado a clientes.
/// Positivo = sobrantes; negativo = faltantes.
int diferenciaReparto({required int stock, required int asignados}) =>
    stock - asignados;
