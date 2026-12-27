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
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 2,
          shadowColor: primary.withValues(alpha: 0.35),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 2,
          shadowColor: primary.withValues(alpha: 0.30),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          side: const BorderSide(color: border),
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


/// زرار 3D خفيف: تدرّج بسيط + ظل + إحساس بالضغط، وإيموجي حقيقي على يمين النص
class AppPressableButton extends StatefulWidget {
  const AppPressableButton({
    super.key,
    required this.label,
    this.icon,
    required this.fg,
    required this.bg,
    required this.onTap,
    this.height,
    this.fontSize = 12.5,
    this.iconSize = 20,
  });

  final String label;
  final IconData? icon;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;
  final double? height;
  final double fontSize;
  final double iconSize;

  @override
  State<AppPressableButton> createState() => _AppPressableButtonState();
}

class _AppPressableButtonState extends State<AppPressableButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        height: widget.height,
        transform: Matrix4.translationValues(0, _down ? 2 : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(Colors.white.withValues(alpha: 0.18), widget.bg),
              Color.alphaBlend(Colors.black.withValues(alpha: 0.06), widget.bg),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: widget.fg.withValues(alpha: 0.28)),
          boxShadow: _down
              ? const []
              : [
                  BoxShadow(
                    color: widget.fg.withValues(alpha: 0.20),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, color: widget.fg, size: widget.iconSize),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: widget.fg,
                    fontWeight: FontWeight.w800,
                    fontSize: widget.fontSize),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
