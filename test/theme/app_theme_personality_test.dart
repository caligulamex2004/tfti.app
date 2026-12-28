import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/components/feed/feed_filter_bar.dart';
import 'package:tftiapp/components/feed/home_action_fab.dart';
import 'package:tftiapp/components/forms/editor_action_buttons.dart';
import 'package:tftiapp/components/shared/event_summary_card.dart';
import 'package:tftiapp/components/shared/info_card.dart';
import 'package:tftiapp/components/shared/rpg_glass_card.dart';
import 'package:tftiapp/components/shared/shared_sliver_app_bar.dart';
import 'package:tftiapp/components/shared/tcg_profile_card.dart';
import 'package:tftiapp/models/event_model.dart';
import 'package:tftiapp/models/invitation_model.dart';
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

    test('Batch 1 (Daylight, Royal, CyberPunk, Yellowjacket) fonts and 4-layer tokens are configured', () {
      const expectedFiles = <String>[
        'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
        'assets/fonts/Cinzel-Bold.ttf',
        'assets/fonts/Orbitron-Bold.ttf',
        'assets/fonts/ChakraPetch-Bold.ttf',
      ];
      for (final path in expectedFiles) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: '$path must exist');
        expect(f.lengthSync(), greaterThan(5000));
      }

      final daylight = AppThemePersonality.forTheme(AppTheme.original);
      expect(daylight.displayFontFamily, 'PlusJakartaSans');
      expect(daylight.shapeStyle, AppThemeShapeStyle.modernSoft);
      expect(daylight.iconFamily, AppThemeIconFamily.rounded);
      expect(daylight.craftAccent, AppThemeCraftAccent.glassHairline);

      final royal = AppThemePersonality.forTheme(AppTheme.royalPurple);
      expect(royal.displayFontFamily, 'Cinzel');
      expect(royal.shapeStyle, AppThemeShapeStyle.gildedEditorial);
      expect(royal.cardShape(), isA<GildedCrestBorder>());
      expect(royal.iconFamily, AppThemeIconFamily.outlined);
      expect(royal.craftAccent, AppThemeCraftAccent.gildedCrownFrieze);

      final cyber = AppThemePersonality.forTheme(AppTheme.cyberPunk);
      expect(cyber.displayFontFamily, 'Orbitron');
      expect(cyber.shapeStyle, AppThemeShapeStyle.cyberChamfer);
      expect(cyber.cardShape(), isA<CyberHudBorder>());
      expect(cyber.iconFamily, AppThemeIconFamily.sharp);
      expect(cyber.craftAccent, AppThemeCraftAccent.cyberScanline);
      expect(cyber.hasCardGlow, isTrue);

      final yellowjacket = AppThemePersonality.forTheme(AppTheme.yellowjacket);
      expect(yellowjacket.displayFontFamily, 'ChakraPetch');
      expect(yellowjacket.shapeStyle, AppThemeShapeStyle.tacticalSharp);
      expect(yellowjacket.cardShape(), isA<BeveledRectangleBorder>());
      expect(yellowjacket.iconFamily, AppThemeIconFamily.sharp);
      expect(yellowjacket.craftAccent, AppThemeCraftAccent.hazardRail);
      expect(yellowjacket.hasCardGlow, isTrue);
    });

    testWidgets('Batch 1 themes render core components at 360px width without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sampleEvent = Event(
        id: 'b1-test',
        type: 'event',
        hostId: 'host-1',
        title: 'Saturday Rooftop Hangout With The Entire Squad',
        location: 'Downtown Sky Lounge',
        details: 'Bring good energy',
        time: DateTime.now().add(const Duration(days: 1)),
        isPast: false,
      );
      const sampleInvite = Invitation(
        uid: 'u1',
        eventId: 'b1-test',
        status: 'going',
      );

      for (final theme in const [
        AppTheme.original,
        AppTheme.royalPurple,
        AppTheme.cyberPunk,
        AppTheme.yellowjacket,
      ]) {
        await themeProvider.setTheme(theme);
        await tester.pumpWidget(
          MaterialApp(
            theme: themeProvider.themeData,
            home: Scaffold(
              floatingActionButton: const HomeActionFab(),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    FeedFilterBar(
                      selectedFilter: FeedFilter.thisWeek,
                      onFilterChanged: (_) {},
                    ),
                    EventSummaryCard.fromModel(
                      event: sampleEvent,
                      invitation: sampleInvite,
                      myUid: 'u1',
                      isLandscape: false,
                      isSelected: false,
                      onTap: () {},
                      onLongPress: () {},
                    ),
                    const RpgGlassCard(
                      title: 'The Vitals',
                      icon: Icons.calendar_today,
                      child: Text('Saturday • 7:00 PM'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$theme should render without overflow at 360px',
        );
      }

      await themeProvider.setTheme(AppTheme.original);
    });

    test('Batch 2 (E Pluribus, Jade Edge, El Grito, Electric Amber) fonts and 4-layer tokens are configured', () {
      const expectedFiles = <String>[
        'assets/fonts/PlayfairDisplay-Bold.ttf',
        'assets/fonts/Syne-Bold.ttf',
        'assets/fonts/Fraunces-Bold.ttf',
        'assets/fonts/SpaceGrotesk-Bold.ttf',
      ];
      for (final path in expectedFiles) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: '$path must exist');
        expect(f.lengthSync(), greaterThan(5000));
      }

      final ePluribus = AppThemePersonality.forTheme(AppTheme.ePluribus);
      expect(ePluribus.displayFontFamily, 'PlayfairDisplay');
      expect(ePluribus.shapeStyle, AppThemeShapeStyle.civicTailored);
      expect(ePluribus.iconFamily, AppThemeIconFamily.outlined);
      expect(ePluribus.craftAccent, AppThemeCraftAccent.civicLetterpress);

      final jadeEdge = AppThemePersonality.forTheme(AppTheme.jadeEdge);
      expect(jadeEdge.displayFontFamily, 'Syne');
      expect(jadeEdge.shapeStyle, AppThemeShapeStyle.carvedBevel);
      expect(jadeEdge.cardShape(), isA<BeveledRectangleBorder>());
      expect(jadeEdge.iconFamily, AppThemeIconFamily.sharp);
      expect(jadeEdge.craftAccent, AppThemeCraftAccent.jadeFacetStep);

      final elGrito = AppThemePersonality.forTheme(AppTheme.elGrito);
      expect(elGrito.displayFontFamily, 'Fraunces');
      expect(elGrito.shapeStyle, AppThemeShapeStyle.heritageCraft);
      expect(elGrito.cardShape(), isA<HeritageCraftBorder>());
      expect(elGrito.iconFamily, AppThemeIconFamily.outlined);
      expect(elGrito.craftAccent, AppThemeCraftAccent.heritageGrecaFrieze);
      expect(elGrito.hasCardGlow, isTrue);

      final electricAmber = AppThemePersonality.forTheme(AppTheme.electricAmber);
      expect(electricAmber.displayFontFamily, 'SpaceGrotesk');
      expect(electricAmber.shapeStyle, AppThemeShapeStyle.forgedIndustrial);
      expect(electricAmber.iconFamily, AppThemeIconFamily.sharp);
      expect(
        electricAmber.craftAccent,
        AppThemeCraftAccent.incandescentCopperRail,
      );
      expect(electricAmber.hasCardGlow, isTrue);
    });

    testWidgets('Batch 2 themes render core components at 360px width without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sampleEvent = Event(
        id: 'b2-test',
        type: 'event',
        hostId: 'host-1',
        title: 'Sunday Heritage Brunch & Art Gallery Walk',
        location: 'Historic Arts District',
        details: 'Meet by the fountain',
        time: DateTime.now().add(const Duration(days: 2)),
        isPast: false,
      );
      const sampleInvite = Invitation(
        uid: 'u1',
        eventId: 'b2-test',
        status: 'pending',
      );

      for (final theme in const [
        AppTheme.ePluribus,
        AppTheme.jadeEdge,
        AppTheme.elGrito,
        AppTheme.electricAmber,
      ]) {
        await themeProvider.setTheme(theme);
        await tester.pumpWidget(
          MaterialApp(
            theme: themeProvider.themeData,
            home: Scaffold(
              floatingActionButton: const HomeActionFab(),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    FeedFilterBar(
                      selectedFilter: FeedFilter.vip,
                      onFilterChanged: (_) {},
                    ),
                    EventSummaryCard.fromModel(
                      event: sampleEvent,
                      invitation: sampleInvite,
                      myUid: 'u1',
                      isLandscape: false,
                      isSelected: false,
                      onTap: () {},
                      onLongPress: () {},
                    ),
                    const RpgGlassCard(
                      title: 'The Vitals',
                      icon: Icons.calendar_today,
                      child: Text('Sunday • 11:30 AM'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$theme should render without overflow at 360px',
        );
      }

      await themeProvider.setTheme(AppTheme.original);
    });

    test('Batch 3 (Lip Gloss, Lychee Lily, Velvet Dust, Lavender Haze) fonts and 4-layer tokens are configured', () {
      const expectedFiles = <String>[
        'assets/fonts/Fredoka-SemiBold.ttf',
        'assets/fonts/DMSerifDisplay-Regular.ttf',
        'assets/fonts/CormorantGaramond-Bold.ttf',
        'assets/fonts/Quicksand-Bold.ttf',
      ];
      for (final path in expectedFiles) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: '$path must exist');
        expect(f.lengthSync(), greaterThan(5000));
      }

      final lipGloss = AppThemePersonality.forTheme(AppTheme.lipGloss);
      expect(lipGloss.displayFontFamily, 'Fredoka');
      expect(lipGloss.shapeStyle, AppThemeShapeStyle.plushGloss);
      expect(lipGloss.cardShape(), isA<GlossyPillBorder>());
      expect(lipGloss.iconFamily, AppThemeIconFamily.rounded);
      expect(lipGloss.craftAccent, AppThemeCraftAccent.pearlGlossEdge);
      expect(lipGloss.hasCardGlow, isTrue);

      final lycheeLily = AppThemePersonality.forTheme(AppTheme.lycheeLily);
      expect(lycheeLily.displayFontFamily, 'DMSerifDisplay');
      expect(lycheeLily.shapeStyle, AppThemeShapeStyle.botanicalSquircle);
      expect(lycheeLily.cardShape(), isA<ContinuousRectangleBorder>());
      expect(lycheeLily.iconFamily, AppThemeIconFamily.rounded);
      expect(lycheeLily.craftAccent, AppThemeCraftAccent.botanicalRibbon);

      final velvetDust = AppThemePersonality.forTheme(AppTheme.velvetDust);
      expect(velvetDust.displayFontFamily, 'CormorantGaramond');
      expect(velvetDust.shapeStyle, AppThemeShapeStyle.loungeEditorial);
      expect(velvetDust.iconFamily, AppThemeIconFamily.outlined);
      expect(velvetDust.craftAccent, AppThemeCraftAccent.velvetShimmer);
      expect(velvetDust.hasCardGlow, isTrue);

      final lavenderHaze = AppThemePersonality.forTheme(AppTheme.lavenderHaze);
      expect(lavenderHaze.displayFontFamily, 'Quicksand');
      expect(lavenderHaze.shapeStyle, AppThemeShapeStyle.cloudPillow);
      expect(lavenderHaze.iconFamily, AppThemeIconFamily.rounded);
      expect(lavenderHaze.craftAccent, AppThemeCraftAccent.auroraMist);
      expect(lavenderHaze.hasCardGlow, isTrue);
    });

    testWidgets('Batch 3 themes render core components at 360px width without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sampleEvent = Event(
        id: 'b3-test',
        type: 'vibe_check',
        hostId: 'host-1',
        title: 'Botanical Patio Tea & Late-Night Dessert Run',
        location: 'Rose Garden Conservatory',
        details: 'Vote for your favorite spot',
        time: DateTime.now().add(const Duration(days: 3)),
        isPast: false,
      );
      const sampleInvite = Invitation(
        uid: 'u1',
        eventId: 'b3-test',
        status: 'pending',
      );

      for (final theme in const [
        AppTheme.lipGloss,
        AppTheme.lycheeLily,
        AppTheme.velvetDust,
        AppTheme.lavenderHaze,
      ]) {
        await themeProvider.setTheme(theme);
        await tester.pumpWidget(
          MaterialApp(
            theme: themeProvider.themeData,
            home: Scaffold(
              floatingActionButton: const HomeActionFab(),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    FeedFilterBar(
                      selectedFilter: FeedFilter.thisMonth,
                      onFilterChanged: (_) {},
                    ),
                    EventSummaryCard.fromModel(
                      event: sampleEvent,
                      invitation: sampleInvite,
                      myUid: 'u1',
                      isLandscape: false,
                      isSelected: false,
                      onTap: () {},
                      onLongPress: () {},
                    ),
                    const RpgGlassCard(
                      title: 'The Vitals',
                      icon: Icons.calendar_today,
                      child: Text('Friday • 8:00 PM'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$theme should render without overflow at 360px',
        );
      }

      await themeProvider.setTheme(AppTheme.original);
    });

    test('Batch 4 (Golden Hour, Vigilante, Midnight Sky, Knight Beyond) 4-layer tokens are configured', () {
      final goldenHour = AppThemePersonality.forTheme(AppTheme.goldenHour);
      expect(goldenHour.displayFontFamily, 'Fraunces');
      expect(goldenHour.shapeStyle, AppThemeShapeStyle.editorialWarm);
      expect(goldenHour.iconFamily, AppThemeIconFamily.rounded);
      expect(goldenHour.craftAccent, AppThemeCraftAccent.sunsetHorizon);
      expect(goldenHour.hasCardGlow, isTrue);

      final vigilante = AppThemePersonality.forTheme(AppTheme.darkBlue);
      expect(vigilante.displayFontFamily, 'SpaceGrotesk');
      expect(vigilante.shapeStyle, AppThemeShapeStyle.tacticalSharp);
      expect(vigilante.cardShape(), isA<BeveledRectangleBorder>());
      expect(vigilante.iconFamily, AppThemeIconFamily.sharp);
      expect(vigilante.craftAccent, AppThemeCraftAccent.tacticalCobaltRail);
      expect(vigilante.hasCardGlow, isTrue);

      final midnightSky = AppThemePersonality.forTheme(AppTheme.dark);
      expect(midnightSky.displayFontFamily, 'Syne');
      expect(midnightSky.shapeStyle, AppThemeShapeStyle.celestialSmooth);
      expect(midnightSky.iconFamily, AppThemeIconFamily.outlined);
      expect(midnightSky.craftAccent, AppThemeCraftAccent.celestialStarline);
      expect(midnightSky.hasCardGlow, isTrue);

      final knightBeyond = AppThemePersonality.forTheme(AppTheme.beyondDark);
      expect(knightBeyond.displayFontFamily, 'ChakraPetch');
      expect(knightBeyond.shapeStyle, AppThemeShapeStyle.cyberChamfer);
      expect(knightBeyond.cardShape(), isA<CyberHudBorder>());
      expect(knightBeyond.iconFamily, AppThemeIconFamily.sharp);
      expect(knightBeyond.craftAccent, AppThemeCraftAccent.crimsonBladeRail);
      expect(knightBeyond.hasCardGlow, isTrue);

      // Every single one of the 16 themes now has a bundled Display font
      for (final theme in AppTheme.values) {
        expect(
          AppThemePersonality.forTheme(theme).displayFontFamily,
          isNotNull,
          reason: '$theme must have a bundled display font family',
        );
      }
    });

    testWidgets('Batch 4 themes render core components at 360px width without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sampleEvent = Event(
        id: 'b4-test',
        type: 'event',
        hostId: 'host-1',
        title: 'Midnight Rooftop Observatory & Cinema Marathon',
        location: 'Neo-Gotham Lookout Tower',
        details: 'Bring jackets',
        time: DateTime.now().add(const Duration(days: 4)),
        isPast: false,
      );
      const sampleInvite = Invitation(
        uid: 'u1',
        eventId: 'b4-test',
        status: 'going',
      );

      for (final theme in const [
        AppTheme.goldenHour,
        AppTheme.darkBlue,
        AppTheme.dark,
        AppTheme.beyondDark,
      ]) {
        await themeProvider.setTheme(theme);
        await tester.pumpWidget(
          MaterialApp(
            theme: themeProvider.themeData,
            home: Scaffold(
              floatingActionButton: const HomeActionFab(),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    FeedFilterBar(
                      selectedFilter: FeedFilter.nextWeek,
                      onFilterChanged: (_) {},
                    ),
                    EventSummaryCard.fromModel(
                      event: sampleEvent,
                      invitation: sampleInvite,
                      myUid: 'u1',
                      isLandscape: false,
                      isSelected: false,
                      onTap: () {},
                      onLongPress: () {},
                    ),
                    const RpgGlassCard(
                      title: 'The Vitals',
                      icon: Icons.calendar_today,
                      child: Text('Saturday • 10:00 PM'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$theme should render without overflow at 360px',
        );
      }

      await themeProvider.setTheme(AppTheme.original);
    });

    test('All 16 themes have unique craft accents, valid bundled fonts, and preserved enum ordinals', () {
      const allFontFiles = <String, String>{
        'PlusJakartaSans': 'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
        'Cinzel': 'assets/fonts/Cinzel-Bold.ttf',
        'Orbitron': 'assets/fonts/Orbitron-Bold.ttf',
        'ChakraPetch': 'assets/fonts/ChakraPetch-Bold.ttf',
        'PlayfairDisplay': 'assets/fonts/PlayfairDisplay-Bold.ttf',
        'Syne': 'assets/fonts/Syne-Bold.ttf',
        'Fraunces': 'assets/fonts/Fraunces-Bold.ttf',
        'SpaceGrotesk': 'assets/fonts/SpaceGrotesk-Bold.ttf',
        'Fredoka': 'assets/fonts/Fredoka-SemiBold.ttf',
        'DMSerifDisplay': 'assets/fonts/DMSerifDisplay-Regular.ttf',
        'CormorantGaramond': 'assets/fonts/CormorantGaramond-Bold.ttf',
        'Quicksand': 'assets/fonts/Quicksand-Bold.ttf',
      };

      for (final entry in allFontFiles.entries) {
        final file = File(entry.value);
        expect(file.existsSync(), isTrue, reason: '${entry.value} must exist');
        expect(file.lengthSync(), greaterThan(5000));
      }

      final usedFonts = <String>{};
      final usedCraftAccents = <AppThemeCraftAccent>{};

      for (var i = 0; i < AppTheme.values.length; i++) {
        final theme = AppTheme.values[i];
        expect(theme.index, i);
        final p = AppThemePersonality.forTheme(theme);
        expect(allFontFiles.containsKey(p.displayFontFamily), isTrue);
        usedFonts.add(p.displayFontFamily!);
        usedCraftAccents.add(p.craftAccent);
      }

      // All 12 bundled fonts are used and every theme has its own craft accent
      expect(usedFonts.length, allFontFiles.length);
      expect(usedCraftAccents.length, AppTheme.values.length);
    });

    testWidgets('Full 16-theme cross-viewport stress test (360px narrow, 430px portrait, 1200px wide)', (
      tester,
    ) async {
      final sampleEvent = Event(
        id: 'matrix-test',
        type: 'event',
        hostId: 'host-1',
        title: 'Squad Championship Watch Party & Late-Night Tacos',
        location: 'Grand Rooftop Terrace, Downtown',
        details: 'RSVP before Friday night!',
        time: DateTime.now().add(const Duration(days: 2)),
        isPast: false,
      );
      const sampleInvite = Invitation(
        uid: 'u1',
        eventId: 'matrix-test',
        status: 'pending',
      );

      Future<void> pumpShowcaseAt(Size size, AppTheme theme) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await themeProvider.setTheme(theme);

        await tester.pumpWidget(
          MaterialApp(
            theme: themeProvider.themeData,
            home: Scaffold(
              floatingActionButton: const HomeActionFab(),
              body: CustomScrollView(
                slivers: [
                  const SharedSliverAppBar(
                    title: 'My Feed',
                    collapsedTitle: 'My Feed',
                    subtitle: 'Upcoming Plans',
                    expandedHeight: 150,
                    hasBackButton: false,
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          FeedFilterBar(
                            selectedFilter: FeedFilter.thisWeek,
                            onFilterChanged: (_) {},
                          ),
                          EventSummaryCard.fromModel(
                            event: sampleEvent,
                            invitation: sampleInvite,
                            myUid: 'u1',
                            isLandscape: size.width >= 840,
                            isSelected: false,
                            onTap: () {},
                            onLongPress: () {},
                          ),
                          const RpgGlassCard(
                            title: 'The Vitals',
                            icon: Icons.calendar_today,
                            child: Text('Saturday • 7:00 PM'),
                          ),
                          const InfoCard(
                            title: 'Squad Intel',
                            icon: Icons.info_outline,
                            child: Text('Street parking around back.'),
                          ),
                          const TcgProfileCard(
                            displayName: 'Alex Sanchez',
                            username: 'alex_s',
                            statusText: 'Ready for hangouts',
                            hp: 240,
                            mana: 180,
                            originDate: 'Joined Oct 2026',
                            showPhone: false,
                            displayPhone: '',
                            avatarColor: Colors.deepPurple,
                            isSelf: true,
                          ),
                          const SizedBox(height: 16),
                          EditorActionButtons(
                            isEditing: false,
                            isMainHost: true,
                            isPast: false,
                            isLoading: false,
                            submitText: 'Send Invite',
                            onSubmit: () {},
                            onDelete: () {},
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$theme overflowed at ${size.width.toInt()}x${size.height.toInt()}',
        );
      }

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Narrow 360px across ALL 16 themes
      for (final theme in AppTheme.values) {
        await pumpShowcaseAt(const Size(360, 800), theme);
      }

      // Representative portrait (430px) & wide desktop (1200px) across every shape family
      for (final theme in const [
        AppTheme.original,
        AppTheme.royalPurple,
        AppTheme.cyberPunk,
        AppTheme.elGrito,
        AppTheme.lipGloss,
        AppTheme.lycheeLily,
        AppTheme.beyondDark,
      ]) {
        await pumpShowcaseAt(const Size(430, 932), theme);
        await pumpShowcaseAt(const Size(1200, 900), theme);
      }

      await themeProvider.setTheme(AppTheme.original);
    });
  });
}
