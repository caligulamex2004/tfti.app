import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/components/teams/assign_teams_sheet.dart';
import 'package:tftiapp/models/team_model.dart';
import 'package:tftiapp/services/app_toast.dart';

void main() {
  final sampleTeams = [
    const TeamCircle(id: 'team-work', name: 'Work Besties'),
    const TeamCircle(id: 'team-gym', name: 'Gym Crew'),
    const TeamCircle(id: 'team-game', name: 'Board Game Night'),
  ];

  group('AssignTeamsSheet Tests', () {
    testWidgets(
      'pre-selects existing teams, disables Save until changed, and saves multi-team toggles atomically',
      (tester) async {
        List<String>? savedIds;
        List<String>? returnedIds;
        final List<AppToastMessage> toasts = [];
        final StreamSubscription<AppToastMessage> toastSub =
            AppToast.onToast.listen(toasts.add);
        addTearDown(toastSub.cancel);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    returnedIds = await AssignTeamsSheet.show(
                      context,
                      myUid: 'my-uid',
                      friendUid: 'friend-brock',
                      friendName: 'Brock',
                      friendAvatarColor: Colors.blue,
                      initialTeams: sampleTeams,
                      initialSelectedCircleIds: {'team-work'},
                      onSave: (circleIds) async {
                        savedIds = circleIds;
                      },
                    );
                  },
                  child: const Text('Open Assign'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Assign'));
        await tester.pumpAndSettle();

        expect(find.text('Assign Brock'), findsOneWidget);
        expect(find.text('In Work Besties'), findsOneWidget);
        expect(find.text('Board Game Night'), findsOneWidget);
        expect(find.text('Gym Crew'), findsOneWidget);
        expect(find.text('Work Besties'), findsOneWidget);

        // Save is disabled initially because nothing has changed
        final initialSaveButton = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Save Changes'),
        );
        expect(initialSaveButton.onPressed, isNull);

        // Add Gym Crew and Board Game Night, and remove Work Besties
        await tester.tap(find.text('Gym Crew'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Board Game Night'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Work Besties'));
        await tester.pumpAndSettle();

        expect(find.text('In 2 teams'), findsOneWidget);
        expect(find.text('Save (2 Teams)'), findsOneWidget);

        // Tap Save
        await tester.tap(find.text('Save (2 Teams)'));
        await tester.pumpAndSettle();

        expect(savedIds, equals(['team-game', 'team-gym']));
        expect(returnedIds, equals(['team-game', 'team-gym']));
        expect(find.text('Assign Brock'), findsNothing);
        expect(toasts, isNotEmpty);
        expect(toasts.last.type, equals(AppToastType.success));
        expect(toasts.last.message, contains('Brock is now in 2 teams!'));
      },
    );

    testWidgets(
      're-disables Save when toggled back to initial membership',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AssignTeamsSheet(
                myUid: 'my-uid',
                friendUid: 'friend-brock',
                friendName: 'Brock',
                friendAvatarColor: Colors.blue,
                initialTeams: sampleTeams,
                initialSelectedCircleIds: const {'team-gym'},
                onSave: (_) async {},
              ),
            ),
          ),
        );

        await tester.tap(find.text('Work Besties'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Save (2 Teams)'),
              )
              .onPressed,
          isNotNull,
        );

        await tester.tap(find.text('Work Besties'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Save Changes'),
              )
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets(
      'clearing all teams shows Remove from All Teams CTA and saves empty list',
      (tester) async {
        List<String>? savedIds;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    AssignTeamsSheet.show(
                      context,
                      myUid: 'my-uid',
                      friendUid: 'friend-brock',
                      friendName: 'Brock',
                      friendAvatarColor: Colors.blue,
                      initialTeams: sampleTeams,
                      initialSelectedCircleIds: const {'team-gym'},
                      onSave: (circleIds) async {
                        savedIds = circleIds;
                      },
                    );
                  },
                  child: const Text('Open Assign'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Assign'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Gym Crew'));
        await tester.pumpAndSettle();

        expect(find.text('Not in any teams yet'), findsOneWidget);
        expect(find.text('Remove from All Teams'), findsOneWidget);

        await tester.tap(find.text('Remove from All Teams'));
        await tester.pumpAndSettle();

        expect(savedIds, isEmpty);
      },
    );

    testWidgets(
      'shows zero-teams empty state and auto-selects a newly created first team',
      (tester) async {
        List<String>? savedIds;
        String? createdTeamName;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    AssignTeamsSheet.show(
                      context,
                      myUid: 'my-uid',
                      friendUid: 'friend-misty',
                      friendName: 'Misty',
                      friendAvatarColor: Colors.teal,
                      initialTeams: const [],
                      initialSelectedCircleIds: const {},
                      onCreateTeam: (name) async {
                        createdTeamName = name;
                        return 'team-new-1';
                      },
                      onSave: (circleIds) async {
                        savedIds = circleIds;
                      },
                    );
                  },
                  child: const Text('Open Empty'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Empty'));
        await tester.pumpAndSettle();

        expect(find.text('No Teams Yet'), findsOneWidget);
        expect(find.text('Create Your First Team'), findsOneWidget);

        // Launch inline CreateTeamSheet
        await tester.tap(find.text('Create Your First Team'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Weekend Squad');
        await tester.pump();
        await tester.tap(find.text('Create Team'));
        await tester.pumpAndSettle();

        expect(createdTeamName, equals('Weekend Squad'));
        expect(find.text('Weekend Squad'), findsOneWidget);
        expect(find.text('NEW'), findsOneWidget);
        expect(find.text('In Weekend Squad'), findsOneWidget);
        expect(find.text('Save (1 Team)'), findsOneWidget);

        await tester.tap(find.text('Save (1 Team)'));
        await tester.pumpAndSettle();

        expect(savedIds, equals(['team-new-1']));
      },
    );

    testWidgets(
      'inline + New button creates and auto-selects a new team alongside existing selections',
      (tester) async {
        List<String>? savedIds;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    AssignTeamsSheet.show(
                      context,
                      myUid: 'my-uid',
                      friendUid: 'friend-ash',
                      friendName: 'Ash',
                      friendAvatarColor: Colors.red,
                      initialTeams: sampleTeams,
                      initialSelectedCircleIds: const {'team-gym'},
                      onCreateTeam: (name) async => 'team-friday',
                      onSave: (circleIds) async {
                        savedIds = circleIds;
                      },
                    );
                  },
                  child: const Text('Open With Teams'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open With Teams'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('New'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Friday Hoops');
        await tester.pump();
        await tester.tap(find.text('Create Team'));
        await tester.pumpAndSettle();

        expect(find.text('Friday Hoops'), findsOneWidget);
        expect(find.text('NEW'), findsOneWidget);
        expect(find.text('Save (2 Teams)'), findsOneWidget);

        await tester.tap(find.text('Save (2 Teams)'));
        await tester.pumpAndSettle();

        expect(savedIds, equals(['team-friday', 'team-gym']));
      },
    );

    testWidgets(
      'keeps sheet open and shows error toast when save fails',
      (tester) async {
        final List<AppToastMessage> toasts = [];
        final StreamSubscription<AppToastMessage> toastSub =
            AppToast.onToast.listen(toasts.add);
        addTearDown(toastSub.cancel);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AssignTeamsSheet(
                myUid: 'my-uid',
                friendUid: 'friend-brock',
                friendName: 'Brock',
                friendAvatarColor: Colors.blue,
                initialTeams: sampleTeams,
                initialSelectedCircleIds: const {},
                onSave: (_) async => throw Exception('Network error'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Gym Crew'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save (1 Team)'));
        await tester.pumpAndSettle();

        // Still open and ready to retry
        expect(find.text('Assign Brock'), findsOneWidget);
        expect(find.text('Save (1 Team)'), findsOneWidget);
        expect(toasts, isNotEmpty);
        expect(toasts.last.type, equals(AppToastType.error));
      },
    );
  });
}
