# Estado del proyecto — 10 de diciembre de 2026

## Listo
- **Versión 1**: toda la operación de la planta (pollos vivos, faenamiento, carga, pedidos, reparto con peso y menudencia, etiqueta con QR en pantalla, entregas, cobro con vuelto, abonos, deudas por pedido, sobrantes, venta en ruta, reportes, historial).
- **Versión 2**: sincronización entre equipos con Firebase (proyecto `planta-lupita-c471e`), sin internet primero, campo por campo, sin borrar nada.
- **Web publicada** y en uso: https://planta-lupita-c471e.web.app. Abre, se cierra y se vuelve a abrir sin internet (trabajador sin conexión) y avisa cuando hay versión nueva.
- 7 usuarios creados (Dueño, Administradora, Cargador, Distribuidor, Repartidor 1, Repartidor 2, Mantenimiento) con PIN 1234 y cambio obligatorio en el primer ingreso.
- 30 pruebas automáticas, incluida la simulación de un día completo (reglas + todas las pantallas por perfil en computadora y teléfono) y la del trabajador sin conexión. Cada cambio revisado por Codex.

## Cambios recientes
| Fecha | Cambio |
| --- | --- |
| 10/12/2026 | Abrir y trabajar sin internet; sincroniza sola al volver la señal (#9) |
| 09/12/2026 | Simulación de un día completo; listas desplegables ajustadas al teléfono (#8) |
| 09/12/2026 | Editar visible y eliminar clientes: solo Dueña, Administradora y Mantenimiento (#7) |
| 09/12/2026 | Elegir siempre cliente y proveedor, sin preselección (#6) |
| 09/12/2026 | Fecha, hora y usuario de cada alta y cambio; la web siempre en la última versión (#5) |
| 09/12/2026 | Anular pedidos sin borrarlos (#4) |
| 09/12/2026 | Cambio obligatorio de PIN y perfil de Mantenimiento (#3) |

## Siguiente (paso a paso)
1. Cargar los clientes reales (manual o pegando la lista de Excel) y eliminar el cliente de prueba "jueves 10".
2. En cada teléfono: abrir la web con señal, dejarla 1 minuto y agregarla a la pantalla de inicio (o instalar el APK en los Android).
3. Prueba completa con un pedido real; luego una semana junto al cuaderno.

## Pendiente (versión 3)
- Impresión Bluetooth de etiquetas y escaneo del QR (cuando compren la impresora).
- Link de pedidos para clientes y bot de WhatsApp Business.
- Foto del comprobante de transferencia; logo de la planta.
- Cuenta Apple Developer (99 USD/año, la hace el dueño) para app instalada en iPhone y Mac.
