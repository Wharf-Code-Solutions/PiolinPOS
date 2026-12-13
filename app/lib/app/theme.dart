import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta (`design/DESIGN.md`). Los colores de marca (morado, rojo, amarillo, naranja) vienen
/// de la lona y las etiquetas del local; los neutros son fríos, derivados del morado.
abstract final class PColors {
  static const morado = Color(0xFF4B2A9B); // Morado lona: marco, selección
  static const moradoProfundo = Color(0xFF33196F);
  static const moradoSuave = Color(0xFFE6E0F5);
  static const moradoTinta = Color(0xFF340685);
  static const rojo = Color(0xFFD42B23); // Rojo etiqueta: solo acciones principales
  static const rojoPressed = Color(0xFFB5201A);
  static const amarillo = Color(0xFFF6D21E); // Amarillo canario: etiqueta de precio
  static const amarilloTexto = Color(0xFF6F5D00);
  static const naranja = Color(0xFFEF8A17);
  static const verde = Color(0xFF23804A);
  static const azul = Color(0xFF2F6FD6);
  static const fondo = Color(0xFFF1EFF4); // lienzo
  static const blanco = Color(0xFFFFFFFF);
  static const tinta = Color(0xFF1E1530);
  static const gris = Color(0xFF625B70);
  static const borde = Color(0xFFDDD8E4);
  static const sombraContacto = Color(0xFFC9C2D3);
  static const relleno = Color(0xFFF5F3F8); // campos y filas sobre blanco
  static const rellenoOscuro = Color(0xFFE7E3EC); // deshabilitado, fondos de grupo
  static const offlineBg = Color(0xFFFFF4C2);
  static const errorBg = Color(0xFFFDE3E0);
}

abstract final class PRadius {
  /// Tarjetas y hojas: 10. Botones, campos y etiquetas: 6 (como una etiqueta recortada).
  static const card = 10.0;
  static const control = 6.0;
  static final cardBr = BorderRadius.circular(card);
  static final controlBr = BorderRadius.circular(control);
  static final pill = BorderRadius.circular(999);
}

/// Tipografía: una familia en dos anchos. Archivo para leer y tocar; Archivo Narrow en negrita
/// para títulos, precios y cifras (como los precios rotulados en cartulina).
/// Las fuentes vienen empaquetadas en `assets/google_fonts/`.
abstract final class PText {
  static const _tab = [FontFeature.tabularFigures()];

  static TextStyle _narrow(double size, double height, Color color, {FontWeight weight = FontWeight.w700}) =>
      GoogleFonts.archivoNarrow(fontSize: size, fontWeight: weight, height: height / size, color: color);

  static TextStyle displayMobile({Color color = PColors.tinta}) => _narrow(30, 34, color);

  static TextStyle headlineLg({Color color = PColors.tinta}) => _narrow(24, 28, color);

  static TextStyle headlineMd({Color color = PColors.tinta}) => _narrow(20, 24, color);

  /// Encabezado de sección: sin mayúsculas forzadas ni espaciado extra.
  static TextStyle sectionHeader({Color color = PColors.tinta}) => _narrow(18, 22, color);

  static TextStyle bodyLg({Color color = PColors.tinta, FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.archivo(fontSize: 16, fontWeight: weight, height: 22 / 16, color: color);

  static TextStyle bodyMd({Color color = PColors.tinta, FontWeight weight = FontWeight.w400}) =>
      GoogleFonts.archivo(fontSize: 14, fontWeight: weight, height: 20 / 14, color: color);

  static TextStyle button({Color color = PColors.blanco}) =>
      GoogleFonts.archivo(fontSize: 16, fontWeight: FontWeight.w700, height: 20 / 16, color: color);

  static TextStyle label({Color color = PColors.gris, FontWeight weight = FontWeight.w600}) =>
      GoogleFonts.archivo(fontSize: 12.5, fontWeight: weight, height: 16 / 12.5, color: color);

  static TextStyle priceXl({Color color = PColors.tinta}) => _narrow(36, 38, color).copyWith(fontFeatures: _tab);

  static TextStyle priceLg({Color color = PColors.tinta}) => _narrow(27, 30, color).copyWith(fontFeatures: _tab);

  static TextStyle priceSm({Color color = PColors.tinta}) => _narrow(18, 20, color).copyWith(fontFeatures: _tab);
}

ThemeData buildPiolinTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: PColors.morado,
      primary: PColors.morado,
      onPrimary: PColors.blanco,
      secondary: PColors.rojo,
      onSecondary: PColors.blanco,
      tertiary: PColors.amarillo,
      surface: PColors.fondo,
      onSurface: PColors.tinta,
      error: const Color(0xFFBA1A1A),
    ),
    scaffoldBackgroundColor: PColors.fondo,
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: PRadius.controlBr,
    borderSide: const BorderSide(color: PColors.borde),
  );

  return base.copyWith(
    textTheme: GoogleFonts.archivoTextTheme(base.textTheme).apply(
      bodyColor: PColors.tinta,
      displayColor: PColors.tinta,
    ),
    dividerTheme: const DividerThemeData(color: PColors.borde, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PColors.relleno,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: PColors.morado, width: 2),
      ),
      hintStyle: PText.bodyLg(color: PColors.gris, weight: FontWeight.w400),
    ),
    // Los avisos duran poco y flotan sobre el contenido (ver ShellScaffold: no tapan "Nuevo pedido").
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PColors.tinta,
      contentTextStyle: PText.bodyMd(color: PColors.blanco, weight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: PRadius.controlBr),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: PRadius.controlBr)),
        textStyle: WidgetStatePropertyAll(PText.bodyMd(weight: FontWeight.w600)),
        side: const WidgetStatePropertyAll(BorderSide(color: PColors.borde)),
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? PColors.morado : PColors.blanco),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? PColors.blanco : PColors.tinta),
        iconColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? PColors.blanco : PColors.gris),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: PColors.blanco,
      side: const BorderSide(color: PColors.borde),
      shape: RoundedRectangleBorder(borderRadius: PRadius.controlBr),
      labelStyle: PText.bodyMd(weight: FontWeight.w600),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: PColors.blanco,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: PColors.blanco,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: PRadius.cardBr),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(PColors.blanco),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? PColors.morado : PColors.rellenoOscuro,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
