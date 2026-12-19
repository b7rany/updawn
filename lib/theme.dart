import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان التطبيق (ثيم حبوب القهوة)
class C {
  static const bg = Color(0xFF1C110C);
  static const card = Color(0xFF2A1B13);
  static const tile = Color(0xFF3A2619);
  static const line = Color(0xFF3E2A1E);
  static const line2 = Color(0xFF5A3E2C);
  static const text = Color(0xFFF3E9DD);
  static const muted = Color(0xFFC9B5A2);
  static const dim = Color(0xFFA8937F);
  static const accent = Color(0xFFD9A066);
  static const onAccent = Color(0xFF2A1608);
  static const gold = Color(0xFFE8B86A);
  static const ok = Color(0xFF8FD6A0);
  static const bad = Color(0xFFF2907F);
  static const badBg = Color(0xFF3A1D17);
  static const badLine = Color(0xFF8A4A3E);
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.accent,
      onPrimary: C.onAccent,
      surface: C.card,
      onSurface: C.text,
      error: C.bad,
    ),
    textTheme: GoogleFonts.tajawalTextTheme(base.textTheme)
        .apply(bodyColor: C.text, displayColor: C.text),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.tile,
      contentTextStyle: TextStyle(color: C.text, fontSize: 15),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
