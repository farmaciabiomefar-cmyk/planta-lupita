# Instrucciones para Codex — Planta de Faenamiento "Lupita"

Lee este archivo y `docs/especificacion.md` antes de cada tarea. Claude es el orquestador y revisor: te entrega tareas pequeñas, revisa tu código contra la especificación y pide correcciones. No cambies reglas de negocio por tu cuenta; si algo no está claro, déjalo anotado en `docs/preguntas.md`.

## Producto
App de gestión para una planta de faenamiento avícola en Guayzimi (Ecuador). Reemplaza cuadernos y pedidos por WhatsApp.
- Plataformas: Android, iPhone (iOS), Windows y macOS, con una sola base de código.
- Idioma de la interfaz: español (Ecuador). Moneda: dólares (USD), 2 decimales. Peso: libras.
- Debe funcionar SIN internet (offline-first) y sincronizar sola cuando haya datos móviles o WiFi.

## Tecnología
- Flutter (estable) + Dart, null safety.
- Versión 1 (actual): datos guardados en el equipo con shared_preferences (modo local, funciona sin internet).
- Versión 2: Firebase (Authentication, Cloud Firestore con persistencia offline, Storage para comprobantes, Hosting para el link de pedidos). Se conecta detrás de `AppStore` sin tocar las reglas de `lib/data/negocio.dart`.
- Estado: `AppStore` (ChangeNotifier) + `StoreScope` (InheritedNotifier). Navegación con Navigator. Sin paquetes extra salvo que Claude lo apruebe.
- Impresión de etiquetas: impresora térmica Bluetooth (TSPL o ESC/POS), detrás de una interfaz `LabelPrinter` para poder cambiar de modelo.
- CI: GitHub Actions arma APK (Android), Windows, iOS y macOS.

## Estructura de carpetas
```
lib/
  app/         # AppStore, formato de dinero/peso, widgets comunes
  core/        # calculos.dart: funciones puras de cobro
  data/        # modelos.dart y negocio.dart: TODAS las reglas de negocio (Dart puro)
  features/
    auth/          # inicio de sesión por usuario y PIN
    inicio/        # menú por rol
    dueno/         # panel, precios, usuarios, clientes, proveedores, ajustes, reportes
    administradora/# pollos vivos, bajas, faenamiento, stock vivo
    cargador/      # carga al camión (stock del día)
    distribuidor/  # pedidos, reparto, peso, menudencias, asignación, etiquetas, sobrantes
    repartidor/    # mis entregas, cobro, vuelto, abonos, deudas, venta en ruta
  main.dart
docs/
test/
```

## Roles
dueno, administradora, cargador, distribuidor, repartidor (puede haber más de uno; zona Guayzimi o fuera). Cada rol ve solo sus pantallas. Los clientes no usan la app: piden desde el link web.

## Reglas de negocio (obligatorias)
- Precio por libra según zona del cliente (se editan en Precios, solo dueño; cada pedido guarda el precio usado). Desde el 14/12/2026 el pollo está a $1.55 en Guayzimi y fuera; menudencia $1.50. La app sigue permitiendo un precio distinto por zona.
- Valor = libras de pollo × precio pollo de su zona + libras de menudencia × precio menudencia. Redondear a centavos.
- Vuelto = monto entregado − valor a cobrar.
- Estados de cobro: pagado, abono (guarda monto y saldo), pendiente. Formas de pago: efectivo o transferencia (foto opcional del comprobante).
- Deudas POR PEDIDO: cada pedido tiene su saldo. Un pago se aplica al pedido que elija el repartidor (por defecto el de hoy).
- Stock del día = pollos cargados al camión por el cargador. Sobrantes = stock − asignados (se publican para venta o pasan a refrigeración). Faltantes: avisar y dejar decidir al distribuidor.
- Stock vivo = ingresados − faenados − muertos/descartados.
- Si el repartidor corrige el peso, se recalcula el valor y se guarda el peso original, el nuevo y quién lo cambió.
- Nada se borra: toda corrección queda en el historial (quién, cuándo, valor anterior y nuevo).
- Nombre y logo de la planta, campos de la etiqueta y modelo de impresora son configurables en Ajustes.

## Calidad
- Lógica de cálculo en funciones puras con pruebas unitarias (`test/`).
- `flutter analyze` sin errores y `flutter test` en verde antes de entregar (GitHub Actions lo verifica en cada cambio).
- Las carpetas android/ ios/ windows/ macos/ web/ las genera `flutter create` en CI; si las agregas al repo, mantenlas mínimas.
- Revisión: cuando Claude comente `@codex review` en un pull request, revisa contra este archivo y `docs/especificacion.md` y reporta errores de reglas de negocio primero.
- Commits pequeños, mensajes en español, una tarea por pull request.
- Nunca subir claves ni archivos de configuración secretos de Firebase al repositorio.
