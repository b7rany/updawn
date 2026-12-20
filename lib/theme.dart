import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان التطبيق (ثيم أزرق)
class C {
  static const bg = Color(0xFF0B1422);
  static const card = Color(0xFF142238);
  static const tile = Color(0xFF1C304B);
  static const line = Color(0xFF263D5B);
  static const line2 = Color(0xFF3A587D);
  static const text = Color(0xFFEAF2FF);
  static const muted = Color(0xFFAFC2DC);
  static const dim = Color(0xFF829AB9);
  static const accent = Color(0xFF3B82F6);
  static const onAccent = Color(0xFF071B38);
  static const gold = Color(0xFFA9CCFF);
  static const ok = Color(0xFF8FC5FF);
  static const bad = Color(0xFFF2909A);
  static const badBg = Color(0xFF301B2A);
  static const badLine = Color(0xFF8A4A62);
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
