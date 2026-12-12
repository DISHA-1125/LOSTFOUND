import 'dart:ui';
import 'package:flutter/material.dart';

class AppPalette {
  static const Color canvas = Color(0xFFE7E1EB);
  static const Color surface = Color(0xFFF8F4EF);
  static const Color ink = Color(0xFF251B30);
  static const Color aubergine = Color(0xFF45294F);
  static const Color obsidian = Color(0xFF221929);
  static const Color champagne = Color(0xFFD9B881);
  static const Color silk = Color(0xFFF0E2CE);
  static const Color outline = Color(0xFFD1C3D4);
  static const Color pine600 = aubergine;
  static const Color mint400 = champagne;
  static const Color subtleInk = Color(0xFF594961);
  static const Color muted = Color(0xFF64566B);

  // Copper and amber
  static const Color backdropEnd = Color(0xFFDCD0E2);
  static const Color copper800 = Color(0xFF782D31);
  static const Color copper600 = Color(0xFF922F36);
  static const Color copper500 = Color(0xFF9F3840);
  static const Color amber400 = Color(0xFFA2571B);
  static const Color amber200 = Color(0xFF794016);
  static const Color cream50 = Color(0xFFFFF1E5);

  // Scanner glass defaults
  static const Color scannerDefaultTeal = Color(0xFF9E82A8);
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
    Color(0xFFE0D5E5),
    silk,
    Color(0xFFD9CDDF),
    Color(0xFFE5D9DD),
  ];

  static ThemeData lightTheme() {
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
        secondary: copper500,
        secondaryContainer: silk,
        onSecondaryContainer: ink,
        surface: surface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: ink,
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
    this.tintOpacity = 0.58,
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
                tintColor.withValues(alpha: tintOpacity * 0.35),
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
