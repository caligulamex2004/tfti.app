import 'package:material_ui/material_ui.dart';

/// Signature Layer 4 surface craft accent painted along the bottom edge of
/// `SharedSliverAppBar` and echoed across themed cards.
enum AppThemeCraftAccent {
  /// Daylight: crisp translucent glass hairline.
  glassHairline,

  /// Royal: purple & antique-gold double-rule heraldic frieze.
  gildedCrownFrieze,

  /// CyberPunk: cyan-to-magenta segmented HUD scanline trim.
  cyberScanline,

  /// Yellowjacket: angled obsidian & wasp-gold caution rail.
  hazardRail,

  /// E Pluribus: crimson, parchment & navy letterpress double rule.
  civicLetterpress,

  /// Jade Edge: sculpted stepped jade & mint double bevel edge.
  jadeFacetStep,

  /// El Grito: agave, ivory, carmine & antique-gold stepped greca frieze.
  heritageGrecaFrieze,

  /// Electric Amber: warm copper-to-tangerine incandescent glow rail.
  incandescentCopperRail,

  /// Lip Gloss: iridescent pink-pearl glossy highlight edge.
  pearlGlossEdge,

  /// Lychee Lily: delicate coral-peach-lilac botanical ribbon hairline.
  botanicalRibbon,

  /// Velvet Dust: silky rose-to-plum shimmer rule.
  velvetShimmer,

  /// Lavender Haze: soft pastel violet-to-pink aurora mist trim.
  auroraMist,

  /// Golden Hour: sunlit coral-to-amber horizon rule.
  sunsetHorizon,

  /// Vigilante: brushed slate-cobalt tactical rail.
  tacticalCobaltRail,

  /// Midnight Sky: starlit violet horizon hairline.
  celestialStarline,

  /// Knight Beyond: glowing crimson-blade stealth armor rail.
  crimsonBladeRail,
}

/// Thin horizontal craft accent strip painted along the bottom edge of
/// `SharedSliverAppBar` and miniature Appearance Gallery app bars.
class SliverAppBarCraftTrim extends StatelessWidget {
  const SliverAppBarCraftTrim({
    super.key,
    required this.accent,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tertiaryColor,
    required this.isDark,
    this.height = 4.0,
  });

  final AppThemeCraftAccent accent;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;
  final bool isDark;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CraftTrimPainter(
          accent: accent,
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          tertiaryColor: tertiaryColor,
          isDark: isDark,
        ),
      ),
    );
  }
}

class _CraftTrimPainter extends CustomPainter {
  const _CraftTrimPainter({
    required this.accent,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tertiaryColor,
    required this.isDark,
  });

  final AppThemeCraftAccent accent;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    switch (accent) {
      case AppThemeCraftAccent.glassHairline:
        canvas.drawLine(
          Offset(0, h - 0.75),
          Offset(w, h - 0.75),
          Paint()
            ..color = (isDark ? Colors.white : primaryColor).withValues(
              alpha: 0.22,
            )
            ..strokeWidth = 1.0,
        );

      case AppThemeCraftAccent.gildedCrownFrieze:
        // Double antique-gold hairline with tiny centered diamond crests
        canvas.drawLine(
          Offset(0, h - 3.2),
          Offset(w, h - 3.2),
          Paint()
            ..color = secondaryColor.withValues(alpha: 0.75)
            ..strokeWidth = 1.0,
        );
        canvas.drawLine(
          Offset(0, h - 0.8),
          Offset(w, h - 0.8),
          Paint()
            ..color = primaryColor.withValues(alpha: 0.75)
            ..strokeWidth = 1.2,
        );
        final diamondPaint = Paint()
          ..color = secondaryColor.withValues(alpha: 0.92);
        const step = 22.0;
        final cy = h - 2.0;
        for (double x = 10; x < w - 10; x += step) {
          final p = Path()
            ..moveTo(x, cy - 1.5)
            ..lineTo(x + 1.5, cy)
            ..lineTo(x, cy + 1.5)
            ..lineTo(x - 1.5, cy)
            ..close();
          canvas.drawPath(p, diamondPaint);
        }

      case AppThemeCraftAccent.cyberScanline:
        // Segmented glowing cyan-to-magenta HUD bar
        final segPaint = Paint()
          ..shader = LinearGradient(
            colors: [primaryColor, secondaryColor, tertiaryColor],
          ).createShader(Rect.fromLTWH(0, 0, w, h));
        const dashW = 14.0;
        const gap = 4.0;
        for (double x = 0; x < w; x += dashW + gap) {
          final dw = (x + dashW > w) ? (w - x) : dashW;
          canvas.drawRect(Rect.fromLTWH(x, h - 2.4, dw, 2.0), segPaint);
        }

      case AppThemeCraftAccent.hazardRail:
        // Angled wasp-gold industrial stripe ticks on dark obsidian track
        canvas.drawRect(
          Rect.fromLTWH(0, h - 3.2, w, 3.2),
          Paint()..color = const Color(0xFF141416),
        );
        final stripePaint = Paint()
          ..color = primaryColor.withValues(alpha: 0.92)
          ..strokeWidth = 2.0;
        const step = 12.0;
        for (double x = -4; x < w + 8; x += step) {
          canvas.drawLine(
            Offset(x, h),
            Offset(x + 4.0, h - 3.2),
            stripePaint,
          );
        }
        canvas.drawLine(
          Offset(0, h - 0.5),
          Offset(w, h - 0.5),
          Paint()
            ..color = primaryColor.withValues(alpha: 0.7)
            ..strokeWidth = 0.8,
        );

      case AppThemeCraftAccent.civicLetterpress:
        // Crisp crimson, parchment & constitutional navy horizontal rule
        final rect = Rect.fromLTWH(0, h - 2.6, w, 1.4);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [secondaryColor, const Color(0xFFEDF2F7), primaryColor],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(rect),
        );
        canvas.drawLine(
          Offset(0, h - 0.6),
          Offset(w, h - 0.6),
          Paint()
            ..color = primaryColor.withValues(alpha: 0.55)
            ..strokeWidth = 0.8,
        );

