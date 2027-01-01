import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:tftiapp/models/user_profile.dart';
import 'place_service.dart';
import 'user_cache_repository.dart';

class UserService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Stream of the user's domain profile
  static Stream<UserProfile?> userProfileStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserProfile.fromFirestore(doc);
    });
  }

  /// Get a snapshot of the user's profile
  static Future<UserProfile?> getUserProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return UserProfile.fromFirestore(doc);
  }

  /// Update core user profile fields
  static Future<void> updateProfile({
    required String uid,
    String? displayName,
    String? username,
    String? status,
    int? avatarColor,
    String? phoneNumber,
    bool? isPhonePublic,
    bool? isSearchableByPhone,
    bool? autoExportCalendar,
    Map<String, dynamic>? additionalFields,
  }) async {
    final Map<String, dynamic> updates = {};

    if (displayName != null && displayName.trim().isNotEmpty) {
      updates['displayName'] = displayName.trim();
    }
    if (username != null && username.trim().isNotEmpty) {
      updates['username'] = username.trim().toLowerCase();
    }
    if (status != null) {
      updates['status'] = status.trim();
      updates['statusText'] = status.trim();
    }
    if (avatarColor != null) {
      updates['avatarColor'] = avatarColor;
    }
    if (phoneNumber != null) {
      updates['phoneNumber'] = phoneNumber;
    }
    if (isPhonePublic != null) {
      updates['isPhonePublic'] = isPhonePublic;
      updates['showPhoneNumber'] = isPhonePublic;
    }
    if (isSearchableByPhone != null) {
      updates['isSearchableByPhone'] = isSearchableByPhone;
    } else if (isPhonePublic != null) {
      updates['isSearchableByPhone'] = isPhonePublic;
    }
    if (autoExportCalendar != null) {
      updates['autoExportCalendar'] = autoExportCalendar;
    }
    if (additionalFields != null) {
      updates.addAll(additionalFields);
    }

    if (updates.isEmpty) return;

    updates['lastUpdatedAt'] = FieldValue.serverTimestamp();

    await _firestore.collection('users').doc(uid).update(updates);

    // Invalidate local memory cache so HomeFeed, teams, and chat immediately see changes
    UserCacheRepository.instance.invalidateUser(uid);

    if (displayName != null && displayName.trim().isNotEmpty && _auth.currentUser != null) {
      await _auth.currentUser!.updateDisplayName(displayName.trim());
    }
  }

  /// Compresses and uploads an avatar image to Storage and saves url to user doc
  static Future<String> uploadAvatar({
    required String uid,
    File? imageFile,
    Uint8List? imageBytes,
  }) async {
    assert(
      imageFile != null || imageBytes != null,
      "Either imageFile or imageBytes must be provided",
    );
    final Uint8List bytes =
        imageBytes ?? await imageFile!.readAsBytes();
    Uint8List compressedBytes = bytes;
    try {
      compressedBytes = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 512,
        minHeight: 512,
        quality: 75,
      );
    } catch (e) {
      debugPrint("Avatar compression error (using raw bytes): $e");
    }

    final Reference ref = _storage.ref().child('profile_images/$uid/avatar.jpg');

    final UploadTask uploadTask = ref.putData(
      compressedBytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final TaskSnapshot snapshot = await uploadTask;
    final String downloadUrl = await snapshot.ref.getDownloadURL();

    await _firestore.collection('users').doc(uid).update({
      'avatarUrl': downloadUrl,
    });
    UserCacheRepository.instance.invalidateUser(uid);

    if (_auth.currentUser != null && _auth.currentUser!.uid == uid) {
      await _auth.currentUser!.updatePhotoURL(downloadUrl);
    }

    return downloadUrl;
  }

  /// Removes avatar from storage and deletes field from user document
  static Future<void> deleteAvatar({required String uid}) async {
    try {
      final Reference ref = _storage.ref().child('profile_images/$uid/avatar.jpg');
      await ref.delete();
    } catch (e) {
      debugPrint("Storage avatar file might not exist: $e");
    }

    await _firestore.collection('users').doc(uid).update({
      'avatarUrl': FieldValue.delete(),
    });
    UserCacheRepository.instance.invalidateUser(uid);

    if (_auth.currentUser != null && _auth.currentUser!.uid == uid) {
      await _auth.currentUser!.updatePhotoURL(null);
    }
  }

  /// Checks if a lowercase username is available for registration using the
  /// canonical `/usernames/{username}` reservation registry.
  static Future<bool> isUsernameAvailable(
    String username, {
    String? currentUid,
  }) async {
    final clean = username.trim().toLowerCase().replaceAll(RegExp(r'^@'), '');
    if (clean.isEmpty) return false;

    final doc = await _firestore.collection('usernames').doc(clean).get();
    if (!doc.exists) return true;
    final ownerUid = doc.data()?['uid'] as String?;
    if (currentUid != null && ownerUid == currentUid) return true;
    return false;
  }

  /// Registers an FCM token for push notifications on an existing user doc.
  static Future<void> saveFcmToken(String uid, String token) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'lastActive': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') return;
      rethrow;
    }
  }

  /// Unregisters an FCM token (e.g. on logout)
  static Future<void> removeFcmToken(String uid, String token) async {
    await _firestore.collection('users').doc(uid).update({
      'fcmTokens': FieldValue.arrayRemove([token]),
    });
  }

  /// Permanently deletes user data across storage, subcollections, invitations,
  /// hosted events/seasons, and Firebase Auth via the server-side `deleteMyAccount`
  /// Admin SDK callable so deletion is atomic and never leaves half-wiped accounts.
  static Future<void> deleteAccount(User user) async {
    final callable = FirebaseFunctions.instance.httpsCallable(
      'deleteMyAccount',
    );
    await callable.call();

    UserCacheRepository.instance.clear();
    PlaceService.clearCache();

    try {
      await _auth.signOut();
    } catch (_) {}
  }

  /// Toggle blocked status of a target user
  static Future<void> toggleBlockUser({
    required String myUid,
    required String targetUid,
    required bool isBlocked,
  }) async {
    final userRef = _firestore.collection('users').doc(myUid);
    if (isBlocked) {
      await userRef.update({
        'blockedUids': FieldValue.arrayUnion([targetUid]),
      });
    } else {
      await userRef.update({
        'blockedUids': FieldValue.arrayRemove([targetUid]),
      });
    }
  }
}
