import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../utils/theme_provider.dart';
import 'app_theme_borders.dart';
import 'app_theme_craft.dart';
import 'app_theme_icons.dart';
import 'app_theme_shapes.dart';

/// 4-Layer UI Personality tokens (Geometry, Typography, Icon Family, and
/// Surface Craft) attached to `ThemeData` as a [ThemeExtension].
@immutable
class AppThemePersonality extends ThemeExtension<AppThemePersonality> {
  const AppThemePersonality({
    required this.theme,
    required this.displayName,
    required this.craftTag,
    required this.tagline,
    required this.isDark,
    required this.swatchColors,
    required this.displayFontFamily,
    required this.displayFontWeight,
    required this.displayLetterSpacing,
    required this.displayTitleScale,
    required this.shapeStyle,
    required this.iconFamily,
    required this.craftAccent,
    required this.borderWidth,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.tertiaryAccent,
    required this.cardBorderColor,
    this.glowColor,
    this.hasCardGlow = false,
  });

  final AppTheme theme;
  final String displayName;
  final String craftTag;
  final String tagline;
  final bool isDark;
  final List<Color> swatchColors;

  /// Bundled offline Display font family (null falls back cleanly to system font
  /// until the theme's batch font is registered in pubspec.yaml).
  final String? displayFontFamily;
  final FontWeight displayFontWeight;
  final double displayLetterSpacing;

  /// Slight scale factor for naturally wide display fonts (e.g. Orbitron,
  /// Cinzel, Syne) so headers never clip on narrow 360px screens.
  final double displayTitleScale;

  final AppThemeShapeStyle shapeStyle;
  final AppThemeIconFamily iconFamily;
  final AppThemeCraftAccent craftAccent;
  final double borderWidth;

  final Color primaryAccent;
  final Color secondaryAccent;
  final Color tertiaryAccent;
  final Color cardBorderColor;
  final Color? glowColor;
  final bool hasCardGlow;

  AppThemeIcons get icons => AppThemeIcons.forFamily(iconFamily);

  // --- GEOMETRY RADII ---
  double get cardRadius => switch (shapeStyle) {
    AppThemeShapeStyle.modernSoft => 20.0,
    AppThemeShapeStyle.gildedEditorial => 12.0,
    AppThemeShapeStyle.cyberChamfer => 12.0,
    AppThemeShapeStyle.tacticalSharp => 6.0,
    AppThemeShapeStyle.civicTailored => 8.0,
    AppThemeShapeStyle.carvedBevel => 10.0,
    AppThemeShapeStyle.heritageCraft => 6.0,
    AppThemeShapeStyle.forgedIndustrial => 8.0,
    AppThemeShapeStyle.plushGloss => 28.0,
    AppThemeShapeStyle.botanicalSquircle => 24.0,
    AppThemeShapeStyle.loungeEditorial => 18.0,
    AppThemeShapeStyle.cloudPillow => 26.0,
    AppThemeShapeStyle.editorialWarm => 18.0,
    AppThemeShapeStyle.celestialSmooth => 20.0,
  };

  double get buttonRadius => switch (shapeStyle) {
    AppThemeShapeStyle.modernSoft => 14.0,
    AppThemeShapeStyle.gildedEditorial => 8.0,
    AppThemeShapeStyle.cyberChamfer => 10.0,
    AppThemeShapeStyle.tacticalSharp => 4.0,
    AppThemeShapeStyle.civicTailored => 6.0,
    AppThemeShapeStyle.carvedBevel => 8.0,
    AppThemeShapeStyle.heritageCraft => 6.0,
    AppThemeShapeStyle.forgedIndustrial => 6.0,
    AppThemeShapeStyle.plushGloss => 999.0,
    AppThemeShapeStyle.botanicalSquircle => 18.0,
    AppThemeShapeStyle.loungeEditorial => 12.0,
    AppThemeShapeStyle.cloudPillow => 999.0,
    AppThemeShapeStyle.editorialWarm => 14.0,
    AppThemeShapeStyle.celestialSmooth => 16.0,
  };

