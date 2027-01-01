import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
// intl_phone_field still uses legacy flutter/material.dart widgets/types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy_material
    show InputDecoration, Material, MaterialType, OutlineInputBorder;
import 'package:material_ui/material_ui.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import '../services/notification_service.dart';

// --- AUTH PHONE FIELD ---
class AuthPhoneField extends StatelessWidget {
  final TextEditingController controller;
  final Function(String) onChanged;

  const AuthPhoneField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(
      child: legacy_material.Material(
        type: legacy_material.MaterialType.transparency,
        child: IntlPhoneField(
          controller: controller,
          initialCountryCode: 'US',
          dropdownIconPosition: IconPosition.trailing,
          dropdownIcon: Icon(
            Icons.arrow_drop_down,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
          style: TextStyle(color: isDark ? Colors.white : Colors.black87),
          decoration: legacy_material.InputDecoration(
            labelText: "Phone Number",
            labelStyle: TextStyle(
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
            filled: true,
            fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
            border: legacy_material.OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 16,
            ),
          ),
          onChanged: (phone) => onChanged(phone.completeNumber),
        ),
      ),
    );
  }
}

class AuthService {
  /// Signals that post-authentication profile provisioning (`ensureUserDocExists`)
  /// is currently running so `AuthWrapper` keeps `LoginPage` mounted and does not
  /// prematurely mount `MainShell`/`AccountPage` before `users/{uid}` is created.
  static final ValueNotifier<bool> isProvisioningProfile = ValueNotifier<bool>(
    false,
  );

  static int _provisioningDepth = 0;

  static Future<T> runWithProfileProvisioning<T>(
    Future<T> Function() action,
  ) async {
    _provisioningDepth++;
    if (!isProvisioningProfile.value) {
      isProvisioningProfile.value = true;
    }
    try {
      return await action();
    } finally {
      _provisioningDepth--;
      if (_provisioningDepth <= 0) {
        _provisioningDepth = 0;
        if (isProvisioningProfile.value) {
          isProvisioningProfile.value = false;
        }
      }
    }
  }

  static Future<void> saveDeviceToken(User user) async {
    try {
      await NotificationService.instance.syncDeviceToken();
    } catch (e) {
      debugPrint("❌ Error saving FCM token: $e");
    }
  }

  static Future<void> ensureUserDocExists({
    required User user,
    required String enteredName,
    required String enteredUsername,
    required bool agreedToToS,
    required bool agreedToPrivacy,
  }) async {
    final userDoc = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);
    final docSnapshot = await userDoc.get();

    String finalName = enteredName.trim();
    if (finalName.isEmpty) {
      finalName = user.phoneNumber ?? "Unknown User";
    }

    final data = docSnapshot.data();
    final isNewUser =
        !docSnapshot.exists ||
        data == null ||
        !data.containsKey('username') ||
        !data.containsKey('createdAt');

    if (isNewUser) {
      // BRAND NEW USER: Run a transaction to safely claim username and create profile
      String cleanUsername = enteredUsername.trim().toLowerCase();
      if (cleanUsername.startsWith('@')) {
        cleanUsername = cleanUsername.substring(1);
      }
      if (cleanUsername.isEmpty) {
        final fallbackBase =
            user.uid.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        cleanUsername =
            'user_${fallbackBase.length >= 6 ? fallbackBase.substring(0, 6) : fallbackBase}';
      }
      if (cleanUsername.length > 20) {
        cleanUsername = cleanUsername.substring(0, 20);
      }

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final usernameRef = FirebaseFirestore.instance
            .collection('usernames')
            .doc(cleanUsername);
        final nameDoc = await transaction.get(usernameRef);

        String claimedUsername = cleanUsername;
        if (nameDoc.exists) {
          // Failsafe: If username was snatched between pre-flight check and SMS entry,
          // keep total length <= 20 chars to satisfy firestore.rules regex.
          final suffix =
              DateTime.now().millisecondsSinceEpoch.toString().substring(9);
          final baseMax = 20 - (suffix.length + 1);
          final truncatedBase = cleanUsername.length > baseMax
              ? cleanUsername.substring(0, baseMax)
              : cleanUsername;
          claimedUsername = '${truncatedBase}_$suffix';

          final fallbackRef = FirebaseFirestore.instance
              .collection('usernames')
              .doc(claimedUsername);
          final fallbackDoc = await transaction.get(fallbackRef);
          if (fallbackDoc.exists) {
            final uidSuffix = user.uid
                .toLowerCase()
                .replaceAll(RegExp(r'[^a-z0-9]'), '')
                .padRight(4, '0')
                .substring(0, 4);
            final altBaseMax = 20 - (uidSuffix.length + 1);
            final altBase = cleanUsername.length > altBaseMax
                ? cleanUsername.substring(0, altBaseMax)
                : cleanUsername;
            claimedUsername = '${altBase}_$uidSuffix';
            transaction.set(
              FirebaseFirestore.instance
                  .collection('usernames')
                  .doc(claimedUsername),
              {'uid': user.uid},
            );
          } else {
            transaction.set(fallbackRef, {'uid': user.uid});
          }
        } else {
          transaction.set(usernameRef, {'uid': user.uid});
        }

        transaction.set(userDoc, {
          'uid': user.uid,
          'phoneNumber': user.phoneNumber,
          'displayName': finalName,
          'username': claimedUsername,
          'avatarColor': Colors.blue.toARGB32(),
          'showPhoneNumber': true,
          'isPhonePublic': true,
          'isSearchableByPhone': true,
          'createdAt': FieldValue.serverTimestamp(),
          'agreedToToS': agreedToToS,
          'agreedToPrivacy': agreedToPrivacy,
        }, SetOptions(merge: true));
      });

      await user.updateDisplayName(finalName);
    } else {
      // EXISTING USER LOGGING IN: Just ensure phone number is patched
      if (!data.containsKey('phoneNumber')) {
        await userDoc.set({
          'phoneNumber': user.phoneNumber,
        }, SetOptions(merge: true));
      }
    }
  }

  static Future<bool> checkPhoneExists(String phoneNumber) async {
    final callable = FirebaseFunctions.instance.httpsCallable(
      'checkPhoneExists',
    );
    final result = await callable.call(<String, dynamic>{
      'phoneNumber': phoneNumber,
    });
    if (result.data is Map) {
      return (result.data as Map)['exists'] == true;
    }
    return false;
  }

  static Future<bool> checkUsernameExists(String username) async {
    String cleanName = username.trim().toLowerCase();
    if (cleanName.startsWith('@')) {
      cleanName = cleanName.substring(1);
    }

    final usernameDoc = await FirebaseFirestore.instance
        .collection('usernames')
        .doc(cleanName)
        .get();

    return usernameDoc.exists;
  }
}
