import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme_personality.dart';

enum AppTheme {
  // Light Themes
  original,
  royalPurple,
  lipGloss,
  jadeEdge,
  lavenderHaze,
  goldenHour,

  // Dark Themes
  darkBlue,
  dark,
  electricAmber,
  cyberPunk,
  beyondDark,
  velvetDust,

  // Additional Light Theme (ordered at end to maintain stored SharedPreferences ordinal compatibility)
  ePluribus,

  // Additional Dark Theme (ordered at end to maintain stored SharedPreferences ordinal compatibility)
  elGrito,

  // Additional Light Theme (ordered at end to maintain stored SharedPreferences ordinal compatibility)
  lycheeLily,

  // Additional Dark Theme (ordered at end to maintain stored SharedPreferences ordinal compatibility)
  yellowjacket,
}

class ThemeProvider extends ChangeNotifier {
  static const String _themePrefKey = 'selected_theme';

  AppTheme _currentTheme = AppTheme.original;
  bool _hasExplicitSelection = false;
  AppTheme get currentTheme => _currentTheme;

  ThemeProvider() {
    _loadTheme();
  }

  /// Active 4-layer UI personality tokens for [_currentTheme].
  AppThemePersonality get personality =>
      AppThemePersonality.forTheme(_currentTheme);

  /// Returns the 4-layer personality tokens for any [theme] without mutating state.
  AppThemePersonality personalityFor(AppTheme theme) =>
      AppThemePersonality.forTheme(theme);

  // --- GRADIENTS ---
  LinearGradient get appGradient => gradientFor(_currentTheme);

