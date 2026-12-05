import 'package:flutter/material.dart';

import '../../core/ui/cut_border.dart';
import 'rali_colors.dart';

/// Fontes: Anybody para títulos e números, Hanken Grotesk para o texto.
abstract final class RaliType {
  static const displayFont = 'Anybody';
  static const bodyFont = 'HankenGrotesk';

  /// Estilo de título/numeral. [wdth] vai de 50 (estreito) a 150 (largo).
  static TextStyle display(
    double size, {
    double wdth = 110,
    double weight = 900,
    double height = 0.92,
    double? tracking,
    Color? color,
  }) => TextStyle(
    fontFamily: displayFont,
    fontSize: size,
    fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
    fontVariations: [FontVariation('wdth', wdth), FontVariation.weight(weight)],
    letterSpacing: tracking ?? size * -0.025,
    height: height,
    color: color,
  );

  static TextStyle body(
    double size, {
    double weight = 500,
    double height = 1.4,
    Color? color,
  }) => TextStyle(
    fontFamily: bodyFont,
    fontSize: size,
    fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
    fontVariations: [FontVariation.weight(weight)],
    height: height,
    color: color,
  );
}

/// [dia] para o cliente e [noite] para a área do proprietário.
abstract final class AppTheme {
  static const displayFont = RaliType.displayFont;
  static const bodyFont = RaliType.bodyFont;

  static ThemeData dia() => _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: RaliColors.ferro,
      onPrimary: RaliColors.cal,
      secondary: RaliColors.sinal,
      onSecondary: Colors.white,
      error: RaliColors.perigo,
      onError: Colors.white,
      surface: RaliColors.cal,
      onSurface: RaliColors.ferro,
      surfaceContainerHighest: RaliColors.cal2,
      onSurfaceVariant: RaliColors.textoSuave,
      outline: RaliColors.textoSuave,
    ),
    inputFill: RaliColors.cal2,
    snackBg: RaliColors.ferro,
    snackFg: RaliColors.cal,
    focus: RaliColors.sinal,
  );

  static ThemeData noite() => _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: RaliColors.giz,
      onPrimary: RaliColors.ferro,
      secondary: RaliColors.sinal,
      onSecondary: Colors.white,
      error: Color(0xFFFF8A80),
      onError: RaliColors.ferro,
      surface: RaliColors.ferro,
      onSurface: RaliColors.giz,
      surfaceContainerHighest: RaliColors.ferro2,
      onSurfaceVariant: RaliColors.textoNoite,
      outline: RaliColors.textoNoite,
    ),
    inputFill: RaliColors.ferro3,
    snackBg: RaliColors.giz,
    snackFg: RaliColors.ferro,
    focus: RaliColors.giz,
  );

  static ThemeData _build(
    ColorScheme scheme, {
    required Color inputFill,
    required Color snackBg,
    required Color snackFg,
    required Color focus,
  }) {
    const cut = CutCornerBorder(cut: 15);
    final text = _textTheme(scheme.onSurface);
    final tonal = scheme.onSurface.withValues(alpha: 0.12);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      fontFamily: bodyFont,
      textTheme: text,
      focusColor: focus.withValues(alpha: 0.25),
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.14),
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.42),
          minimumSize: const Size.fromHeight(56),
          shape: cut,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: tonal,
          foregroundColor: scheme.onSurface,
          minimumSize: const Size.fromHeight(56),
          shape: cut,
          side: BorderSide.none,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(44, 48),
          shape: const RoundedRectangleBorder(),
          textStyle: text.titleMedium?.copyWith(
            decoration: TextDecoration.underline,
            decorationThickness: 2,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        floatingLabelStyle: text.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        hintStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurface.withValues(alpha: 0.5),
        ),
        border: const UnderlineInputBorder(borderSide: BorderSide.none),
        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide.none),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: focus, width: 3),
        ),
        errorBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: scheme.error, width: 3),
        ),
        focusedErrorBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: scheme.error, width: 3),
        ),
        contentPadding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: snackBg,
        contentTextStyle: text.bodyMedium?.copyWith(color: snackFg),
        actionTextColor: snackFg,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(),
      ),
      cardTheme: const CardThemeData(
        shape: RoundedRectangleBorder(),
        elevation: 0,
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.onSurface.withValues(alpha: 0.14),
        thickness: 1,
        space: 1,
      ),
      chipTheme: const ChipThemeData(shape: RoundedRectangleBorder()),
      dialogTheme: const DialogThemeData(shape: RoundedRectangleBorder()),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(),
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: focus),
    );
  }

  /// Escala tipográfica.
  static TextTheme _textTheme(Color color) {
    return TextTheme(
      headlineLarge: RaliType.display(
        46,
        wdth: 112,
        height: 0.9,
        color: color,
      ), // título de tela
      headlineMedium: RaliType.display(34, wdth: 106, color: color),
      headlineSmall: RaliType.display(
        28,
        wdth: 112,
        height: 1.0,
        color: color,
      ), // nome da quadra
      titleLarge: RaliType.display(
        22,
        wdth: 106,
        weight: 800,
        height: 1.1,
        color: color,
      ),
      titleMedium: RaliType.body(17, weight: 600, height: 1.3, color: color),
      bodyLarge: RaliType.body(16, weight: 400, color: color),
      bodyMedium: RaliType.body(16, color: color),
      bodySmall: RaliType.body(14, weight: 400, height: 1.35, color: color),
      labelLarge: RaliType.display(
        16,
        wdth: 112,
        weight: 800,
        height: 1.1,
        tracking: 0.1,
        color: color,
      ), // botões
      labelMedium: RaliType.body(14, weight: 700, height: 1.3, color: color),
    );
  }
}
