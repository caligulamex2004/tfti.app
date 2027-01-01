import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/pages/account_page.dart';
import 'package:tftiapp/utils/auth_service.dart';

void main() {
  group('AccountPage snapshot reconciliation (first-time signup race)', () {
    test(
      'stub FCM-only user doc does not latch initial load; subsequent full doc hydrates Marcus Rivera',
      () {
        // Snapshot 1: partial stub document written before signup finishes
        final stubResult = resolveAccountIdentitySnapshot(
          data: const {
            'fcmToken': 'token-123',
            'fcmTokens': ['token-123'],
            'lastActive': null,
          },
          authDisplayName: '',
          hasLoadedInitialData: false,
          currentNameText: '',
          currentStatusText: '',
          initialName: '',
          initialStatus: '',
          isNameFocused: false,
          isStatusFocused: false,
          currentPhoneVisibility: true,
          initialPhoneVisibility: true,
        );

        expect(stubResult.hasLoadedInitialData, isFalse);
        expect(stubResult.nextNameText, isNull);
        expect(stubResult.initialName, '');

        // Snapshot 2: full profile written by AuthService.ensureUserDocExists
        final fullResult = resolveAccountIdentitySnapshot(
          data: const {
            'displayName': 'Marcus Rivera',
            'username': 'marcusrivera',
            'isPhonePublic': true,
          },
          authDisplayName: 'Marcus Rivera',
          hasLoadedInitialData: stubResult.hasLoadedInitialData,
          currentNameText: '',
          currentStatusText: '',
          initialName: stubResult.initialName,
          initialStatus: stubResult.initialStatus,
          isNameFocused: false,
          isStatusFocused: false,
          currentPhoneVisibility: stubResult.showPhoneNumber,
          initialPhoneVisibility: stubResult.initialPhoneVisibility,
        );

        expect(fullResult.hasLoadedInitialData, isTrue);
        expect(fullResult.nextNameText, 'Marcus Rivera');
        expect(fullResult.initialName, 'Marcus Rivera');
      },
    );

    test(
      'late-arriving displayName still hydrates even after hasLoadedInitialData is true',
      () {
        // Initial load arrived with username only (no displayName yet)
        final first = resolveAccountIdentitySnapshot(
          data: const {'username': 'marcusrivera'},
          authDisplayName: '',
          hasLoadedInitialData: false,
          currentNameText: '',
          currentStatusText: '',
          initialName: '',
          initialStatus: '',
          isNameFocused: false,
          isStatusFocused: false,
          currentPhoneVisibility: true,
          initialPhoneVisibility: true,
        );

        expect(first.hasLoadedInitialData, isTrue);
        expect(first.nextNameText, isNull);

        // Next snapshot carries the displayName
        final second = resolveAccountIdentitySnapshot(
          data: const {
            'username': 'marcusrivera',
            'displayName': 'Marcus Rivera',
          },
          authDisplayName: 'Marcus Rivera',
          hasLoadedInitialData: first.hasLoadedInitialData,
          currentNameText: '',
          currentStatusText: '',
          initialName: first.initialName,
          initialStatus: first.initialStatus,
          isNameFocused: false,
          isStatusFocused: false,
          currentPhoneVisibility: first.showPhoneNumber,
          initialPhoneVisibility: first.initialPhoneVisibility,
        );

        expect(second.nextNameText, 'Marcus Rivera');
        expect(second.initialName, 'Marcus Rivera');
      },
    );

    test(
      'does not overwrite active user edits when name or status field is focused',
      () {
        final result = resolveAccountIdentitySnapshot(
          data: const {
            'displayName': 'Remote Name',
            'statusText': 'Remote Status',
          },
          authDisplayName: 'Remote Name',
          hasLoadedInitialData: true,
          currentNameText: 'Marcus Typing',
          currentStatusText: 'Grabbing coffee',
          initialName: 'Marcus Rivera',
          initialStatus: 'Old Status',
          isNameFocused: true,
          isStatusFocused: true,
          currentPhoneVisibility: true,
          initialPhoneVisibility: true,
        );

        expect(result.nextNameText, isNull);
        expect(result.nextStatusText, isNull);
        expect(result.initialName, 'Marcus Rivera');
        expect(result.initialStatus, 'Old Status');
      },
    );

    test('hydrates remote status update when field is unfocused and clean', () {
      final result = resolveAccountIdentitySnapshot(
        data: const {
          'displayName': 'Marcus Rivera',
          'statusText': 'At the park',
        },
        authDisplayName: 'Marcus Rivera',
        hasLoadedInitialData: true,
        currentNameText: 'Marcus Rivera',
        currentStatusText: '',
        initialName: 'Marcus Rivera',
        initialStatus: '',
        isNameFocused: false,
        isStatusFocused: false,
        currentPhoneVisibility: true,
        initialPhoneVisibility: true,
      );

      expect(result.nextStatusText, 'At the park');
      expect(result.initialStatus, 'At the park');
    });
  });

  group('computeAccountIdentityPatch (decoupled status & empty-name guard)', () {
    test(
      'saves status, color, and phone privacy even when displayName is empty',
      () {
        final patch = computeAccountIdentityPatch(
          currentName: '   ',
          initialName: 'Marcus Rivera',
          currentStatus: 'Down for tacos',
          initialStatus: '',
          currentColorValue: 0xFFEE0909,
          initialColorValue: 0xFF2196F3,
          currentPhoneVisibility: false,
          initialPhoneVisibility: true,
        );

        expect(patch.hasChanges, isTrue);
        expect(patch.displayName, isNull);
        expect(patch.status, 'Down for tacos');
        expect(patch.avatarColor, 0xFFEE0909);
        expect(patch.isPhonePublic, isFalse);
      },
    );

    test('allows clearing an existing status back to empty string', () {
      final patch = computeAccountIdentityPatch(
        currentName: 'Marcus Rivera',
        initialName: 'Marcus Rivera',
        currentStatus: '   ',
        initialStatus: 'Down for tacos',
        currentColorValue: 0xFF2196F3,
        initialColorValue: 0xFF2196F3,
        currentPhoneVisibility: true,
        initialPhoneVisibility: true,
      );

      expect(patch.hasChanges, isTrue);
      expect(patch.displayName, isNull);
      expect(patch.status, '');
    });

    test('reports no changes when nothing differs from baseline', () {
      final patch = computeAccountIdentityPatch(
        currentName: '  Marcus Rivera  ',
        initialName: 'Marcus Rivera',
        currentStatus: '  Chilling  ',
        initialStatus: 'Chilling',
        currentColorValue: 0xFF2196F3,
        initialColorValue: 0xFF2196F3,
        currentPhoneVisibility: true,
        initialPhoneVisibility: true,
      );

      expect(patch.hasChanges, isFalse);
    });
  });

  group('AuthService.runWithProfileProvisioning', () {
    test('sets isProvisioningProfile true while running and resets after', () async {
      expect(AuthService.isProvisioningProfile.value, isFalse);

      bool observedInside = false;
      final value = await AuthService.runWithProfileProvisioning(() async {
        observedInside = AuthService.isProvisioningProfile.value;
        return 42;
      });

      expect(observedInside, isTrue);
      expect(value, 42);
      expect(AuthService.isProvisioningProfile.value, isFalse);
    });

    test('always resets isProvisioningProfile to false on error', () async {
      expect(AuthService.isProvisioningProfile.value, isFalse);

      await expectLater(
        () => AuthService.runWithProfileProvisioning<void>(() async {
          expect(AuthService.isProvisioningProfile.value, isTrue);
          throw StateError('provisioning failed');
        }),
        throwsStateError,
      );

      expect(AuthService.isProvisioningProfile.value, isFalse);
    });
  });
}
