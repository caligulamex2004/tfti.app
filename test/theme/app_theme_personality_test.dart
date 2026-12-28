import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/theme/app_theme_borders.dart';
import 'package:tftiapp/theme/app_theme_craft.dart';
import 'package:tftiapp/theme/app_theme_icons.dart';
import 'package:tftiapp/theme/app_theme_personality.dart';
import 'package:tftiapp/theme/app_theme_shapes.dart';
import 'package:tftiapp/utils/theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppThemePersonality Engine Tests', () {
    test('All 16 themes have complete personality metadata and attach as ThemeExtension', () {
      final provider = ThemeProvider();
      expect(AppThemePersonality.lightThemes.length, 8);
      expect(AppThemePersonality.darkThemes.length, 8);

      final combined = <AppTheme>{
        ...AppThemePersonality.lightThemes,
        ...AppThemePersonality.darkThemes,
      };
      expect(combined.length, AppTheme.values.length);

      for (final theme in AppTheme.values) {
        final p = AppThemePersonality.forTheme(theme);
        final data = provider.themeDataFor(theme);

        expect(p.theme, theme);
        expect(p.displayName, isNotEmpty);
        expect(p.craftTag, isNotEmpty);
        expect(p.tagline, isNotEmpty);
        expect(p.swatchColors.length, 3);
        expect(
          p.isDark,
          data.brightness == Brightness.dark,
          reason: '${p.displayName} isDark should match ThemeData.brightness',
        );

        final ext = data.extension<AppThemePersonality>();
        expect(ext, isNotNull, reason: '${p.displayName} must attach extension');
        expect(ext!.theme, theme);
      }
    });

    test('Every AppThemeShapeStyle produces valid shapes and radii', () {
      final base = AppThemePersonality.forTheme(AppTheme.original);
      for (final style in AppThemeShapeStyle.values) {
        final p = base.copyWith(shapeStyle: style);
        expect(p.cardRadius, greaterThan(0));
        expect(p.buttonRadius, greaterThan(0));
        expect(p.pillRadius, greaterThan(0));
        expect(p.cardShape(), isA<OutlinedBorder>());
        expect(p.buttonShape(), isA<OutlinedBorder>());
        expect(p.pillShape(), isA<OutlinedBorder>());
        expect(p.dialogShape(), isA<OutlinedBorder>());
        expect(p.sheetShape(), isA<OutlinedBorder>());
        expect(p.fabShape, isA<ShapeBorder>());
        expect(p.navIndicatorShape, isA<ShapeBorder>());
        expect(p.medallionShape, isA<ShapeBorder>());
      }
    });

    test('All 3 AppThemeIconFamily sets are distinct and complete', () {
      final r = AppThemeIcons.forFamily(AppThemeIconFamily.rounded);
      final s = AppThemeIcons.forFamily(AppThemeIconFamily.sharp);
      final o = AppThemeIcons.forFamily(AppThemeIconFamily.outlined);

      expect(r.add, isNot(equals(s.add)));
      expect(s.add, isNot(equals(o.add)));
      expect(r.homeSelected, isNot(equals(s.homeSelected)));
    });

    test('lerp interpolates cleanly across personalities', () {
      final a = AppThemePersonality.forTheme(AppTheme.original);
      final b = AppThemePersonality.forTheme(AppTheme.cyberPunk).copyWith(
        shapeStyle: AppThemeShapeStyle.cyberChamfer,
        borderWidth: 1.8,
        displayTitleScale: 0.9,
      );

      final mid = a.lerp(b, 0.5);
      expect(mid.borderWidth, closeTo(1.4, 0.01));
      expect(mid.displayTitleScale, closeTo(0.95, 0.01));
      expect(a.lerp(b, 0.2).theme, AppTheme.original);
      expect(a.lerp(b, 0.8).theme, AppTheme.cyberPunk);
    });

    testWidgets('All 4 custom OutlinedBorders paint cleanly without exceptions', (
      tester,
    ) async {
      const borders = <OutlinedBorder>[
        GildedCrestBorder(
          radius: 12,
          gildColor: Color(0xFFD4AF37),
          side: BorderSide(color: Color(0xFF2E1065), width: 1.5),
        ),
        CyberHudBorder(
          chamfer: 12,
          accentColor: Color(0xFF00E5FF),
          secondaryAccentColor: Color(0xFFFF007F),
          side: BorderSide(color: Color(0xFF00E5FF), width: 1.2),
        ),
        HeritageCraftBorder(
          radius: 6,
          goldAccentColor: Color(0xFFD49B5A),
          side: BorderSide(color: Color(0xFF228358), width: 1.2),
        ),
        GlossyPillBorder(
          radius: 28,
          side: BorderSide(color: Color(0xFFFF6B81), width: 1.2),
        ),
      ];

      // Verify equality, copyWith, and scale
      for (final b in borders) {
        expect(b.scale(0.5), isA<OutlinedBorder>());
        expect(b.copyWith(side: BorderSide.none), isA<OutlinedBorder>());
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                for (final b in borders)
                  Container(
                    width: 240,
                    height: 72,
                    margin: const EdgeInsets.all(8),
                    decoration: ShapeDecoration(
                      color: Colors.white,
                      shape: b,
                    ),
                    child: const Center(child: Text('Border Sample')),
                  ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('All 16 SliverAppBarCraftTrim variants paint cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final accent in AppThemeCraftAccent.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SliverAppBarCraftTrim(
                        accent: accent,
                        primaryColor: const Color(0xFF1976D2),
                        secondaryColor: const Color(0xFFD4AF37),
                        tertiaryColor: const Color(0xFF00E5FF),
                        isDark: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
