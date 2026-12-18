import 'dart:ui';
import 'package:flutter/material.dart';

class AppPalette {
  static const Color canvas = Color(0xFFEDF5F7);
  static const Color surface = Color(0xFFF9FDFD);
  static const Color ink = Color(0xFF17313C);
  static const Color deepTeal = Color(0xFF125963);
  static const Color deepSlate = Color(0xFF102B36);
  static const Color seafoam = Color(0xFFB2E6DC);
  static const Color mist = Color(0xFFE1F2F2);
  static const Color outline = Color(0xFFB9D0D5);
  static const Color pine600 = deepTeal;
  static const Color mint400 = seafoam;
  static const Color subtleInk = Color(0xFF405B65);
  static const Color muted = Color(0xFF4F6870);

  // Copper and amber
  static const Color backdropEnd = Color(0xFFD5E9EE);
  static const Color copper800 = Color(0xFF782D31);
  static const Color copper600 = Color(0xFF922F36);
  static const Color copper500 = Color(0xFF9F3840);
  static const Color amber400 = Color(0xFFA2571B);
  static const Color amber200 = Color(0xFF794016);
  static const Color cream50 = Color(0xFFFFF1E5);

  // Scanner glass defaults
  static const Color scannerDefaultTeal = Color(0xFF479C98);
  static const double scannerDefaultOpacity = 0.15;
  static const double scannerDefaultBlur = 14.0;
  static const double scannerDefaultRadius = 23.0;

  static const backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [surface, canvas, backdropEnd],
  );

  static LinearGradient tabGradient(int tab) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [surface, canvas, _tabColors[tab]],
      );

  static const _tabColors = [
    backdropEnd,
    Color(0xFFDDEAF3),
    mist,
    Color(0xFFD6EDEE),
    Color(0xFFE0EDF2),
  ];

  static ThemeData lightTheme() {
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: outline),
    );
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: canvas,
      fontFamilyFallback: const [
        'Noto Sans Tamil',
        'Noto Sans Telugu',
        'Noto Sans Kannada',
        'Noto Sans Malayalam',
      ],
      colorScheme: const ColorScheme.light(
        primary: pine600,
        primaryContainer: backdropEnd,
        onPrimaryContainer: ink,
        secondary: deepTeal,
        secondaryContainer: mist,
        onSecondaryContainer: ink,
        surface: surface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: ink,
        onSurfaceVariant: subtleInk,
        outline: outline,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: deepTeal, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      useMaterial3: true,
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 16,
    this.blur = 12,
    this.tintColor = Colors.white,
    this.tintOpacity = 0.82,
    this.borderColor = AppPalette.outline,
    this.borderOpacity = 0.88,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;
  final Color tintColor;
  final double tintOpacity;
  final Color borderColor;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tintColor.withValues(alpha: tintOpacity),
                tintColor.withValues(alpha: tintOpacity * 0.55),
              ],
            ),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor.withValues(alpha: borderOpacity),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
