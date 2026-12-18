import 'dart:ui';
import 'package:flutter/material.dart';

class AppPalette {
  static const Color canvas = Color(0xFFF4E9DB);
  static const Color surface = Color(0xFFFFF9F1);
  static const Color ink = Color(0xFF17313C);
  static const Color deepTeal = Color(0xFF125963);
  static const Color deepSlate = Color(0xFF102B36);
  static const Color seafoam = Color(0xFFB2E6DC);
  static const Color mist = Color(0xFFE1F2F2);
  static const Color outline = Color(0xFFCDB9A7);
  static const Color pine600 = deepTeal;
  static const Color mint400 = seafoam;
  static const Color subtleInk = Color(0xFF405B65);
  static const Color muted = Color(0xFF4F6870);

  // Copper and amber
  static const Color backdropEnd = Color(0xFFEAD9C8);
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

  static ThemeData lightTheme() => _theme(false);
  static ThemeData darkTheme() => _theme(true);

  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFF4BE8C)
          : amber200;

  static ThemeData _theme(bool dark) {
    final scheme = dark
        ? const ColorScheme.dark(
            primary: seafoam,
            onPrimary: deepSlate,
            secondary: seafoam,
            onSecondary: deepSlate,
            secondaryContainer: Color(0xFF254947),
            onSecondaryContainer: Color(0xFFE1F2F2),
            surface: Color(0xFF28211E),
            onSurface: Color(0xFFFFF3E7),
            onSurfaceVariant: Color(0xFFD9C7BB),
            outline: Color(0xFF9A8173),
          )
        : const ColorScheme.light(
            primary: pine600,
            primaryContainer: backdropEnd,
            onPrimaryContainer: ink,
            secondary: deepTeal,
            secondaryContainer: mist,
            onSecondaryContainer: ink,
            surface: surface,
            onSurface: ink,
            onSurfaceVariant: subtleInk,
            outline: outline,
          );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outline),
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF1C1715) : canvas,
      fontFamilyFallback: const [
        'Noto Sans Tamil',
        'Noto Sans Telugu',
        'Noto Sans Kannada',
        'Noto Sans Malayalam',
      ],
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surface,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 2),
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

class FloralBackdrop extends StatelessWidget {
  const FloralBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/sepia-florals.jpg',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: Theme.of(context).brightness == Brightness.dark
                  ? const [Color(0xEA1C1715), Color(0xBE241916)]
                  : const [Color(0xE6FFF9F1), Color(0xBAF4E9DB)],
            ),
          ),
        ),
        child,
      ],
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
    this.tintColor,
    this.tintOpacity = 0.82,
    this.borderColor,
    this.borderOpacity = 0.88,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;
  final Color? tintColor;
  final double tintOpacity;
  final Color? borderColor;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = tintColor ?? scheme.surface;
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
                tint.withValues(alpha: tintOpacity),
                tint.withValues(alpha: tintOpacity * 0.55),
              ],
            ),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: (borderColor ?? scheme.outline).withValues(alpha: borderOpacity),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
