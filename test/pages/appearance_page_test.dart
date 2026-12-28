import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/pages/appearance_page.dart';
import 'package:tftiapp/pages/preferences_page.dart';
import 'package:tftiapp/theme/app_theme_personality.dart';
import 'package:tftiapp/utils/feed_preferences.dart';
import 'package:tftiapp/utils/theme_provider.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    feedPreferences.resetForTesting();
    await themeProvider.setTheme(AppTheme.original);
  });

  group('AppearancePage Gallery Tests', () {
    testWidgets('Navigates from PreferencesPage Themes & Appearance tile to AppearancePage', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: themeProvider,
          builder: (context, _) => MaterialApp(
            theme: themeProvider.themeData,
            home: const PreferencesPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const Key('preferences_appearance_gallery_tile'));
      expect(tile, findsOneWidget);
      expect(find.text('Themes & Appearance'), findsOneWidget);

      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(AppearancePage), findsOneWidget);
      expect(find.byKey(const Key('appearance_tab_light')), findsOneWidget);
      expect(find.byKey(const Key('appearance_tab_dark')), findsOneWidget);
    });

    testWidgets('Switches between Light and Dark tabs and applies selected theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: themeProvider,
          builder: (context, _) => MaterialApp(
            theme: themeProvider.themeData,
            home: const AppearancePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starts on Light tab for Daylight theme
      expect(find.text('Light (8)'), findsOneWidget);
      expect(find.text('Dark (8)'), findsOneWidget);
      expect(find.byKey(const ValueKey('appearance_theme_card_original')), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);

      // Switch to Dark tab
      await tester.tap(find.byKey(const Key('appearance_tab_dark')));
      await tester.pumpAndSettle();

      final cyberCard = find.byKey(const ValueKey('appearance_theme_card_cyberPunk'));
      await tester.scrollUntilVisible(
        cyberCard,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(cyberCard);
      await tester.pumpAndSettle();

      expect(themeProvider.currentTheme, AppTheme.cyberPunk);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('selected_theme'), AppTheme.cyberPunk.index);
      expect(find.text('Active'), findsOneWidget);
    });

    testWidgets('Renders without overflow on narrow 360px phone width across both tabs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: themeProvider,
          builder: (context, _) => MaterialApp(
            theme: themeProvider.themeData,
            home: const AppearancePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Scroll through Light themes
      await tester.scrollUntilVisible(
        find.byKey(
          ValueKey(
            'appearance_theme_card_${AppThemePersonality.lightThemes.last.name}',
          ),
        ),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Scroll back up and check Dark tab
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 2600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('appearance_tab_dark')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.byKey(
          ValueKey(
            'appearance_theme_card_${AppThemePersonality.darkThemes.last.name}',
          ),
        ),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders 2-column grid cleanly on wide 1200px screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: themeProvider,
          builder: (context, _) => MaterialApp(
            theme: themeProvider.themeData,
            home: const AppearancePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SliverGrid), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
