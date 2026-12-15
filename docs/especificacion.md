# Especificación — Sistema de la Planta de Faenamiento "Lupita"

Documento completo y actualizado: https://claude.ai/artifact/HQTQF1Q4qt4LnQx2sbQCYs

## Flujo de un día
1. Administradora: ingresa pollos vivos (cantidad y proveedor, sin pesar) y registra muertos o descartados.
2. Madrugada (1 a 3 am, según pedidos): faenamiento — recoger de 5 en 5, desvivir, cortar uñas, desplumar, pelar, eviscerar, dejar en tinas.
3. Cargador: sube al camión en carretillas de 15 en 15 y registra el total (ej. 86 pollos = stock del día).
   Regla de la planta (dueña, 14/12/2026): todo lo faenado se carga al camión, así que **faenados = cargados**. No se registra el faenamiento aparte: la carga del Cargador es el faenamiento del día y descuenta los vivos del camal. Administradora, Cargador, Distribuidor y Dueña ven el mismo número ("Faenados y cargados").
4. Clientes: piden por link o por WhatsApp; los pedidos llegan al distribuidor.
5. Distribuidor (oficina): reparte el stock por cliente, pesa cada funda (ej. 7 pollos = 24 lb), agrega menudencias, asigna repartidor e imprime la etiqueta. Maneja sobrantes y faltantes.
6. Repartidor 1 (Guayzimi) y Repartidor 2 (fuera de Guayzimi): ven sus entregas, corrigen peso si cambia, cobran, calculan vuelto y marcan pagado, abono o pendiente.
7. Todo se guarda en el teléfono y se sincroniza con datos o WiFi.
8. Dueño: ve ventas, deudas, rendimiento y stock.

## Pantallas por rol
- Todos: inicio de sesión con usuario y PIN; indicador de sincronización.
- Dueño: panel, precios por zona, usuarios, clientes (manual o importados de Excel), proveedores, ajustes (nombre, logo, etiqueta, impresora), reportes.
- Administradora: ingreso de pollos vivos, bajas, stock vivo; ve los faenados (= cargados por el Cargador).
- Cargador: carga al camión con suma de carretillas.
- Distribuidor: pedidos del día, reparto con contador de sobrantes/faltantes, peso por cliente, menudencias, asignar repartidor, imprimir etiquetas, sobrantes.
- Repartidor: mis entregas, escanear QR, detalle con peso/valor/vuelto, pagado/abono/pendiente, cobrar deudas anteriores por pedido, venta en ruta, resumen del día.

## Etiqueta (cada campo activable en Ajustes)
Cliente, repartidor, valor a cobrar, cantidad y peso, fecha y número de pedido, código QR, nombre o logo de la planta.

## Datos
Usuarios, Clientes, Proveedores, Precios (producto, zona, precio/lb, desde), Ingresos de pollos vivos, Bajas, Faenamiento, Cargas, Pedidos, Pagos, Sobrantes, Historial de cambios.

## Reportes
Ventas (día/semana/mes, por repartidor y cliente), quién debe y cuánto (por pedido), rendimiento del faenamiento, stock.

## Equipos
2 Android, iPhone 14, iPhone 12 Pro Max, Mac de la administradora y PC con Windows.

## Etapas
1. Preparación (GitHub, Codex, Firebase, datos iniciales).
2. Versión 1: núcleo sin internet con los cuatro procesos.
3. Prueba en la planta una semana junto al cuaderno.
4. Versión 2: link de pedidos, etiquetas con QR e impresora, reportes.
5. Versión 3: bot de WhatsApp Business y publicación para iPhone y Mac.
