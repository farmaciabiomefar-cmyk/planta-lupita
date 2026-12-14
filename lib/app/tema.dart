import 'package:flutter/material.dart';

/// Tema "fácil": pensado para personas mayores que usan la app en el
/// celular. Letra grande, botones grandes y altos, campos amplios, colores
/// con buen contraste y mensajes que duran lo suficiente para leerlos.
/// Lo más que se agranda la letra si el teléfono la tiene más grande.
const letraMaxima = 1.3;

ThemeData temaFacil() {
  final esquema = ColorScheme.fromSeed(seedColor: const Color(0xFFC62828));
  final base = ThemeData(colorScheme: esquema, useMaterial3: true);
  const alto = 58.0;
  const textoBoton = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);
  const relleno = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  ButtonStyle boton() => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, alto)),
    padding: const WidgetStatePropertyAll(relleno),
    textStyle: const WidgetStatePropertyAll(textoBoton),
    iconSize: const WidgetStatePropertyAll(26),
    shape: WidgetStatePropertyAll(forma),
  );
  return base.copyWith(
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textTheme: base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 18),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 17),
      bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 15),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 17),
    ),
    iconTheme: const IconThemeData(size: 28),
    appBarTheme: AppBarTheme(
      toolbarHeight: 64,
      backgroundColor: esquema.primary,
      foregroundColor: esquema.onPrimary,
      titleTextStyle: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: esquema.onPrimary,
      ),
      iconTheme: IconThemeData(size: 30, color: esquema.onPrimary),
      actionsIconTheme: IconThemeData(size: 30, color: esquema.onPrimary),
    ),
    filledButtonTheme: FilledButtonThemeData(style: boton()),
    elevatedButtonTheme: ElevatedButtonThemeData(style: boton()),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: boton().copyWith(
        side: WidgetStatePropertyAll(
          BorderSide(color: esquema.primary, width: 2),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: boton().copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
      ),
    ),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(52, 52)),
        iconSize: WidgetStatePropertyAll(30),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      extendedTextStyle: textoBoton,
      extendedPadding: EdgeInsets.symmetric(horizontal: 24),
      sizeConstraints: BoxConstraints.tightFor(width: 64, height: 64),
      extendedSizeConstraints: BoxConstraints(minHeight: 64, minWidth: 64),
      iconSize: 30,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: const TextStyle(fontSize: 18),
      floatingLabelStyle: const TextStyle(fontSize: 18),
      helperStyle: const TextStyle(fontSize: 15),
      errorStyle: const TextStyle(fontSize: 15),
      helperMaxLines: 3,
      errorMaxLines: 3,
      filled: true,
      fillColor: esquema.surfaceContainerLowest,
    ),
    listTileTheme: const ListTileThemeData(
      minVerticalPadding: 12,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
      subtitleTextStyle: TextStyle(fontSize: 16, color: Colors.black87),
      // Lo de la derecha (montos, totales) venía muy chico por defecto.
      leadingAndTrailingTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
      minLeadingWidth: 32,
    ),
    cardTheme: CardThemeData(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      side: BorderSide(color: esquema.primary, width: 1.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: esquema.onInverseSurface,
      ),
      insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
    ),
    dialogTheme: DialogThemeData(
      // Ventanas blancas, casi del ancho del celular, con esquinas suaves.
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      titleTextStyle: const TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w800,
        color: Colors.black87,
      ),
      contentTextStyle: const TextStyle(fontSize: 18, color: Colors.black87),
    ),
    switchTheme: SwitchThemeData(
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    checkboxTheme: const CheckboxThemeData(
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    ),
    dividerTheme: const DividerThemeData(thickness: 1.2),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 54)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: esquema.primary, width: 1.5),
        ),
      ),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      tilePadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),
    tooltipTheme: const TooltipThemeData(
      textStyle: TextStyle(fontSize: 16, color: Colors.white),
      waitDuration: Duration(milliseconds: 300),
    ),
    dropdownMenuTheme: const DropdownMenuThemeData(
      textStyle: TextStyle(fontSize: 18),
    ),
  );
}
