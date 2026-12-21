import 'package:flutter/material.dart';

/// Classic Win32 / Radzio! Modbus Master Simulator visual palette + optional Dark mode.
class AppTheme {
  AppTheme._();

  // Classic Radzio Win32 colors
  static const Color winBg = Color(0xFFF0F0F0);
  static const Color winFace = Color(0xFFECE9D8);
  static const Color winControl = Color(0xFFE4E4E4);
  static const Color winHeaderBg = Color(0xFFEDEDED);
  static const Color winBorderLight = Color(0xFFFFFFFF);
  static const Color winBorderMid = Color(0xFFC0C0C0);
  static const Color winBorderDark = Color(0xFF808080);
  static const Color winBorderDeep = Color(0xFF404040);
  static const Color winText = Color(0xFF000000);
  static const Color winDisabled = Color(0xFF8E8E8E);
  static const Color winFocus = Color(0xFF0054E3);
  static const Color winTitleStart = Color(0xFF0A246A);
  static const Color winTitleEnd = Color(0xFFA6CAF0);

  static const TextStyle monoStyle = TextStyle(
    fontFamily: 'monospace',
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static TextStyle uiText({
    double size = 12,
    FontWeight weight = FontWeight.normal,
    Color? color,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.15,
      );

  static BoxDecoration raisedBox({Color? color, bool dark = false}) => BoxDecoration(
        color: color ?? (dark ? const Color(0xFF2A323C) : winHeaderBg),
        border: Border(
          top: BorderSide(color: dark ? const Color(0xFF4A5564) : winBorderLight, width: 1),
          left: BorderSide(color: dark ? const Color(0xFF4A5564) : winBorderLight, width: 1),
          right: BorderSide(color: dark ? const Color(0xFF12171D) : winBorderDark, width: 1),
          bottom: BorderSide(color: dark ? const Color(0xFF12171D) : winBorderDark, width: 1),
        ),
      );

  static BoxDecoration sunkenBox({Color? color, bool dark = false}) => BoxDecoration(
        color: color ?? (dark ? const Color(0xFF14191F) : Colors.white),
        border: Border(
          top: BorderSide(color: dark ? const Color(0xFF0E1217) : winBorderDark, width: 1),
          left: BorderSide(color: dark ? const Color(0xFF0E1217) : winBorderDark, width: 1),
          right: BorderSide(color: dark ? const Color(0xFF39434F) : winBorderLight, width: 1),
          bottom: BorderSide(color: dark ? const Color(0xFF39434F) : winBorderLight, width: 1),
        ),
      );

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0054E3),
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: winBg,
      cardColor: winBg,
      dividerColor: winBorderMid,
      dialogTheme: const DialogThemeData(
        backgroundColor: winBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(2))),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF3B82F6),
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF1B2028),
      cardColor: const Color(0xFF232A34),
      dividerColor: const Color(0xFF3A4452),
    );
  }
}
