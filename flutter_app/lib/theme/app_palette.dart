import 'dart:ui';
import 'package:flutter/material.dart';

class AppPalette {
  static const Color canvas = Color(0xFFF5EADB);
  static const Color surface = Color(0xFFFFF8EC);
  static const Color lightAccent = Color(0xFF15595C);
  static const Color nightSurface = Color(0xFF23282F);
  static const Color nightAccent = Color(0xFF9BE2D6);
  static const Color plum = Color(0xFF704561);
  static const Color peach = Color(0xFFF5C59F);
  static const Color ink = Color(0xFF17313C);
  static const Color deepTeal = Color(0xFF125963);
  static const Color deepSlate = Color(0xFF102B36);
  static const Color seafoam = Color(0xFFB2E6DC);
  static const Color mist = Color(0xFFE1F2F2);
  static const Color outline = Color(0xFFAA8D7B);
  static const Color pine600 = deepTeal;
  static const Color mint400 = seafoam;
  static const Color subtleInk = Color(0xFF405B65);
  static const Color muted = Color(0xFF4F6870);
  static const Color ivoryPanel = Color(0xFFFFF4EA);
  static const Color plumPanel = Color(0xFF30242E);
  static const Color roseInk = Color(0xFF843D55);
  static const Color roseLight = Color(0xFFF1ACBA);
  static const Color rosePanel = Color(0xFFF3D6DC);
  static const Color plumAccentPanel = Color(0xFF623B50);

  // Copper and amber
  static const Color backdropEnd = Color(0xFFEAD9C8);
  static const Color copper800 = Color(0xFF782D31);
  static const Color copper600 = Color(0xFF922F36);
  static const Color copper500 = Color(0xFF9F3840);
  static const Color amber400 = Color(0xFFA2571B);
  static const Color amber200 = Color(0xFF794016);
  static const Color cream50 = Color(0xFFFFF1E5);

  // Scanner glass defaults
  static const Color scannerDefaultRose = Color(0xFFA86378);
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
            primary: roseLight,
            onPrimary: Color(0xFF462439),
            primaryContainer: plumAccentPanel,
            onPrimaryContainer: Color(0xFFFFE5EB),
            secondary: peach,
            onSecondary: Color(0xFF3D261B),
            secondaryContainer: Color(0xFF543729),
            onSecondaryContainer: Color(0xFFFFE0CB),
            tertiary: Color(0xFFE2B7D3),
            onTertiary: Color(0xFF45253A),
            tertiaryContainer: Color(0xFF513649),
            onTertiaryContainer: Color(0xFFF9DCEF),
            surface: plumPanel,
            onSurface: Color(0xFFFFF4E8),
            onSurfaceVariant: Color(0xFFE3CFC2),
            outline: Color(0xFFA48291),
          )
        : const ColorScheme.light(
            primary: roseInk,
            primaryContainer: rosePanel,
            onPrimaryContainer: Color(0xFF53273A),
            secondary: Color(0xFF8A492B),
            secondaryContainer: Color(0xFFF8D7BD),
            onSecondaryContainer: Color(0xFF63301B),
            tertiary: plum,
            onTertiary: Colors.white,
            tertiaryContainer: Color(0xFFF0D9E7),
            onTertiaryContainer: Color(0xFF4D2D44),
            surface: ivoryPanel,
            onSurface: Color(0xFF29242B),
            onSurfaceVariant: Color(0xFF59474B),
            outline: Color(0xFF9E6E7D),
          );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outline),
    );
    final theme = ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF1C2026) : canvas,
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
    final text = theme.textTheme;
    TextStyle? serif(TextStyle? style) =>
        style?.copyWith(fontFamily: 'Noto Serif', letterSpacing: 0);
    return theme.copyWith(
      textTheme: text.copyWith(
        displayLarge: serif(text.displayLarge),
        displayMedium: serif(text.displayMedium),
        displaySmall: serif(text.displaySmall),
        headlineLarge: serif(text.headlineLarge),
        headlineMedium: serif(text.headlineMedium),
        headlineSmall: serif(text.headlineSmall),
        titleLarge: serif(text.titleLarge),
        titleMedium: serif(text.titleMedium),
      ),
    );
  }
}

class PlushBackdrop extends StatelessWidget {
  const PlushBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/rose-ribbons.jpg',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0, 0.48, 1],
              colors: dark
                  ? const [Color(0xB2221B21), Color(0x50351E27), Color(0xAE2A1D26)]
                  : const [Color(0xBDF8EADC), Color(0x94F5E0DB), Color(0xBCF3CED6)],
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
