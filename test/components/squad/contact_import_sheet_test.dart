import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/components/squad/contact_import_sheet.dart';
import 'package:tftiapp/services/contact_resolver.dart';

void main() {
  tearDown(() {
    ContactResolver.instance.clearForTest();
  });

  group('ContactImportSheet Tests', () {
    testWidgets(
      'switches Add button to Teams pill after adding and updates pill count after assigning',
      (tester) async {
        final addedUids = <String>[];
        String? assignedFriendName;

        final onTftiUsers = [
          {
            'uid': 'user-1',
            'displayName': 'Alex Mercer',
            'contactName': 'Alex Mercer',
            'username': 'alexm',
            'phoneNumber': '+15551234567',
            'avatarColor': Colors.indigo.toARGB32(),
          },
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ContactImportSheet(
                onTfti: onTftiUsers,
                notOnTfti: const [],
                myUid: 'my-uid',
                onInviteSms: (_) {},
                onFriendAdded: addedUids.add,
                onAddContact: (_) async {},
                onAssignTeams: (context, user, resolvedName) async {
                  assignedFriendName = resolvedName;
                  return ['team-a', 'team-b'];
                },
              ),
            ),
          ),
        );

        expect(find.text('Add'), findsOneWidget);
        expect(find.text('Teams'), findsNothing);

        // Tap Add
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();

        expect(addedUids, equals(['user-1']));
        expect(find.text('Add'), findsNothing);
        expect(find.text('Teams'), findsOneWidget);

        // Tap Teams pill
        await tester.tap(find.text('Teams'));
        await tester.pumpAndSettle();

        expect(assignedFriendName, equals('Alex'));
        expect(find.text('2 Teams'), findsOneWidget);
      },
    );
  });
}
