import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bolo design tokens taken from the Figma file.
class BoloColors {
  BoloColors._();
  static const mint = Color(0xFFA6F1E3);
  static const lightMint = Color(0xFFDFFFF7);
  static const paleMint = Color(0xFFEFFDF9);
  static const turquoise = Color(0xFF20BBD2);
  static const darkTurquoise = Color(0xFF159BAE);
  static const green = Color(0xFF78D900);
  static const darkGreen = Color(0xFF43B900);
  static const orange = Color(0xFFFF941F);
  static const deepOrange = Color(0xFFF47B16);
  static const purple = Color(0xFFA45BE8);
  static const deepPurple = Color(0xFF8A44D6);
  static const blue = Color(0xFF259BEA);
  static const darkBlue = Color(0xFF1689D6);
  static const darkText = Color(0xFF174B56);
  static const brownText = Color(0xFF6B3A1E);
  static const mutedText = Color(0xFF5E8A90);
  static const white = Color(0xFFFFFFFF);
  static const yellow = Color(0xFFFFD60A);
  static const coral = Color(0xFFFF6B57);
  static const shadowTeal = Color(0xFF5FD3DB);
  static const cardBorder = Color(0xFFCDEFE8);
  static const jungleDark = Color(0xFF2FA866);
  static const jungleLight = Color(0xFF9BE22B);
  static const path = Color(0xFFFFE27A);
}

class BoloText {
  BoloText._();
  static TextStyle display(double size, {Color color = BoloColors.blue, FontWeight weight = FontWeight.w700}) =>
      GoogleFonts.fredoka(fontSize: size, color: color, fontWeight: weight, height: 1.1);

  static TextStyle body(double size, {Color color = BoloColors.darkText, FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.fredoka(fontSize: size, color: color, fontWeight: weight);

  /// Urdu text uses Nastaliq. Always render inside an RTL [Directionality] (see UrduText widget).
  static TextStyle urdu(double size, {Color color = BoloColors.brownText}) =>
      GoogleFonts.notoNastaliqUrdu(fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1.9);
}

ThemeData buildBoloTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: BoloColors.turquoise,
      primary: BoloColors.blue,
      secondary: BoloColors.green,
      surface: BoloColors.white,
    ),
    scaffoldBackgroundColor: BoloColors.mint,
  );
  final text = GoogleFonts.fredokaTextTheme(base.textTheme).apply(
    bodyColor: BoloColors.darkText,
    displayColor: BoloColors.darkText,
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: BoloColors.mint,
      foregroundColor: BoloColors.darkText,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: BoloText.display(22, color: BoloColors.brownText),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BoloColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: BoloText.body(15, color: const Color(0xFFB59A86)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: BoloColors.cardBorder, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: BoloColors.turquoise, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: BoloColors.coral, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: BoloColors.darkText,
      contentTextStyle: BoloText.body(14, color: Colors.white),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? BoloColors.blue : const Color(0xFFD5EEE8),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
