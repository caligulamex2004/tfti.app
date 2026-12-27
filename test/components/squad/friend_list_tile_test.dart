import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/components/squad/friend_list_tile.dart';
import 'package:tftiapp/services/contact_resolver.dart';
import 'package:tftiapp/services/contact_service.dart';

void main() {
  final sampleUserData = {
    'uid': 'user-brock',
    'displayName': 'Brock',
    'username': 'pewter_gym',
    'phoneNumber': '+15559876543',
    'avatarColor': Colors.blue.toARGB32(),
    'hp': 85,
    'mana': 40,
  };

  tearDown(() {
    ContactResolver.instance.clearForTest();
  });

  Widget buildTile({
    Map<String, dynamic>? userData,
    bool isGoated = false,
    bool isBlocked = false,
    bool sortByScore = false,
    List<String>? teamNames,
    VoidCallback? onManageTeams,
    Future<bool> Function(DismissDirection)? confirmDismiss,
    Function(DismissDirection)? onDismissed,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: FriendListTile(
          userData: userData ?? sampleUserData,
          currentUserId: 'my-uid',
          isGoated: isGoated,
          isBlocked: isBlocked,
          sortByScore: sortByScore,
          teamNames: teamNames,
          onManageTeams: onManageTeams,
          confirmDismiss: confirmDismiss ?? (_) async => true,
          onDismissed: onDismissed ?? (_) {},
        ),
      ),
    );
  }

  group('FriendListTile Tests', () {
    testWidgets('Renders display name, username, and initials avatar', (tester) async {
      await tester.pumpWidget(buildTile());

      expect(find.text('Brock'), findsOneWidget);
      expect(find.text('@pewter_gym'), findsOneWidget);
      expect(find.text('B'), findsOneWidget); // Initial in CircleAvatar
      expect(find.byIcon(Symbols.star), findsNothing);
      expect(find.byIcon(Icons.block), findsNothing);
    });

    testWidgets(
      'Renders local contact name, contact badge, and ~ DisplayName (@username) subtitle when resolved',
      (tester) async {
        ContactResolver.instance.seedForTest({
          '(555) 987-6543': 'Harrison Ford',
        });

        await tester.pumpWidget(buildTile());

        expect(find.text('Harrison'), findsOneWidget);
        expect(find.text('H'), findsOneWidget);
        expect(find.byIcon(Icons.contact_phone_outlined), findsOneWidget);
        expect(find.text('~ Brock (@pewter_gym)'), findsOneWidget);
      },
    );

    testWidgets('Renders goated star icon when friend isGoated is true', (tester) async {
      await tester.pumpWidget(buildTile(isGoated: true));

      expect(find.text('Brock'), findsOneWidget);
      expect(find.byIcon(Symbols.star), findsOneWidget);
      expect(find.byIcon(Icons.block), findsNothing);
    });

    testWidgets('Renders block icon when friend isBlocked is true', (tester) async {
      await tester.pumpWidget(buildTile(isBlocked: true));

      expect(find.text('Brock'), findsOneWidget);
      expect(find.byIcon(Icons.block), findsOneWidget);
      expect(find.byIcon(Symbols.star), findsNothing);
    });

    testWidgets('Renders HP and Mana score columns when sortByScore is true', (tester) async {
      await tester.pumpWidget(buildTile(sortByScore: true));

      expect(find.text('85'), findsOneWidget); // HP
      expect(find.text('40'), findsOneWidget); // Mana
    });

    testWidgets('Swipe left triggers confirmDismiss and onDismissed without calling onManageTeams', (tester) async {
      bool confirmCalled = false;
      bool dismissedCalled = false;
      bool manageTeamsCalled = false;

      await tester.pumpWidget(
        buildTile(
          onManageTeams: () => manageTeamsCalled = true,
          confirmDismiss: (_) async {
            confirmCalled = true;
            return true;
          },
          onDismissed: (_) {
            dismissedCalled = true;
          },
        ),
      );

      // Drag from right to left to trigger dismissal
      await tester.drag(find.text('Brock'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(confirmCalled, isTrue);
      expect(dismissedCalled, isTrue);
      expect(manageTeamsCalled, isFalse);
    });

    testWidgets(
      'Swipe right triggers onManageTeams and snaps back without dismissing tile',
      (tester) async {
        bool confirmCalled = false;
        bool dismissedCalled = false;
        bool manageTeamsCalled = false;

        await tester.pumpWidget(
          buildTile(
            onManageTeams: () => manageTeamsCalled = true,
            confirmDismiss: (_) async {
              confirmCalled = true;
              return true;
            },
            onDismissed: (_) {
              dismissedCalled = true;
            },
          ),
        );

        // Drag from left to right to trigger team assignment
        await tester.drag(find.text('Brock'), const Offset(500, 0));
        await tester.pumpAndSettle();

        expect(manageTeamsCalled, isTrue);
        expect(confirmCalled, isFalse);
        expect(dismissedCalled, isFalse);
        // Tile snapped back and remains mounted
        expect(find.text('Brock'), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping tile opens UserProfileSheet with Manage Teams row showing current team names',
      (tester) async {
        bool manageTeamsCalled = false;

        await tester.pumpWidget(
          buildTile(
            teamNames: const ['Gym Crew', 'Work Besties'],
            onManageTeams: () => manageTeamsCalled = true,
          ),
        );

        await tester.tap(find.text('Brock'));
        await tester.pumpAndSettle();

        expect(find.text('Manage Teams'), findsOneWidget);
        expect(find.text('Gym Crew, Work Besties'), findsOneWidget);

        await tester.tap(find.text('Manage Teams'));
        await tester.pumpAndSettle();

        expect(manageTeamsCalled, isTrue);
        // UserProfileSheet was popped before invoking onManageTeams
        expect(find.text('Manage Teams'), findsNothing);
      },
    );

    testWidgets(
      'Renders contact name according to miniProfileFormat preference (Full, First, First+LastInitial, GivenName)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        ContactResolver.instance.seedForTest({
          '(555) 987-6543': 'Robert Michael Yen',
        });

        // Default miniProfileFormat is firstName
        await tester.pumpWidget(buildTile());
        expect(find.text('Robert'), findsOneWidget);

        // Full Name
        await ContactResolver.instance.setMiniProfileFormat(
          DisplayNameFormat.fullName,
        );
        await tester.pumpWidget(buildTile());
        expect(find.text('Robert Michael Yen'), findsOneWidget);

        // First Name Last Initial
        await ContactResolver.instance.setMiniProfileFormat(
          DisplayNameFormat.firstNameLastInitial,
        );
        await tester.pumpWidget(buildTile());
        expect(find.text('Robert Y.'), findsOneWidget);

        // Given Name (First + Middle)
        await ContactResolver.instance.setMiniProfileFormat(
          DisplayNameFormat.givenName,
        );
        await tester.pumpWidget(buildTile());
        expect(find.text('Robert Michael'), findsOneWidget);
      },
    );
  });
}
