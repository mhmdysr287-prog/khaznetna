import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// الهوية الدافية المبهجة والمريحة للعين لتطبيق خزنتنا
class AppTheme {
  static const Color bg = Color(0xFFF6F8F4);           // كريمي هادئ مريح للعين
  static const Color bgWarm = Color(0xFFEDF4EE);       // لمسة نعناع باهتة
  static const Color surface = Color(0xFFFFFFFF);      // أبيض ناعم
  static const Color surfaceSoft = Color(0xFFF0F4EF);  // حقول وأزرار ناعمة
  static const Color border = Color(0xFFDDE7DC);       // حدود لطيفة غير حادة

  static const Color primary = Color(0xFF3E8E68);      // أخضر مريمي دافي
  static const Color primarySoft = Color(0xFFE3F2E8);
  static const Color honey = Color(0xFFE39E2B);        // عسلي مبهج
  static const Color honeySoft = Color(0xFFFFF4DC);
  static const Color sky = Color(0xFF3D82C4);          // أزرق سماوي هادي
  static const Color skySoft = Color(0xFFE5F1FC);
  static const Color coral = Color(0xFFD96459);        // مرجاني لطيف غير مؤذي
  static const Color coralSoft = Color(0xFFFCEAE8);

  static const Color textMain = Color(0xFF1F2E26);     // أخضر فحمي ناعم للقراءة
  static const Color textMuted = Color(0xFF66786D);

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: honey,
        surface: surface,
        error: coral,
      ),
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: textMain,
        displayColor: textMain,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: textMain,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        labelStyle: const TextStyle(color: textMuted),
        hintStyle: const TextStyle(color: textMuted),
      ),
    );
  }
}
