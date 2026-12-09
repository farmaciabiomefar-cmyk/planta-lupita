# Estado del proyecto — 8 de diciembre de 2026

## Listo
- **Versión 1**: toda la operación de la planta (pollos vivos, faenamiento, carga, pedidos, reparto con peso y menudencia, etiqueta con QR en pantalla, entregas, cobro con vuelto, abonos, deudas por pedido, sobrantes, venta en ruta, reportes, historial).
- **Versión 2**: sincronización entre equipos con Firebase (proyecto `planta-lupita-c471e`), sin internet primero, campo por campo, sin borrar nada. Cobros de más visibles y devolución sin duplicar.
- Revisado por Codex hasta "sin problemas"; 9 pruebas automáticas en verde.
- Compila en Android, Windows, web, Mac e iPhone (GitHub Actions).
- **Web publicada**: https://planta-lupita-c471e.web.app (para iPhone y Mac).
- Cuenta de la planta para conectar equipos: centrolupita05@gmail.com + la clave creada en Firebase.

## Siguiente (paso a paso)
1. Instalar el APK en los dos Android (Actions → última ejecución → Artifacts → `planta-lupita-android`).
2. Conectar cada equipo (Android, iPhones por la web, Mac, PC) con la cuenta de la planta.
3. Entrar como Dueño (PIN 1234) y cambiar el PIN; crear los usuarios: administradora, cargador, distribuidor, repartidores 1 y 2.
4. Cargar clientes y proveedores (manual o pegando la lista de Excel).
5. Prueba real en la planta una semana junto al cuaderno.

## Pendiente (versión 3)
- Impresión Bluetooth de etiquetas y escaneo del QR (cuando compren la impresora).
- Link de pedidos para clientes y bot de WhatsApp Business.
- Foto del comprobante de transferencia; logo de la planta.
- Cuenta Apple Developer (99 USD/año, la hace el dueño) para app instalada en iPhone y Mac.
