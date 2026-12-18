import 'dart:ui';
import 'package:flutter/material.dart';

class AppPalette {
  static const Color canvas = Color(0xFFF2EDFF);
  static const Color surface = Color(0xFFFFFAFF);
  static const Color lightAccent = Color(0xFF4938B2);
  static const Color nightSurface = Color(0xFF221C38);
  static const Color nightAccent = Color(0xFFCEC0FF);
  static const Color ink = Color(0xFF17313C);
  static const Color deepTeal = Color(0xFF125963);
  static const Color deepSlate = Color(0xFF102B36);
  static const Color seafoam = Color(0xFFB2E6DC);
  static const Color mist = Color(0xFFE1F2F2);
  static const Color outline = Color(0xFF9B8AAE);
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
            primary: nightAccent,
            onPrimary: Color(0xFF261754),
            primaryContainer: Color(0xFF46376B),
            onPrimaryContainer: Color(0xFFF0E7FF),
            secondary: Color(0xFF92E1EB),
            onSecondary: Color(0xFF102E37),
            secondaryContainer: Color(0xFF254553),
            onSecondaryContainer: Color(0xFFD1F5FF),
            surface: nightSurface,
            onSurface: Color(0xFFF9F2FF),
            onSurfaceVariant: Color(0xFFD5C9E6),
            outline: Color(0xFF9181AB),
          )
        : const ColorScheme.light(
            primary: lightAccent,
            primaryContainer: Color(0xFFE6DEFF),
            onPrimaryContainer: Color(0xFF2B1A72),
            secondary: Color(0xFF962E69),
            secondaryContainer: Color(0xFFFAD9ED),
            onSecondaryContainer: Color(0xFF5B1942),
            surface: surface,
            onSurface: Color(0xFF251B39),
            onSurfaceVariant: Color(0xFF5B4D70),
            outline: outline,
          );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outline),
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF181326) : canvas,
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

  // Map the sepia artwork to a cool, mode-specific tonal range.
  static const _nightTones = ColorFilter.matrix(<double>[
    0.12, 0.36, 0.04, 0, 14,
    0.10, 0.30, 0.04, 0, 10,
    0.17, 0.50, 0.06, 0, 30,
    0, 0, 0, 1, 0,
  ]);
  static const _dayTones = ColorFilter.matrix(<double>[
    0.10, 0.30, 0.04, 0, 139,
    0.11, 0.33, 0.04, 0, 131,
    0.06, 0.18, 0.02, 0, 184,
    0, 0, 0, 1, 0,
  ]);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: dark ? _nightTones : _dayTones,
          child: Image.asset(
            'assets/images/sepia-florals.jpg',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0x88141027), Color(0x25242349)]
                  : const [Color(0xD1F2F0FF), Color(0x99FFDDEF)],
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
