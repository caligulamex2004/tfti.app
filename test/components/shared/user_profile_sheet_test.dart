import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/components/shared/user_profile_sheet.dart';

void main() {
  group('UserProfileSheet Self-Action & Safety Tests', () {
    testWidgets(
      'hides Add to Squad, Manage Teams, VIP, Block, and Report actions when viewing self',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UserProfileSheet(
                userData: {
                  'uid': 'user-1',
                  'displayName': 'Alex Host',
                  'username': 'alex',
                  'phoneNumber': '+15551234567',
                  'createdAt': DateTime(2026, 1, 15),
                },
                currentUserId: 'user-1',
                showAddButton: true,
                onAddFriend: (_, _, _) {},
                onManageTeams: () {},
                onToggleGoated: (_) {},
                onToggleBlocked: (_) {},
                onReportUser: (_, _) {},
              ),
            ),
          ),
        );

        expect(find.text('Add to Squad'), findsNothing);
        expect(find.text('Manage Teams'), findsNothing);
        expect(find.text('Add to VIP'), findsNothing);
        expect(find.text('Block User (Shadow Ban)'), findsNothing);
        expect(find.text('Report User'), findsNothing);
        expect(find.text('Joined Jan 2026'), findsOneWidget);
      },
    );

    testWidgets(
      'shows VIP, Block, Manage Teams, and Report actions when viewing another user',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UserProfileSheet(
                userData: {
                  'uid': 'user-2',
                  'displayName': 'Sam Friend',
                  'username': 'sam',
                  'phoneNumber': '+15559876543',
                },
                currentUserId: 'user-1',
                showAddButton: true,
                onAddFriend: (_, _, _) {},
                onManageTeams: () {},
                onToggleGoated: (_) {},
                onToggleBlocked: (_) {},
                onReportUser: (_, _) {},
              ),
            ),
          ),
        );

        expect(find.text('Add to Squad'), findsOneWidget);
        expect(find.text('Manage Teams'), findsOneWidget);
        expect(find.text('Add to VIP'), findsOneWidget);
        expect(find.text('Block User (Shadow Ban)'), findsOneWidget);
        expect(find.text('Report User'), findsOneWidget);
      },
    );
  });
}
