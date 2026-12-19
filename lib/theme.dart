import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان التطبيق (ثيم أخضر)
class C {
  static const bg = Color(0xFF0B1712);
  static const card = Color(0xFF13251D);
  static const tile = Color(0xFF1B3428);
  static const line = Color(0xFF21392D);
  static const line2 = Color(0xFF35574A);
  static const text = Color(0xFFEAF5EE);
  static const muted = Color(0xFFA9C4B5);
  static const dim = Color(0xFF7E9C8C);
  static const accent = Color(0xFF34D399);
  static const onAccent = Color(0xFF04281A);
  static const gold = Color(0xFF9BE8C6);
  static const ok = Color(0xFF8FD6A0);
  static const bad = Color(0xFFF2907F);
  static const badBg = Color(0xFF2E1A18);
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
