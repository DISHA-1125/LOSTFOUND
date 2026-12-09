import 'dart:ui';
import 'package:flutter/material.dart';

/// User-specified dual-ramp palette:
/// Cool Navy -> Ice Blue & Deep Crimson -> Blush Rose.
class AppPalette {
  // Navy -> Ice scale
  static const Color navy900 = Color(0xFF223A5E);
  static const Color navy800 = Color(0xFF355982);
  static const Color blue600 = Color(0xFF4D79A8);
  static const Color blue400 = Color(0xFF6E9ECC);
  static const Color ice300 = Color(0xFF9FC0E3);
  static const Color ice100 = Color(0xFFD0E1F2);
  static const Color ice50 = Color(0xFFF3F8FD);

  // Deep Crimson -> Blush scale
  static const Color crimson950 = Color(0xFF2B0710);
  static const Color crimson800 = Color(0xFF5C0F21);
  static const Color crimson600 = Color(0xFF921733);
  static const Color crimson500 = Color(0xFFC82A4C);
  static const Color rose400 = Color(0xFFE4677F);
  static const Color rose200 = Color(0xFFF2A9B7);
  static const Color blush50 = Color(0xFFFCE3E8);

  // Scanner Glassmorphism defaults (rgba(64, 176, 172, 0.22), blur 40, border 1px solid #40B0AC, radius 23)
  static const Color scannerDefaultTeal = Color.fromRGBO(64, 176, 172, 1.0);
  static const double scannerDefaultOpacity = 0.22;
  static const double scannerDefaultBlur = 40.0;
  static const double scannerDefaultRadius = 23.0;

  static ThemeData darkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navy900,
      colorScheme: const ColorScheme.dark(
        primary: blue400,
        secondary: crimson500,
        surface: navy800,
        onPrimary: ice50,
        onSecondary: blush50,
        onSurface: ice50,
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
    this.borderRadius = 24,
    this.blur = 22,
    this.tintColor = AppPalette.ice100,
    this.tintOpacity = 0.12,
    this.borderColor = AppPalette.ice300,
    this.borderOpacity = 0.26,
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
            color: tintColor.withValues(alpha: tintOpacity),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor.withValues(alpha: borderOpacity),
              width: 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.18),
                blurRadius: 32,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
