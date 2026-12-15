/// Pasos de ayuda de cada pantalla, en palabras sencillas.
library;

const ayudaEntregas = [
  'Arriba ves cuántas te faltan (naranja), cuántas deben (rojo) y '
      'cuántas ya están listas (verde).',
  'Naranja con camión: falta entregar. Toca el nombre para abrirla.',
  'Verde con visto: entregada y pagada. Rojo: entregada pero debe.',
];

const ayudaEntrega = [
  'Revisa el cliente, el peso y cuánto tiene que pagar.',
  'Si el peso cambió en la balanza, toca "El peso cambió: corregir".',
  'Escribe cuánto dinero te da el cliente. La app te dice el vuelto.',
  'Si no tienes todo el vuelto, activa "No tengo todo el vuelto": lo que '
      'falta queda a favor del cliente para la próxima.',
  'Toca el botón verde "Entregar y cobrar". Si no paga ahora, toca el '
      'naranja "Entregar y dejar pendiente" y queda como deuda.',
];

const ayudaVentaRuta = [
  'Sirve para vender a alguien que no hizo pedido.',
  'Toca "Cliente" y elige el nombre. Si es nuevo, toca "Cliente nuevo".',
  'Escribe cuántos pollos y cuánto pesan. Si solo vende menudencia, deja '
      'esos dos vacíos.',
  'Escribe las libras de menudencia si vende.',
  'Mira el valor y toca "Continuar al cobro".',
];

const ayudaResumen = [
  'Aquí ves cuánto se entregó y cuánto se cobró.',
  'Arriba eliges de qué fechas quieres ver.',
  'Los números se calculan solos con lo que registraron los repartidores.',
];

const ayudaCarga = [
  'Cuenta los pollos que suben al camión.',
  'Por cada carretilla llena toca el botón grande "Carretilla (+15)".',
  'Si sobran o faltan pollos, usa +5, +1, -1 o -5.',
  'Si te equivocaste, toca "Empezar de cero".',
  'Al terminar toca "Guardar carga". Abajo ves el total del día.',
];

const ayudaPedidos = [
  'Arriba eliges si ves los pedidos de Hoy o de Mañana.',
  'Para anotar un pedido toca "Nuevo pedido", elige el cliente, escribe '
      'los pollos y toca "Crear".',
  'Toca un pedido para pesarlo, poner la menudencia y elegir el '
      'repartidor. Luego toca "Guardar".',
];

const ayudaReparto = [
  'Escribe cuántos pollos, el peso de la balanza y la menudencia.',
  'Elige qué repartidor lo lleva.',
  'Mira el valor a cobrar y toca "Guardar".',
  'Con el botón de etiqueta puedes ver o imprimir la etiqueta.',
];

const ayudaPollosVivos = [
  'Cuando llegan pollos vivos toca "Ingreso de pollos vivos".',
  'Si se murieron o se descartan, toca "Muertos o descartados".',
  'Los faenados son los que el Cargador sube al camión: se cuentan solos.',
  'Escribe la cantidad y toca "Registrar". Arriba ves cuántos quedan.',
];

const ayudaSobrantes = [
  'Aquí ves los pollos que sobraron hoy en el camión.',
  'Si se van a vender, toca "Publicar para venta".',
  'Si van a la refrigeradora, toca "Pasar a refrigeración".',
];

const ayudaCobranza = [
  'Aquí salen los clientes que deben y desde hace cuántos días.',
  'Toca "Escribir por WhatsApp" para mandarle un mensaje ya escrito.',
  'O toca "Copiar mensaje" para pegarlo donde quieras.',
];

const ayudaClientes = [
  'Para corregir un cliente (por ejemplo su número) toca el lápiz junto a su nombre.',
  'Para agregar uno toca "Nuevo cliente", escribe el nombre y toca '
      '"Guardar".',
  'Solo la dueña y la administradora pueden eliminar clientes.',
];

const ayudaReportes = [
  'Arriba eliges: Hoy, 7 días o Este mes.',
  'Los recuadros muestran ventas, cobros y stock. El rojo es lo que falta '
      'cobrar.',
  'Más abajo ves cuánto cobró cada repartidor y quién debe.',
  'Toca un cliente que debe para ver sus pedidos.',
];

const ayudaPanel = [
  'Es el resumen de cómo va el día.',
  'Cada recuadro tiene un dibujo y un color: verde es dinero cobrado, rojo '
      'es lo que falta o se debe.',
  'Para ver otros días entra a Reportes.',
];

const ayudaUsuarios = [
  'Aquí están las personas que usan la app, cada una con el color de su '
      'puesto.',
  'Para agregar a alguien toca "Nuevo usuario", escribe su nombre, elige '
      'su puesto y su PIN.',
  'Toca a una persona para cambiar su nombre, su puesto o desactivarla.',
];

const ayudaPrecios = [
  'Escribe el precio de la libra de pollo en Guayzimi, fuera de Guayzimi '
      'y el de la menudencia.',
  'Toca "Guardar precios". Los pedidos nuevos usan estos precios.',
  'Los pedidos ya entregados conservan el precio con el que se cobraron.',
];

const ayudaProveedores = [
  'Aquí están los que nos venden los pollos vivos.',
  'Para agregar uno toca el botón de nuevo proveedor.',
  'Toca un proveedor para corregir su nombre o teléfono.',
];

const ayudaAjustes = [
  'Aquí se cambia el nombre de la planta y la impresora de etiquetas.',
  'Marca qué datos salen en la etiqueta y toca guardar.',
];

const ayudaHistorial = [
  'Aquí sale todo lo que se hizo en la app: qué, quién y a qué hora.',
  'Cada cosa tiene su dibujo: dinero en verde, pedidos en azul, lo anulado '
      'en rojo.',
  'Lo más nuevo sale arriba.',
];

const ayudaMantenimiento = [
  'Herramientas para revisar y arreglar el sistema.',
  'Si algo no se envía, toca "Reintentar envío ahora".',
  'Desde aquí se puede restablecer el PIN de una persona a 1234.',
];