      case AppThemeCraftAccent.jadeFacetStep:
        // Faceted jade & mint stepped double-bevel accent
        canvas.drawLine(
          Offset(0, h - 2.6),
          Offset(w, h - 2.6),
          Paint()
            ..color = tertiaryColor.withValues(alpha: 0.7)
            ..strokeWidth = 1.0,
        );
        final facetPaint = Paint()..color = primaryColor.withValues(alpha: 0.8);
        for (double x = 8; x < w - 8; x += 20) {
          canvas.drawRect(Rect.fromLTWH(x, h - 2.2, 8.0, 1.8), facetPaint);
        }

      case AppThemeCraftAccent.heritageGrecaFrieze:
        // Agave emerald, warm ivory, carmine & antique-gold stepped greca frieze
        canvas.drawRect(
          Rect.fromLTWH(0, h - 3.6, w, 3.6),
          Paint()..color = const Color(0xFF101C17),
        );
        final goldPaint = Paint()
          ..color = tertiaryColor.withValues(alpha: 0.88);
        final greenPaint = Paint()
          ..color = primaryColor.withValues(alpha: 0.9);
        final redPaint = Paint()
          ..color = secondaryColor.withValues(alpha: 0.9);
        var idx = 0;
        for (double x = 4; x < w - 4; x += 14) {
          canvas.drawRect(Rect.fromLTWH(x, h - 2.8, 6.5, 1.8), goldPaint);
          canvas.drawRect(
            Rect.fromLTWH(x + 8.5, h - 2.4, 3.0, 1.4),
            idx.isEven ? greenPaint : redPaint,
          );
          idx++;
        }

      case AppThemeCraftAccent.incandescentCopperRail:
        final rect = Rect.fromLTWH(0, h - 2.4, w, 2.0);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                const Color(0xFF5A2506),
                primaryColor,
                tertiaryColor,
                primaryColor,
                const Color(0xFF5A2506),
              ],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.pearlGlossEdge:
        final rect = Rect.fromLTWH(0, h - 2.6, w, 2.2);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                primaryColor.withValues(alpha: 0.7),
                Colors.white.withValues(alpha: 0.9),
                secondaryColor.withValues(alpha: 0.85),
              ],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.botanicalRibbon:
        final rect = Rect.fromLTWH(0, h - 2.2, w, 1.8);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [secondaryColor, tertiaryColor, primaryColor],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.velvetShimmer:
        final rect = Rect.fromLTWH(0, h - 2.2, w, 1.8);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                secondaryColor.withValues(alpha: 0.45),
                primaryColor.withValues(alpha: 0.85),
                tertiaryColor.withValues(alpha: 0.7),
                secondaryColor.withValues(alpha: 0.45),
              ],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.auroraMist:
        final rect = Rect.fromLTWH(0, h - 2.4, w, 2.0);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                primaryColor.withValues(alpha: 0.55),
                tertiaryColor.withValues(alpha: 0.7),
                secondaryColor.withValues(alpha: 0.55),
              ],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.sunsetHorizon:
        final rect = Rect.fromLTWH(0, h - 2.2, w, 1.8);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [primaryColor, secondaryColor, tertiaryColor],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.tacticalCobaltRail:
        canvas.drawLine(
          Offset(0, h - 1.8),
          Offset(w, h - 1.8),
          Paint()
            ..color = primaryColor.withValues(alpha: 0.75)
            ..strokeWidth = 1.6,
        );
        canvas.drawLine(
          Offset(0, h - 0.4),
          Offset(w, h - 0.4),
          Paint()
            ..color = tertiaryColor.withValues(alpha: 0.35)
            ..strokeWidth = 0.8,
        );

      case AppThemeCraftAccent.celestialStarline:
        final rect = Rect.fromLTWH(0, h - 1.8, w, 1.4);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                primaryColor.withValues(alpha: 0.25),
                primaryColor.withValues(alpha: 0.9),
                Colors.white.withValues(alpha: 0.7),
                primaryColor.withValues(alpha: 0.9),
                primaryColor.withValues(alpha: 0.25),
              ],
            ).createShader(rect),
        );

      case AppThemeCraftAccent.crimsonBladeRail:
        final rect = Rect.fromLTWH(0, h - 2.4, w, 2.0);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                const Color(0xFF3B0A0A),
                primaryColor,
                tertiaryColor,
                primaryColor,
                const Color(0xFF3B0A0A),
              ],
            ).createShader(rect),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _CraftTrimPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.tertiaryColor != tertiaryColor ||
        oldDelegate.isDark != isDark;
  }
}