  LinearGradient gradientFor(AppTheme theme) => switch (theme) {
    AppTheme.original => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1976D2), Color(0xFF81D4FA)],
    ),
    AppTheme.royalPurple => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF2E1065), Color(0xFF581C87)],
    ),
    AppTheme.lipGloss => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF9A9E), Color(0xFFFECFEF)],
    ),
    AppTheme.jadeEdge => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1A4334), Color(0xFF2E8B6B)],
    ),
    AppTheme.lavenderHaze => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFB39DDB), Color(0xFFE6E6FA)],
    ),
    AppTheme.goldenHour => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF7E5F), Color(0xFFFEB47B)],
    ),
    AppTheme.darkBlue => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
    ),
    AppTheme.dark => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF0F051D), Color(0xFF28104E), Color(0xFF1E0A3C)],
    ),
    AppTheme.electricAmber => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF1A0B02), // Deep roasted espresso
        Color(0xFF4A1E04), // Molten copper-amber glow
        Color(0xFF120802), // Dark smoked umber
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    AppTheme.cyberPunk => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF041924), Color(0xFF00383C), Color(0xFF02131C)],
    ),
    AppTheme.beyondDark => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1A0505), Color(0xFF3B0A0A), Color(0xFF120303)],
    ),
    AppTheme.velvetDust => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF2A0845), Color(0xFF170B14)],
    ),
    AppTheme.ePluribus => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF9E2C38), // Vintage muted crimson
        Color(0xFFEDF2F7), // Parchment alabaster
        Color(0xFF1E3A63), // Constitutional slate navy
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    AppTheme.elGrito => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF1B553D), // Agave emerald
        Color(0xFFEDE8DD), // Refined warm ivory / bone
        Color(0xFF9E2A38), // Mexican carmine red
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    AppTheme.lycheeLily => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFFF6584), // Vibrant coral pink (lychee rind)
        Color(0xFFFFB094), // Juicy warm peach (sweet nectar)
        Color(0xFF9E86F0), // Soft royal lilac / lavender (lily blossom)
      ],
      stops: [0.0, 0.5, 1.0],
    ),
    AppTheme.yellowjacket => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF0A0A0B), // Smoked obsidian black
        Color(0xFF2B2100), // Deep wasp gold shadow
        Color(0xFF080809), // Jet black
      ],
      stops: [0.0, 0.5, 1.0],
    ),
  };

  // Standardized foreground color on primary backgrounds (buttons, pills, selected chips)
  Color get onPrimaryColor => onPrimaryColorFor(_currentTheme);

  Color onPrimaryColorFor(AppTheme theme) => switch (theme) {
    AppTheme.electricAmber ||
    AppTheme.cyberPunk ||
    AppTheme.yellowjacket => const Color(0xDD000000),
    AppTheme.original ||
    AppTheme.royalPurple ||
    AppTheme.lipGloss ||
    AppTheme.jadeEdge ||
    AppTheme.lavenderHaze ||
    AppTheme.goldenHour ||
    AppTheme.ePluribus ||
    AppTheme.lycheeLily ||
    AppTheme.darkBlue ||
    AppTheme.dark ||
    AppTheme.beyondDark ||
    AppTheme.velvetDust ||
    AppTheme.elGrito => Colors.white,
  };

  // Standardized background color for action pills and selected chips
  Color get pillBackgroundColor => themeData.colorScheme.primary;

  // Standardized secondary accent color
  Color get secondaryColor => themeData.colorScheme.secondary;

  // Standardized text & icon color for action pills and selected chips
  Color get pillTextColor => onPrimaryColor;

  // Standardized background color for unselected chips and surface pills
  Color get chipUnselectedBackgroundColor =>
      chipUnselectedBackgroundColorFor(_currentTheme);

  Color chipUnselectedBackgroundColorFor(AppTheme theme) => switch (theme) {
    AppTheme.original ||
    AppTheme.royalPurple ||
    AppTheme.lipGloss ||
    AppTheme.jadeEdge ||
    AppTheme.lavenderHaze ||
    AppTheme.goldenHour ||
    AppTheme.ePluribus ||
    AppTheme.lycheeLily => Colors.white,
    AppTheme.darkBlue => const Color(0xFF1E293B),
    AppTheme.velvetDust => const Color(0xFF2D1626),
    AppTheme.elGrito => const Color(0xFF1A2620),
    AppTheme.yellowjacket => const Color(0xFF1C1C1F),
    AppTheme.electricAmber => const Color(0xFF281B11),
    AppTheme.dark ||
    AppTheme.cyberPunk ||
    AppTheme.beyondDark => const Color(0xFF1E1E1E),
  };

  // Standardized text & icon color for unselected chips and surface pills
  Color get chipUnselectedTextColor =>
      chipUnselectedTextColorFor(_currentTheme);

  Color chipUnselectedTextColorFor(AppTheme theme) => switch (theme) {
    AppTheme.original ||
    AppTheme.royalPurple ||
    AppTheme.lipGloss ||
    AppTheme.jadeEdge ||
    AppTheme.lavenderHaze ||
    AppTheme.goldenHour ||
    AppTheme.ePluribus ||
    AppTheme.lycheeLily => Colors.black87,
    AppTheme.darkBlue ||
    AppTheme.dark ||
    AppTheme.electricAmber ||
    AppTheme.cyberPunk ||
    AppTheme.beyondDark ||
    AppTheme.velvetDust ||
    AppTheme.elGrito ||
    AppTheme.yellowjacket => Colors.white,
  };

  // Standardized border color for unselected chips and surface pills
  Color get chipBorderColor => chipBorderColorFor(_currentTheme);

  Color chipBorderColorFor(AppTheme theme) => switch (theme) {
    AppTheme.original ||
    AppTheme.royalPurple ||
    AppTheme.lipGloss ||
    AppTheme.jadeEdge ||
    AppTheme.lavenderHaze ||
    AppTheme.goldenHour ||
    AppTheme.ePluribus ||
    AppTheme.lycheeLily => const Color(0xFFE0E0E0),
    AppTheme.darkBlue ||
    AppTheme.dark ||
    AppTheme.electricAmber ||
    AppTheme.cyberPunk ||
    AppTheme.beyondDark ||
    AppTheme.velvetDust ||
    AppTheme.elGrito ||
    AppTheme.yellowjacket => const Color(0xFF424242),
  };

  // Standardized foreground color for text/icons rendered directly on appGradient
  Color get onGradientColor => onGradientColorFor(_currentTheme);

  Color onGradientColorFor(AppTheme theme) => switch (theme) {
    AppTheme.lipGloss => Colors.black87,
    AppTheme.original ||
    AppTheme.royalPurple ||
    AppTheme.jadeEdge ||
    AppTheme.lavenderHaze ||
    AppTheme.goldenHour ||
    AppTheme.ePluribus ||
    AppTheme.lycheeLily ||
    AppTheme.darkBlue ||
    AppTheme.dark ||
    AppTheme.electricAmber ||
    AppTheme.cyberPunk ||
    AppTheme.beyondDark ||
    AppTheme.velvetDust ||
    AppTheme.elGrito ||
    AppTheme.yellowjacket => Colors.white,
  };

  // --- THEME DATA HELPER ---
  ThemeData _buildTheme({
    required AppTheme theme,
    required Brightness brightness,
    required Color scaffoldBackgroundColor,
    required Color cardColor,
    required ColorScheme colorScheme,
    double appBarElevation = 0,
  }) {
    final isDark = brightness == Brightness.dark;
    final p = AppThemePersonality.forTheme(theme);
    final unselectedBg = chipUnselectedBackgroundColorFor(theme);
    final unselectedText = chipUnselectedTextColorFor(theme);
    final unselectedBorder = chipBorderColorFor(theme);
    final baseTextTheme =
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final displayTextTheme = baseTextTheme.copyWith(
      displayLarge: baseTextTheme.displayLarge?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      displayMedium: baseTextTheme.displayMedium?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      displaySmall: baseTextTheme.displaySmall?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontFamily: p.displayFontFamily,
        fontWeight: p.displayFontWeight,
        letterSpacing: p.displayLetterSpacing,
      ),
    );

    final navIndicatorColor = isDark
        ? Color.lerp(colorScheme.primary, Colors.white, 0.15)!
            .withValues(alpha: 0.35)
        : colorScheme.primary.withValues(alpha: 0.2);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      cardColor: cardColor,
      textTheme: displayTextTheme,
      extensions: <ThemeExtension<dynamic>>[p],
      appBarTheme: AppBarTheme(
        foregroundColor: Colors.white,
        elevation: appBarElevation,
        backgroundColor: Colors.transparent,
        titleTextStyle: p.displayStyle(
          fontSize: 20,
          color: Colors.white,
        ),
      ),
      colorScheme: colorScheme,
      chipTheme: ChipThemeData(
        backgroundColor: unselectedBg,
        selectedColor: colorScheme.primary,
        secondarySelectedColor: colorScheme.primary,
        checkmarkColor: colorScheme.onPrimary,
        shape: p.pillShape(borderColor: unselectedBorder),
        labelStyle: TextStyle(
          color: unselectedText,
          fontWeight: FontWeight.bold,
        ),
        secondaryLabelStyle: TextStyle(
          color: colorScheme.onPrimary,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(
          color: unselectedText,
          size: 16,
        ),
        side: BorderSide(color: unselectedBorder),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        shape: p.cardShape(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scaffoldBackgroundColor,
        shape: p.sheetShape(),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        shape: p.dialogShape(),
        titleTextStyle: p.displayStyle(
          fontSize: 20,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: p.buttonShape(),
          textStyle: p.ctaTextStyle(fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: p.buttonShape(),
          textStyle: p.ctaTextStyle(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: p.buttonShape(
            side: BorderSide(color: p.cardBorderColor, width: p.borderWidth),
          ),
          side: BorderSide(color: p.cardBorderColor, width: p.borderWidth),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        shape: p.fabShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        indicatorColor: navIndicatorColor,
        indicatorShape: p.navIndicatorShape,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(
              color: isDark ? Colors.white : colorScheme.primary,
            );
          }
          return IconThemeData(
            color: isDark ? Colors.white60 : Colors.black54,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : colorScheme.primary,
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.normal,
            color: isDark ? Colors.white60 : Colors.black87,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardColor,
        indicatorColor: navIndicatorColor,
        indicatorShape: p.navIndicatorShape,
      ),
    );
  }

  // --- THEME DATA ---
  ThemeData get themeData => themeDataFor(_currentTheme);

  ThemeData themeDataFor(AppTheme theme) => switch (theme) {
    AppTheme.original => _buildTheme(
      theme: AppTheme.original,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFE1F5FE),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Colors.lightBlue,
        onPrimary: Colors.white,
        secondary: Colors.blueAccent,
        tertiary: Color(0xFF0288D1),
        secondaryContainer: Color(0xFFB3E5FC),
      ),
    ),
    AppTheme.royalPurple => _buildTheme(
      theme: AppTheme.royalPurple,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFFAF8F5),
      cardColor: Colors.white,
      appBarElevation: 4,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF2E1065),
        onPrimary: Colors.white,
        secondary: Color(0xFFD4AF37),
        tertiary: Color(0xFFF59E0B),
        secondaryContainer: Color(0xFFFEF3C7),
        surfaceTint: Color(0xFF2E1065),
      ),
    ),
    AppTheme.lipGloss => _buildTheme(
      theme: AppTheme.lipGloss,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFFCE8EF),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFFFF6B81),
        onPrimary: Colors.white,
        secondary: Color(0xFFFF9A9E),
        tertiary: Color(0xFFFF4081),
        secondaryContainer: Color(0xFFFFD1DC),
      ),
    ),
    AppTheme.jadeEdge => _buildTheme(
      theme: AppTheme.jadeEdge,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFE4F7EB),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF1C8D6C),
        onPrimary: Colors.white,
        secondary: Color(0xFF2A594A),
        tertiary: Color(0xFF00BFA5),
        secondaryContainer: Color(0xFFB2DFDB),
      ),
    ),
    AppTheme.lavenderHaze => _buildTheme(
      theme: AppTheme.lavenderHaze,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF5F3FA),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF7B61FF),
        onPrimary: Colors.white,
        secondary: Color(0xFF9D84FF),
        tertiary: Color(0xFFFFA8E2),
        secondaryContainer: Color(0xFFE6E6FA),
        surfaceTint: Color(0xFF7B61FF),
      ),
    ),
    AppTheme.goldenHour => _buildTheme(
      theme: AppTheme.goldenHour,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFFDF8F5),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFFFF7E5F),
        onPrimary: Colors.white,
        secondary: Color(0xFFFEB47B),
        tertiary: Color(0xFFFFB74D),
        secondaryContainer: Color(0xFFFFE0B2),
        surfaceTint: Color(0xFFFF7E5F),
      ),
    ),
    AppTheme.darkBlue => _buildTheme(
      theme: AppTheme.darkBlue,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0B1221),
      cardColor: const Color(0xFF15233D),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF3B82F6),
        onPrimary: Colors.white,
        secondary: Colors.blueAccent,
        tertiary: Color(0xFF60A5FA),
        secondaryContainer: Color(0xFF1E3A8A),
      ),
    ),
    AppTheme.dark => _buildTheme(
      theme: AppTheme.dark,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF121212),
      cardColor: const Color(0xFF000000),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF7637F3),
        onPrimary: Colors.white,
        secondary: Colors.grey,
        tertiary: Colors.white,
        secondaryContainer: Color(0xFF121212),
      ),
    ),
    AppTheme.electricAmber => _buildTheme(
      theme: AppTheme.electricAmber,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF140D07),
      cardColor: const Color(0xFF1F150D),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFFF6D00), // Electric tangerine amber
        onPrimary: Color(0xDD000000),
        secondary: Color(0xFFFF9100), // Vivid ember orange
        tertiary: Color(0xFFFF9E40), // Luminous warm tangerine
        secondaryContainer: Color(0xFF3D1E08), // Deep copper-amber tint
        surfaceTint: Color(0xFFFF6D00),
      ),
    ),
    AppTheme.cyberPunk => _buildTheme(
      theme: AppTheme.cyberPunk,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF121212),
      cardColor: const Color(0xFF1E1E1E),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF00E5FF),
        onPrimary: Color(0xDD000000),
        secondary: Color(0xFFFF007F),
        tertiary: Color(0xFF76FF03),
        secondaryContainer: Color(0xFF004D40),
      ),
    ),
    AppTheme.beyondDark => _buildTheme(
      theme: AppTheme.beyondDark,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF000000),
      cardColor: const Color(0xFF111111),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFEE0909),
        onPrimary: Colors.white,
        secondary: Colors.grey,
        tertiary: Color(0xFFFF5252),
        secondaryContainer: Color(0xFF3E2723),
      ),
    ),
    AppTheme.velvetDust => _buildTheme(
      theme: AppTheme.velvetDust,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF170B14),
      cardColor: const Color(0xFF24111E),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFFF2A7A),
        onPrimary: Colors.white,
        secondary: Color(0xFFB48EAD),
        tertiary: Color(0xFFFF8AAE),
        secondaryContainer: Color(0xFF4A233C),
        surfaceTint: Color(0xFFFF2A7A),
      ),
    ),
    AppTheme.ePluribus => _buildTheme(
      theme: AppTheme.ePluribus,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF4F6F9),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF1E3A63),
        onPrimary: Colors.white,
        secondary: Color(0xFFA83845),
        tertiary: Color(0xFF4A6FA5),
        secondaryContainer: Color(0xFFE2EAF4),
        surfaceTint: Color(0xFF1E3A63),
      ),
    ),
    AppTheme.elGrito => _buildTheme(
      theme: AppTheme.elGrito,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0E1512),
      cardColor: const Color(0xFF16221D),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF228358),
        onPrimary: Colors.white,
        secondary: Color(0xFFC43C4A),
        tertiary: Color(0xFFD49B5A),
        secondaryContainer: Color(0xFF1A382B),
        surfaceTint: Color(0xFF228358),
      ),
    ),
    AppTheme.lycheeLily => _buildTheme(
      theme: AppTheme.lycheeLily,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFFFF7F4),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF8F75E8),
        onPrimary: Colors.white,
        secondary: Color(0xFFFF6584),
        tertiary: Color(0xFFFFB094),
        secondaryContainer: Color(0xFFFFE8E0),
        surfaceTint: Color(0xFF8F75E8),
      ),
    ),
    AppTheme.yellowjacket => _buildTheme(
      theme: AppTheme.yellowjacket,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF000000),
      cardColor: const Color(0xFF111113),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFEAB308), // Deep wasp gold
        onPrimary: Color(0xDD000000),
        secondary: Color(0xFFFACC15), // Crisp signal yellow
        tertiary: Color(0xFFFDE047), // Luminous highlight gold
        secondaryContainer: Color(0xFF2B2305), // Deep honey-obsidian tint
        surfaceTint: Color(0xFFEAB308),
      ),
    ),
  };

  // --- LOGIC WITH ERROR HANDLING ---
  Future<void> setTheme(AppTheme theme) async {
    _hasExplicitSelection = true;
    _currentTheme = theme;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_themePrefKey, theme.index);
    } catch (e) {
      debugPrint("Failed to save theme to SharedPreferences: $e");
    }
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasExplicitSelection) return;
      final int? savedThemeIndex = prefs.getInt(_themePrefKey);

      if (savedThemeIndex != null &&
          savedThemeIndex >= 0 &&
          savedThemeIndex < AppTheme.values.length) {
        _currentTheme = AppTheme.values[savedThemeIndex];
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to load theme from SharedPreferences: $e");
    }
  }
}

// Global instance
final themeProvider = ThemeProvider();
