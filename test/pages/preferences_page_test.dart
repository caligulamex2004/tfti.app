import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/components/feed/feed_filter_bar.dart';
import 'package:tftiapp/components/feed/feed_skeleton.dart';
import 'package:tftiapp/pages/preferences_page.dart';
import 'package:tftiapp/utils/feed_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    feedPreferences.resetForTesting();
  });

  group('PreferencesPage Default View Tests', () {
    testWidgets('Renders Feed card above Appearance with all 6 filter chips in portrait', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: PreferencesPage(),
        ),
      );
      await tester.pumpAndSettle();

      final feedHeader = find.text('Feed');
      final appearanceHeader = find.text('Appearance');

      expect(feedHeader, findsOneWidget);
      expect(appearanceHeader, findsOneWidget);
      expect(find.text('Default View'), findsOneWidget);

      // Feed card must be positioned above Appearance card
      expect(
        tester.getTopLeft(feedHeader).dy,
        lessThan(tester.getTopLeft(appearanceHeader).dy),
      );

      // All 6 filter chips render
      for (final filter in FeedFilter.values) {
        expect(find.byKey(ValueKey('default_view_${filter.name}')), findsOneWidget);
        expect(find.text(filter.label), findsOneWidget);
      }

      // Tapping a chip updates FeedPreferences and persists to SharedPreferences
      final allChip = find.byKey(const ValueKey('default_view_all'));
      await tester.ensureVisible(allChip);
      await tester.tap(allChip);
      await tester.pumpAndSettle();

      expect(feedPreferences.defaultFilter, FeedFilter.all);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(FeedPreferences.defaultFilterPrefKey),
        FeedFilter.all.name,
      );
    });

    testWidgets('Renders Feed card above Appearance in landscape layout', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: PreferencesPage(),
        ),
      );
      await tester.pumpAndSettle();

      final feedHeader = find.text('Feed');
      final appearanceHeader = find.text('Appearance');

      expect(feedHeader, findsOneWidget);
      expect(appearanceHeader, findsOneWidget);
      expect(
        tester.getTopLeft(feedHeader).dy,
        lessThan(tester.getTopLeft(appearanceHeader).dy),
      );

      final vipChip = find.byKey(const ValueKey('default_view_vip'));
      await tester.tap(vipChip);
      await tester.pumpAndSettle();

      expect(feedPreferences.defaultFilter, FeedFilter.vip);
    });

    testWidgets('FeedSkeleton uses feedPreferences.defaultFilter by default', (
      WidgetTester tester,
    ) async {
      await feedPreferences.setDefaultFilter(FeedFilter.thisMonth);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FeedSkeleton(),
          ),
        ),
      );

      final filterBar = tester.widget<FeedFilterBar>(find.byType(FeedFilterBar));
      expect(filterBar.selectedFilter, FeedFilter.thisMonth);
    });
  });
}