  double get pillRadius => switch (shapeStyle) {
    AppThemeShapeStyle.modernSoft => 20.0,
    AppThemeShapeStyle.gildedEditorial => 6.0,
    AppThemeShapeStyle.cyberChamfer => 6.0,
    AppThemeShapeStyle.tacticalSharp => 4.0,
    AppThemeShapeStyle.civicTailored => 6.0,
    AppThemeShapeStyle.carvedBevel => 6.0,
    AppThemeShapeStyle.heritageCraft => 6.0,
    AppThemeShapeStyle.forgedIndustrial => 6.0,
    AppThemeShapeStyle.plushGloss => 999.0,
    AppThemeShapeStyle.botanicalSquircle => 18.0,
    AppThemeShapeStyle.loungeEditorial => 12.0,
    AppThemeShapeStyle.cloudPillow => 999.0,
    AppThemeShapeStyle.editorialWarm => 20.0,
    AppThemeShapeStyle.celestialSmooth => 999.0,
  };

  BorderRadius get cardBorderRadius => BorderRadius.circular(cardRadius);
  BorderRadius get buttonBorderRadius => BorderRadius.circular(buttonRadius);
  BorderRadius get pillBorderRadius => BorderRadius.circular(pillRadius);

  // --- OUTLINED BORDERS ---
  OutlinedBorder cardShape({Color? borderColor, double? borderWidth}) {
    final side = BorderSide(
      color: borderColor ?? cardBorderColor,
      width: borderWidth ?? this.borderWidth,
    );
    return switch (shapeStyle) {
      AppThemeShapeStyle.gildedEditorial => GildedCrestBorder(
        radius: cardRadius,
        side: side,
        gildColor: secondaryAccent,
        showInnerFrame: true,
      ),
      AppThemeShapeStyle.cyberChamfer => CyberHudBorder(
        chamfer: cardRadius,
        side: side,
        accentColor: primaryAccent,
        secondaryAccentColor: secondaryAccent,
        showBrackets: true,
      ),
      AppThemeShapeStyle.tacticalSharp => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: side,
      ),
      AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: side,
      ),
      AppThemeShapeStyle.heritageCraft => HeritageCraftBorder(
        radius: cardRadius,
        side: side,
        goldAccentColor: tertiaryAccent,
        showInnerFrame: true,
      ),
      AppThemeShapeStyle.plushGloss => GlossyPillBorder(
        radius: cardRadius,
        side: side,
        showSheen: true,
      ),
      AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius * 1.4),
        side: side,
      ),
      _ => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: side,
      ),
    };
  }

  OutlinedBorder buttonShape({BorderSide side = BorderSide.none}) {
    return switch (shapeStyle) {
      AppThemeShapeStyle.gildedEditorial => GildedCrestBorder(
        radius: buttonRadius,
        side: side,
        gildColor: secondaryAccent,
        showInnerFrame: false,
      ),
      AppThemeShapeStyle.cyberChamfer => CyberHudBorder(
        chamfer: buttonRadius,
        side: side,
        accentColor: primaryAccent,
        secondaryAccentColor: secondaryAccent,
        showBrackets: false,
      ),
      AppThemeShapeStyle.tacticalSharp => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
        side: side,
      ),
      AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
        side: side,
      ),
      AppThemeShapeStyle.heritageCraft => HeritageCraftBorder(
        radius: buttonRadius,
        side: side,
        goldAccentColor: tertiaryAccent,
        showInnerFrame: false,
      ),
      AppThemeShapeStyle.plushGloss => GlossyPillBorder(
        radius: 999.0,
        side: side,
        showSheen: true,
      ),
      AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius * 1.4),
        side: side,
      ),
      AppThemeShapeStyle.cloudPillow => StadiumBorder(side: side),
      _ => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
        side: side,
      ),
    };
  }

  OutlinedBorder pillShape({Color? borderColor, double? borderWidth}) {
    final side = borderColor == null
        ? BorderSide.none
        : BorderSide(
            color: borderColor,
            width: borderWidth ?? this.borderWidth,
          );
    return switch (shapeStyle) {
      AppThemeShapeStyle.cyberChamfer => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(pillRadius),
        side: side,
      ),
      AppThemeShapeStyle.tacticalSharp => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(pillRadius),
        side: side,
      ),
      AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(pillRadius),
        side: side,
      ),
      AppThemeShapeStyle.plushGloss => StadiumBorder(side: side),
      AppThemeShapeStyle.cloudPillow => StadiumBorder(side: side),
      AppThemeShapeStyle.celestialSmooth => StadiumBorder(side: side),
      AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(pillRadius * 1.4),
        side: side,
      ),
      _ => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(pillRadius),
        side: side,
      ),
    };
  }

  OutlinedBorder dialogShape({Color? borderColor, double? borderWidth}) {
    return cardShape(
      borderColor: borderColor ?? cardBorderColor,
      borderWidth: borderWidth ?? this.borderWidth,
    );
  }

  OutlinedBorder sheetShape() {
    return switch (shapeStyle) {
      AppThemeShapeStyle.cyberChamfer ||
      AppThemeShapeStyle.carvedBevel => const BeveledRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      AppThemeShapeStyle.tacticalSharp => const BeveledRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
      ),
      AppThemeShapeStyle.civicTailored ||
      AppThemeShapeStyle.heritageCraft ||
      AppThemeShapeStyle.forgedIndustrial => const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      AppThemeShapeStyle.plushGloss ||
      AppThemeShapeStyle.cloudPillow => const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      AppThemeShapeStyle.botanicalSquircle => const ContinuousRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
      ),
      _ => const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    };
  }

  ShapeBorder get fabShape => switch (shapeStyle) {
    AppThemeShapeStyle.cyberChamfer => BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: secondaryAccent.withValues(alpha: 0.7), width: 1.5),
    ),
    AppThemeShapeStyle.tacticalSharp => BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    ),
    AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
    AppThemeShapeStyle.gildedEditorial => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: secondaryAccent, width: 1.6),
    ),
    AppThemeShapeStyle.civicTailored ||
    AppThemeShapeStyle.forgedIndustrial => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
    AppThemeShapeStyle.heritageCraft => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: tertiaryAccent.withValues(alpha: 0.8), width: 1.4),
    ),
    AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(36),
    ),
    _ => const CircleBorder(),
  };

  ShapeBorder get navIndicatorShape => switch (shapeStyle) {
    AppThemeShapeStyle.cyberChamfer ||
    AppThemeShapeStyle.tacticalSharp ||
    AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    ),
    AppThemeShapeStyle.gildedEditorial ||
    AppThemeShapeStyle.civicTailored ||
    AppThemeShapeStyle.heritageCraft ||
    AppThemeShapeStyle.forgedIndustrial => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    ),
    AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(22),
    ),
    _ => const StadiumBorder(),
  };

  ShapeBorder get medallionShape => switch (shapeStyle) {
    AppThemeShapeStyle.cyberChamfer ||
    AppThemeShapeStyle.tacticalSharp ||
    AppThemeShapeStyle.carvedBevel => BeveledRectangleBorder(
      borderRadius: BorderRadius.circular(6),
    ),
    AppThemeShapeStyle.gildedEditorial => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: secondaryAccent.withValues(alpha: 0.65), width: 1),
    ),
    AppThemeShapeStyle.civicTailored ||
    AppThemeShapeStyle.heritageCraft ||
    AppThemeShapeStyle.forgedIndustrial => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    ),
    AppThemeShapeStyle.botanicalSquircle => ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    ),
    _ => const CircleBorder(),
  };

  // --- SURFACE DECORATION ---
  ShapeDecoration cardDecoration(
    BuildContext context, {
    Color? color,
    Color? borderColor,
    double? borderWidth,
    bool elevated = true,
  }) {
    final effectiveColor = color ?? Theme.of(context).cardColor;
    final List<BoxShadow> shadows;
    if (!elevated) {
      shadows = const [];
    } else if (hasCardGlow && glowColor != null) {
      shadows = [
        BoxShadow(
          color: glowColor!.withValues(alpha: isDark ? 0.22 : 0.14),
          blurRadius: 16,
          spreadRadius: 0.5,
          offset: const Offset(0, 4),
        ),
      ];
    } else {
      shadows = [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ];
    }

    return ShapeDecoration(
      color: effectiveColor,
      shape: cardShape(borderColor: borderColor, borderWidth: borderWidth),
      shadows: shadows,
    );
  }

  // --- TYPOGRAPHY ---
  TextStyle displayStyle({
    required double fontSize,
    Color? color,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: fontSize * displayTitleScale,
      fontWeight: fontWeight ?? displayFontWeight,
      letterSpacing: letterSpacing ?? displayLetterSpacing,
      color: color,
      height: height,
      shadows: shadows,
    );
  }

  TextStyle ctaTextStyle({
    required double fontSize,
    Color? color,
    FontWeight? fontWeight,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: fontSize * displayTitleScale,
      fontWeight: fontWeight ?? FontWeight.w800,
      letterSpacing: displayLetterSpacing,
      color: color,
    );
  }

  static AppThemePersonality of(BuildContext context) {
    return Theme.of(context).extension<AppThemePersonality>() ??
        forTheme(AppTheme.original);
  }

  /// Returns the 4-layer personality configuration for [theme].
  ///
  /// In Phase 0, all 16 themes carry complete gallery metadata and baseline
  /// `modernSoft` geometry so existing tests remain green while Phases 2–5
  /// activate each batch's bespoke fonts, shapes, icons, and craft accents.
  static AppThemePersonality forTheme(AppTheme theme) {
    return switch (theme) {
      // --- 8 LIGHT THEMES ---
      AppTheme.original => const AppThemePersonality(
        theme: AppTheme.original,
        displayName: 'Daylight',
        craftTag: 'Modern Soft',
        tagline: 'Crisp sunlit sky with clean modern geometry',
        isDark: false,
        swatchColors: [Color(0xFF1976D2), Color(0xFF81D4FA), Color(0xFFE1F5FE)],
        displayFontFamily: 'PlusJakartaSans',
        displayFontWeight: FontWeight.w800,
        displayLetterSpacing: -0.4,
        displayTitleScale: 1.0,
        shapeStyle: AppThemeShapeStyle.modernSoft,
        iconFamily: AppThemeIconFamily.rounded,
        craftAccent: AppThemeCraftAccent.glassHairline,
        borderWidth: 1.0,
        primaryAccent: Colors.lightBlue,
        secondaryAccent: Colors.blueAccent,
        tertiaryAccent: Color(0xFF0288D1),
        cardBorderColor: Color(0xFFE2E8F0),
      ),
      AppTheme.royalPurple => const AppThemePersonality(
        theme: AppTheme.royalPurple,
        displayName: 'Royal',
        craftTag: 'Gilded Serif',
        tagline: 'Tyrian imperial purple trimmed in antique gold',
        isDark: false,
        swatchColors: [Color(0xFF2E1065), Color(0xFFD4AF37), Color(0xFFFAF8F5)],
        displayFontFamily: 'Cinzel',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.45,
        displayTitleScale: 0.92,
        shapeStyle: AppThemeShapeStyle.gildedEditorial,
        iconFamily: AppThemeIconFamily.outlined,
        craftAccent: AppThemeCraftAccent.gildedCrownFrieze,
        borderWidth: 1.3,
        primaryAccent: Color(0xFF2E1065),
        secondaryAccent: Color(0xFFD4AF37),
        tertiaryAccent: Color(0xFFF59E0B),
        cardBorderColor: Color(0xFFD9C79B),
      ),
      AppTheme.lipGloss => const AppThemePersonality(
        theme: AppTheme.lipGloss,
        displayName: 'Lip Gloss',
        craftTag: 'Plush Gloss',
        tagline: 'High-shine Y2K candy pink with bubbly curves',
        isDark: false,
        swatchColors: [Color(0xFFFF6B81), Color(0xFFFF9A9E), Color(0xFFFCE8EF)],
        displayFontFamily: 'Fredoka',
        displayFontWeight: FontWeight.w600,
        displayLetterSpacing: 0.1,
        displayTitleScale: 1.0,
        shapeStyle: AppThemeShapeStyle.plushGloss,
        iconFamily: AppThemeIconFamily.rounded,
        craftAccent: AppThemeCraftAccent.pearlGlossEdge,
        borderWidth: 1.3,
        primaryAccent: Color(0xFFFF6B81),
        secondaryAccent: Color(0xFFFF9A9E),
        tertiaryAccent: Color(0xFFFF4081),
        cardBorderColor: Color(0xFFF6B7C9),
        glowColor: Color(0xFFFF6B81),
        hasCardGlow: true,
      ),
      AppTheme.jadeEdge => const AppThemePersonality(
        theme: AppTheme.jadeEdge,
        displayName: 'Jade Edge',
        craftTag: 'Carved Gem',
        tagline: 'Faceted architectural emerald & cool mineral stone',
        isDark: false,
        swatchColors: [Color(0xFF1C8D6C), Color(0xFF2A594A), Color(0xFFE4F7EB)],
        displayFontFamily: 'Syne',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.2,
        displayTitleScale: 0.93,
        shapeStyle: AppThemeShapeStyle.carvedBevel,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.jadeFacetStep,
        borderWidth: 1.4,
        primaryAccent: Color(0xFF1C8D6C),
        secondaryAccent: Color(0xFF2A594A),
        tertiaryAccent: Color(0xFF00BFA5),
        cardBorderColor: Color(0xFF9CD4B8),
      ),
      AppTheme.lavenderHaze => const AppThemePersonality(
        theme: AppTheme.lavenderHaze,
        displayName: 'Lavender Haze',
        craftTag: 'Cloud Pillow',
        tagline: 'Dreamy pastel periwinkle & cotton-candy mist',
        isDark: false,
        swatchColors: [Color(0xFF7B61FF), Color(0xFFFFA8E2), Color(0xFFF5F3FA)],
        displayFontFamily: 'Quicksand',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.0,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.cloudPillow,
        iconFamily: AppThemeIconFamily.rounded,
        craftAccent: AppThemeCraftAccent.auroraMist,
        borderWidth: 0.8,
        primaryAccent: Color(0xFF7B61FF),
        secondaryAccent: Color(0xFF9D84FF),
        tertiaryAccent: Color(0xFFFFA8E2),
        cardBorderColor: Color(0xFFE5DEFA),
        glowColor: Color(0xFF9D84FF),
        hasCardGlow: true,
      ),
      AppTheme.goldenHour => const AppThemePersonality(
        theme: AppTheme.goldenHour,
        displayName: 'Golden Hour',
        craftTag: 'Coastal Warm',
        tagline: 'Warm analog sunset coral & honeyed cream',
        isDark: false,
        swatchColors: [Color(0xFFFF7E5F), Color(0xFFFEB47B), Color(0xFFFDF8F5)],
        displayFontFamily: 'Fraunces',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.15,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.editorialWarm,
        iconFamily: AppThemeIconFamily.rounded,
        craftAccent: AppThemeCraftAccent.sunsetHorizon,
        borderWidth: 1.1,
        primaryAccent: Color(0xFFFF7E5F),
        secondaryAccent: Color(0xFFFEB47B),
        tertiaryAccent: Color(0xFFFFB74D),
        cardBorderColor: Color(0xFFF3D5C4),
        glowColor: Color(0xFFFF9E6D),
        hasCardGlow: true,
      ),
      AppTheme.ePluribus => const AppThemePersonality(
        theme: AppTheme.ePluribus,
        displayName: 'E Pluribus',
        craftTag: 'Civic Print',
        tagline: 'Constitutional navy, vintage crimson & parchment',
        isDark: false,
        swatchColors: [Color(0xFF1E3A63), Color(0xFFA83845), Color(0xFFF4F6F9)],
        displayFontFamily: 'PlayfairDisplay',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.0,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.civicTailored,
        iconFamily: AppThemeIconFamily.outlined,
        craftAccent: AppThemeCraftAccent.civicLetterpress,
        borderWidth: 1.2,
        primaryAccent: Color(0xFF1E3A63),
        secondaryAccent: Color(0xFFA83845),
        tertiaryAccent: Color(0xFF4A6FA5),
        cardBorderColor: Color(0xFFBAC8DC),
      ),
      AppTheme.lycheeLily => const AppThemePersonality(
        theme: AppTheme.lycheeLily,
        displayName: 'Lychee Lily',
        craftTag: 'Botanical Petal',
        tagline: 'Juicy lychee coral, warm peach & royal lilac',
        isDark: false,
        swatchColors: [Color(0xFFFF6584), Color(0xFFFFB094), Color(0xFF8F75E8)],
        displayFontFamily: 'DMSerifDisplay',
        displayFontWeight: FontWeight.w400,
        displayLetterSpacing: 0.1,
        displayTitleScale: 1.0,
        shapeStyle: AppThemeShapeStyle.botanicalSquircle,
        iconFamily: AppThemeIconFamily.rounded,
        craftAccent: AppThemeCraftAccent.botanicalRibbon,
        borderWidth: 1.1,
        primaryAccent: Color(0xFF8F75E8),
        secondaryAccent: Color(0xFFFF6584),
        tertiaryAccent: Color(0xFFFFB094),
        cardBorderColor: Color(0xFFF2D2CA),
      ),

      // --- 8 DARK THEMES ---
      AppTheme.darkBlue => const AppThemePersonality(
        theme: AppTheme.darkBlue,
        displayName: 'Vigilante',
        craftTag: 'Stealth Dossier',
        tagline: 'Midnight slate & tactical cobalt precision',
        isDark: true,
        swatchColors: [Color(0xFF0F172A), Color(0xFF3B82F6), Color(0xFF60A5FA)],
        displayFontFamily: 'SpaceGrotesk',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.15,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.tacticalSharp,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.tacticalCobaltRail,
        borderWidth: 1.3,
        primaryAccent: Color(0xFF3B82F6),
        secondaryAccent: Colors.blueAccent,
        tertiaryAccent: Color(0xFF60A5FA),
        cardBorderColor: Color(0xFF28426B),
        glowColor: Color(0xFF3B82F6),
        hasCardGlow: true,
      ),
      AppTheme.dark => const AppThemePersonality(
        theme: AppTheme.dark,
        displayName: 'Midnight Sky',
        craftTag: 'Celestial Arc',
        tagline: 'Deep nebula obsidian with luminous cosmic violet',
        isDark: true,
        swatchColors: [Color(0xFF0F051D), Color(0xFF7637F3), Color(0xFF28104E)],
        displayFontFamily: 'Syne',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.15,
        displayTitleScale: 0.93,
        shapeStyle: AppThemeShapeStyle.celestialSmooth,
        iconFamily: AppThemeIconFamily.outlined,
        craftAccent: AppThemeCraftAccent.celestialStarline,
        borderWidth: 1.2,
        primaryAccent: Color(0xFF7637F3),
        secondaryAccent: Colors.grey,
        tertiaryAccent: Colors.white,
        cardBorderColor: Color(0xFF3C2766),
        glowColor: Color(0xFF7637F3),
        hasCardGlow: true,
      ),
      AppTheme.electricAmber => const AppThemePersonality(
        theme: AppTheme.electricAmber,
        displayName: 'Electric Amber',
        craftTag: 'Forged Synth',
        tagline: 'Smoked espresso iron with molten copper glow',
        isDark: true,
        swatchColors: [Color(0xFF1A0B02), Color(0xFFFF6D00), Color(0xFFFF9E40)],
        displayFontFamily: 'SpaceGrotesk',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.2,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.forgedIndustrial,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.incandescentCopperRail,
        borderWidth: 1.5,
        primaryAccent: Color(0xFFFF6D00),
        secondaryAccent: Color(0xFFFF9100),
        tertiaryAccent: Color(0xFFFF9E40),
        cardBorderColor: Color(0xFF5A3418),
        glowColor: Color(0xFFFF6D00),
        hasCardGlow: true,
      ),
      AppTheme.beyondDark => const AppThemePersonality(
        theme: AppTheme.beyondDark,
        displayName: 'Knight Beyond',
        craftTag: 'Neo-Noir Armor',
        tagline: 'Pure stealth black cut with razor crimson',
        isDark: true,
        swatchColors: [Color(0xFF000000), Color(0xFFEE0909), Color(0xFF3B0A0A)],
        displayFontFamily: 'ChakraPetch',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.4,
        displayTitleScale: 0.95,
        shapeStyle: AppThemeShapeStyle.cyberChamfer,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.crimsonBladeRail,
        borderWidth: 1.4,
        primaryAccent: Color(0xFFEE0909),
        secondaryAccent: Colors.grey,
        tertiaryAccent: Color(0xFFFF5252),
        cardBorderColor: Color(0xFF4A1515),
        glowColor: Color(0xFFEE0909),
        hasCardGlow: true,
      ),
      AppTheme.cyberPunk => const AppThemePersonality(
        theme: AppTheme.cyberPunk,
        displayName: 'CyberPunk',
        craftTag: 'Neon HUD',
        tagline: 'High-voltage cyan, hot magenta & chamfered tech',
        isDark: true,
        swatchColors: [Color(0xFF041924), Color(0xFF00E5FF), Color(0xFFFF007F)],
        displayFontFamily: 'Orbitron',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.6,
        displayTitleScale: 0.88,
        shapeStyle: AppThemeShapeStyle.cyberChamfer,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.cyberScanline,
        borderWidth: 1.4,
        primaryAccent: Color(0xFF00E5FF),
        secondaryAccent: Color(0xFFFF007F),
        tertiaryAccent: Color(0xFF76FF03),
        cardBorderColor: Color(0xFF1A4B5C),
        glowColor: Color(0xFF00E5FF),
        hasCardGlow: true,
      ),
      AppTheme.velvetDust => const AppThemePersonality(
        theme: AppTheme.velvetDust,
        displayName: 'Velvet Dust',
        craftTag: 'Couture Lounge',
        tagline: 'Deep twilight plum & glowing rose-magenta velvet',
        isDark: true,
        swatchColors: [Color(0xFF2A0845), Color(0xFFFF2A7A), Color(0xFFB48EAD)],
        displayFontFamily: 'CormorantGaramond',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.25,
        displayTitleScale: 1.04,
        shapeStyle: AppThemeShapeStyle.loungeEditorial,
        iconFamily: AppThemeIconFamily.outlined,
        craftAccent: AppThemeCraftAccent.velvetShimmer,
        borderWidth: 1.2,
        primaryAccent: Color(0xFFFF2A7A),
        secondaryAccent: Color(0xFFB48EAD),
        tertiaryAccent: Color(0xFFFF8AAE),
        cardBorderColor: Color(0xFF5A2A48),
        glowColor: Color(0xFFFF2A7A),
        hasCardGlow: true,
      ),
      AppTheme.elGrito => const AppThemePersonality(
        theme: AppTheme.elGrito,
        displayName: 'El Grito',
        craftTag: 'Heritage Fiesta',
        tagline: 'Agave emerald, carmine & warm antique gold craft',
        isDark: true,
        swatchColors: [Color(0xFF1B553D), Color(0xFFC43C4A), Color(0xFFD49B5A)],
        displayFontFamily: 'Fraunces',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: -0.1,
        displayTitleScale: 0.98,
        shapeStyle: AppThemeShapeStyle.heritageCraft,
        iconFamily: AppThemeIconFamily.outlined,
        craftAccent: AppThemeCraftAccent.heritageGrecaFrieze,
        borderWidth: 1.4,
        primaryAccent: Color(0xFF228358),
        secondaryAccent: Color(0xFFC43C4A),
        tertiaryAccent: Color(0xFFD49B5A),
        cardBorderColor: Color(0xFF2E5443),
        glowColor: Color(0xFFD49B5A),
        hasCardGlow: true,
      ),
      AppTheme.yellowjacket => const AppThemePersonality(
        theme: AppTheme.yellowjacket,
        displayName: 'Yellowjacket',
        craftTag: 'Tactical Gold',
        tagline: 'Smoked obsidian armor with high-voltage wasp gold',
        isDark: true,
        swatchColors: [Color(0xFF0A0A0B), Color(0xFFEAB308), Color(0xFFFACC15)],
        displayFontFamily: 'ChakraPetch',
        displayFontWeight: FontWeight.w700,
        displayLetterSpacing: 0.35,
        displayTitleScale: 0.95,
        shapeStyle: AppThemeShapeStyle.tacticalSharp,
        iconFamily: AppThemeIconFamily.sharp,
        craftAccent: AppThemeCraftAccent.hazardRail,
        borderWidth: 1.5,
        primaryAccent: Color(0xFFEAB308),
        secondaryAccent: Color(0xFFFACC15),
        tertiaryAccent: Color(0xFFFDE047),
        cardBorderColor: Color(0xFF4A3E14),
        glowColor: Color(0xFFEAB308),
        hasCardGlow: true,
      ),
    };
  }

  /// Display-ordered Light themes (8) for the Appearance Gallery.
  static const List<AppTheme> lightThemes = <AppTheme>[
    AppTheme.original,
    AppTheme.royalPurple,
    AppTheme.lipGloss,
    AppTheme.jadeEdge,
    AppTheme.lavenderHaze,
    AppTheme.goldenHour,
    AppTheme.ePluribus,
    AppTheme.lycheeLily,
  ];

  /// Display-ordered Dark themes (8) for the Appearance Gallery.
  static const List<AppTheme> darkThemes = <AppTheme>[
    AppTheme.darkBlue,
    AppTheme.dark,
    AppTheme.electricAmber,
    AppTheme.beyondDark,
    AppTheme.cyberPunk,
    AppTheme.velvetDust,
    AppTheme.elGrito,
    AppTheme.yellowjacket,
  ];

  @override
  AppThemePersonality copyWith({
    AppTheme? theme,
    String? displayName,
    String? craftTag,
    String? tagline,
    bool? isDark,
    List<Color>? swatchColors,
    String? displayFontFamily,
    FontWeight? displayFontWeight,
    double? displayLetterSpacing,
    double? displayTitleScale,
    AppThemeShapeStyle? shapeStyle,
    AppThemeIconFamily? iconFamily,
    AppThemeCraftAccent? craftAccent,
    double? borderWidth,
    Color? primaryAccent,
    Color? secondaryAccent,
    Color? tertiaryAccent,
    Color? cardBorderColor,
    Color? glowColor,
    bool? hasCardGlow,
  }) {
    return AppThemePersonality(
      theme: theme ?? this.theme,
      displayName: displayName ?? this.displayName,
      craftTag: craftTag ?? this.craftTag,
      tagline: tagline ?? this.tagline,
      isDark: isDark ?? this.isDark,
      swatchColors: swatchColors ?? this.swatchColors,
      displayFontFamily: displayFontFamily ?? this.displayFontFamily,
      displayFontWeight: displayFontWeight ?? this.displayFontWeight,
      displayLetterSpacing: displayLetterSpacing ?? this.displayLetterSpacing,
      displayTitleScale: displayTitleScale ?? this.displayTitleScale,
      shapeStyle: shapeStyle ?? this.shapeStyle,
      iconFamily: iconFamily ?? this.iconFamily,
      craftAccent: craftAccent ?? this.craftAccent,
      borderWidth: borderWidth ?? this.borderWidth,
      primaryAccent: primaryAccent ?? this.primaryAccent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      tertiaryAccent: tertiaryAccent ?? this.tertiaryAccent,
      cardBorderColor: cardBorderColor ?? this.cardBorderColor,
      glowColor: glowColor ?? this.glowColor,
      hasCardGlow: hasCardGlow ?? this.hasCardGlow,
    );
  }

  @override
  AppThemePersonality lerp(
    covariant ThemeExtension<AppThemePersonality>? other,
    double t,
  ) {
    if (other is! AppThemePersonality) return this;
    return AppThemePersonality(
      theme: t < 0.5 ? theme : other.theme,
      displayName: t < 0.5 ? displayName : other.displayName,
      craftTag: t < 0.5 ? craftTag : other.craftTag,
      tagline: t < 0.5 ? tagline : other.tagline,
      isDark: t < 0.5 ? isDark : other.isDark,
      swatchColors: t < 0.5 ? swatchColors : other.swatchColors,
      displayFontFamily: t < 0.5 ? displayFontFamily : other.displayFontFamily,
      displayFontWeight: t < 0.5 ? displayFontWeight : other.displayFontWeight,
      displayLetterSpacing:
          lerpDouble(displayLetterSpacing, other.displayLetterSpacing, t) ??
          displayLetterSpacing,
      displayTitleScale:
          lerpDouble(displayTitleScale, other.displayTitleScale, t) ??
          displayTitleScale,
      shapeStyle: t < 0.5 ? shapeStyle : other.shapeStyle,
      iconFamily: t < 0.5 ? iconFamily : other.iconFamily,
      craftAccent: t < 0.5 ? craftAccent : other.craftAccent,
      borderWidth: lerpDouble(borderWidth, other.borderWidth, t) ?? borderWidth,
      primaryAccent:
          Color.lerp(primaryAccent, other.primaryAccent, t) ?? primaryAccent,
      secondaryAccent:
          Color.lerp(secondaryAccent, other.secondaryAccent, t) ??
          secondaryAccent,
      tertiaryAccent:
          Color.lerp(tertiaryAccent, other.tertiaryAccent, t) ?? tertiaryAccent,
      cardBorderColor:
          Color.lerp(cardBorderColor, other.cardBorderColor, t) ??
          cardBorderColor,
      glowColor: Color.lerp(glowColor, other.glowColor, t),
      hasCardGlow: t < 0.5 ? hasCardGlow : other.hasCardGlow,
    );
  }
}
