import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';

import '../components/account/account_danger_card.dart';
import '../components/account/account_edit_card.dart';
import '../components/account/account_settings_card.dart';
import '../components/account/qr_code_sheet.dart';
import '../components/account/tip_jar_sheet.dart';
import '../components/shared/image_cropper_dialog.dart';
import '../components/shared/shared_sliver_app_bar.dart';
import '../components/shared/tcg_profile_card.dart';
import '../components/shared/web_camera_photo_dialog.dart';
import '../pages/preferences_page.dart';
import '../services/app_toast.dart';
import '../services/place_service.dart';
import '../services/user_cache_repository.dart';
import '../services/user_service.dart';
import '../services/notification_service.dart';
import '../utils/phone_formatter.dart';
import '../utils/theme_provider.dart';
import '../utils/responsive_layout.dart';

/// Result of reconciling an incoming Firestore `users/{uid}` snapshot against
/// the local edit state of [AccountPage].
@visibleForTesting
class AccountIdentitySnapshotResolution {
  final bool hasLoadedInitialData;
  final String? nextNameText;
  final String initialName;
  final String? nextStatusText;
  final String initialStatus;
  final bool showPhoneNumber;
  final bool initialPhoneVisibility;

  const AccountIdentitySnapshotResolution({
    required this.hasLoadedInitialData,
    required this.nextNameText,
    required this.initialName,
    required this.nextStatusText,
    required this.initialStatus,
    required this.showPhoneNumber,
    required this.initialPhoneVisibility,
  });
}

/// Pure reconciliation logic for [AccountPage] snapshots.
///
/// Prevents stub user documents (e.g. FCM-token-only writes before signup
/// provisioning completes) from prematurely latching `_hasLoadedInitialData`
/// with an empty displayName, and safely hydrates late-arriving remote
/// displayName/status updates without clobbering active user edits.
@visibleForTesting
AccountIdentitySnapshotResolution resolveAccountIdentitySnapshot({
  required Map<String, dynamic> data,
  required String authDisplayName,
  required bool hasLoadedInitialData,
  required String currentNameText,
  required String currentStatusText,
  required String initialName,
  required String initialStatus,
  required bool isNameFocused,
  required bool isStatusFocused,
  required bool currentPhoneVisibility,
  required bool initialPhoneVisibility,
}) {
  final serverName = (data['displayName'] as String?)?.trim() ?? '';
  final cleanAuthName = authDisplayName.trim();
  final resolvedName = serverName.isNotEmpty ? serverName : cleanAuthName;

  final hasStatusKey =
      data.containsKey('statusText') || data.containsKey('status');
  final serverStatus =
      (data['statusText'] ?? data['status'] ?? '').toString().trim();

  final hasPhoneVisKey =
      data.containsKey('isPhonePublic') || data.containsKey('showPhoneNumber');
  final serverPhoneVisibility =
      (data['isPhonePublic'] ?? data['showPhoneNumber']) != false;

  final hasProfilePayload =
      resolvedName.isNotEmpty ||
      data.containsKey('username') ||
      data.containsKey('createdAt') ||
      hasStatusKey ||
      hasPhoneVisKey;

  if (!hasLoadedInitialData) {
    if (!hasProfilePayload) {
      return AccountIdentitySnapshotResolution(
        hasLoadedInitialData: false,
        nextNameText: null,
        initialName: initialName,
        nextStatusText: null,
        initialStatus: initialStatus,
        showPhoneNumber: currentPhoneVisibility,
        initialPhoneVisibility: initialPhoneVisibility,
      );
    }

    final shouldFillName =
        !isNameFocused &&
        currentNameText.trim().isEmpty &&
        resolvedName.isNotEmpty;

    final shouldFillStatus =
        !isStatusFocused &&
        currentStatusText.trim().isEmpty &&
        serverStatus.isNotEmpty;

    final nextPhoneVisibility =
        hasPhoneVisKey ? serverPhoneVisibility : currentPhoneVisibility;

    return AccountIdentitySnapshotResolution(
      hasLoadedInitialData: true,
      nextNameText: shouldFillName ? resolvedName : null,
      initialName: resolvedName,
      nextStatusText: shouldFillStatus ? serverStatus : null,
      initialStatus: serverStatus,
      showPhoneNumber: nextPhoneVisibility,
      initialPhoneVisibility: nextPhoneVisibility,
    );
  }

  String? nextNameText;
  String nextInitialName = initialName;
  if (resolvedName.isNotEmpty && resolvedName != initialName) {
    final trimmedCurrent = currentNameText.trim();
    if (!isNameFocused &&
        (trimmedCurrent.isEmpty || trimmedCurrent == initialName)) {
      nextNameText = resolvedName;
      nextInitialName = resolvedName;
    }
  }

  String? nextStatusText;
  String nextInitialStatus = initialStatus;
  if (hasStatusKey && serverStatus != initialStatus) {
    if (!isStatusFocused && currentStatusText.trim() == initialStatus) {
      nextStatusText = serverStatus;
      nextInitialStatus = serverStatus;
    }
  }

  bool nextPhoneVisibility = currentPhoneVisibility;
  bool nextInitialPhoneVisibility = initialPhoneVisibility;
  if (hasPhoneVisKey &&
      serverPhoneVisibility != initialPhoneVisibility &&
      currentPhoneVisibility == initialPhoneVisibility) {
    nextPhoneVisibility = serverPhoneVisibility;
    nextInitialPhoneVisibility = serverPhoneVisibility;
  }

  return AccountIdentitySnapshotResolution(
    hasLoadedInitialData: true,
    nextNameText: nextNameText,
    initialName: nextInitialName,
    nextStatusText: nextStatusText,
    initialStatus: nextInitialStatus,
    showPhoneNumber: nextPhoneVisibility,
    initialPhoneVisibility: nextInitialPhoneVisibility,
  );
}

/// Diff payload computed before calling [UserService.updateProfile].
@visibleForTesting
class AccountIdentityPatch {
  final String? displayName;
  final String? status;
  final int? avatarColor;
  final bool? isPhonePublic;

  const AccountIdentityPatch({
    this.displayName,
    this.status,
    this.avatarColor,
    this.isPhonePublic,
  });

  bool get hasChanges =>
      displayName != null ||
      status != null ||
      avatarColor != null ||
      isPhonePublic != null;
}

/// Computes which identity fields should be written to Firestore.
///
/// An empty displayName is never written (protecting user identity), while
/// independent fields (status, signature color, phone privacy) still save.
@visibleForTesting
AccountIdentityPatch computeAccountIdentityPatch({
  required String currentName,
  required String initialName,
  required String currentStatus,
  required String initialStatus,
  required int currentColorValue,
  required int initialColorValue,
  required bool currentPhoneVisibility,
  required bool initialPhoneVisibility,
}) {
  final trimmedName = currentName.trim();
  final trimmedStatus = currentStatus.trim();

  final nameChanged = trimmedName.isNotEmpty && trimmedName != initialName;
  final statusChanged = trimmedStatus != initialStatus;
  final colorChanged = currentColorValue != initialColorValue;
  final phoneVisibilityChanged =
      currentPhoneVisibility != initialPhoneVisibility;

  return AccountIdentityPatch(
    displayName: nameChanged ? trimmedName : null,
    status: statusChanged ? trimmedStatus : null,
    avatarColor: colorChanged ? currentColorValue : null,
    isPhonePublic: phoneVisibilityChanged ? currentPhoneVisibility : null,
  );
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> with WidgetsBindingObserver {
  final _nameController = TextEditingController();
  final _statusController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _statusFocusNode = FocusNode();

  String _phoneNumber = '';
  String? _currentUsername;

  int _selectedColorValue = Colors.blue.toARGB32();
  bool _isLoading = false;
  bool _showPhoneNumber = true;

  String? _avatarUrl;
  bool _isUploadingAvatar = false;

  int _hp = 0;
  int _mana = 0;
  String _originDate = "";

  StreamSubscription<DocumentSnapshot>? _userSub;
  Timer? _autoSaveDebounceTimer;
  bool _hasLoadedInitialData = false;
  String _initialName = '';
  String _initialStatus = '';
  int _initialColorValue = Colors.blue.toARGB32();
  bool _initialPhoneVisibility = true;

  final List<Color> _colors = [
    Colors.blue,
    const Color(0xFFEE0909), // Beyond Dark
    const Color(0xFF1C8D6C), // Jade Edge
    const Color(0xFFFFAB00), // Electric Amber
    const Color(0xFF2E1065), // Royal Purple
    const Color(0xFF00E5FF), // Cyber Punk
    const Color(0xFFFF9A9E), // Lip Gloss
    Colors.black,
    Colors.white,
  ];

  bool _isSigningOutOrDeleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nameFocusNode.addListener(_onNameFocusChanged);
    _statusFocusNode.addListener(_onStatusFocusChanged);
    _listenToUserData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveDebounceTimer?.cancel();
    if (!_isSigningOutOrDeleting && _hasLoadedInitialData) {
      _autoSaveIdentity();
    }
    _userSub?.cancel();
    _nameFocusNode.removeListener(_onNameFocusChanged);
    _statusFocusNode.removeListener(_onStatusFocusChanged);
    _nameFocusNode.dispose();
    _statusFocusNode.dispose();
    _nameController.dispose();
    _statusController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _autoSaveIdentity();
    }
  }

  void _onNameFocusChanged() {
    if (!_nameFocusNode.hasFocus) {
      _autoSaveIdentity();
    }
  }

  void _onStatusFocusChanged() {
    if (!_statusFocusNode.hasFocus) {
      _autoSaveIdentity();
    }
  }

  void _scheduleDebouncedSave() {
    if (!_hasLoadedInitialData || _isSigningOutOrDeleting) return;
    _autoSaveDebounceTimer?.cancel();
    _autoSaveDebounceTimer = Timer(
      const Duration(milliseconds: 600),
      _autoSaveIdentity,
    );
  }

  void _listenToUserData() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (user.metadata.creationTime != null) {
      final dt = user.metadata.creationTime!;
      final List<String> months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      _originDate = "${months[dt.month - 1]} ${dt.year}";
    }

    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((doc) {
          if (!doc.exists) return;
          final data = doc.data() as Map<String, dynamic>;
          final latestAuthUser = FirebaseAuth.instance.currentUser;

          if (mounted) {
            setState(() {
              if (data.containsKey('username')) {
                _currentUsername = data['username'];
              }
              if (data.containsKey('hp')) _hp = data['hp'];
              if (data.containsKey('mana')) _mana = data['mana'];
              if (data.containsKey('avatarUrl')) _avatarUrl = data['avatarUrl'];
              if (data.containsKey('avatarColor')) {
                _selectedColorValue = data['avatarColor'];
              }

              if (data.containsKey('createdAt') && data['createdAt'] != null) {
                final Timestamp ts = data['createdAt'];
                final dt = ts.toDate();
                final List<String> months = [
                  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
                ];
                _originDate = "${months[dt.month - 1]} ${dt.year}";
              }

              if (data.containsKey('phoneNumber')) {
                _phoneNumber = PhoneFormatter.beautify(
                  data['phoneNumber'] ?? '',
                );
              }

              final wasInitialLoad = !_hasLoadedInitialData;
              final resolved = resolveAccountIdentitySnapshot(
                data: data,
                authDisplayName: latestAuthUser?.displayName ?? '',
                hasLoadedInitialData: _hasLoadedInitialData,
                currentNameText: _nameController.text,
                currentStatusText: _statusController.text,
                initialName: _initialName,
                initialStatus: _initialStatus,
                isNameFocused: _nameFocusNode.hasFocus,
                isStatusFocused: _statusFocusNode.hasFocus,
                currentPhoneVisibility: _showPhoneNumber,
                initialPhoneVisibility: _initialPhoneVisibility,
              );

              if (resolved.nextNameText != null) {
                _nameController.text = resolved.nextNameText!;
              }
              if (resolved.nextStatusText != null) {
                _statusController.text = resolved.nextStatusText!;
              }
              _initialName = resolved.initialName;
              _initialStatus = resolved.initialStatus;
              if (wasInitialLoad && resolved.hasLoadedInitialData) {
                _initialColorValue = _selectedColorValue;
              }
              _showPhoneNumber = resolved.showPhoneNumber;
              _initialPhoneVisibility = resolved.initialPhoneVisibility;
              _hasLoadedInitialData = resolved.hasLoadedInitialData;
            });
          }
        });
  }

  Future<void> _autoSaveIdentity() async {
    _autoSaveDebounceTimer?.cancel();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !_hasLoadedInitialData || _isSigningOutOrDeleting) {
      return;
    }

    final patch = computeAccountIdentityPatch(
      currentName: _nameController.text,
      initialName: _initialName,
      currentStatus: _statusController.text,
      initialStatus: _initialStatus,
      currentColorValue: _selectedColorValue,
      initialColorValue: _initialColorValue,
      currentPhoneVisibility: _showPhoneNumber,
      initialPhoneVisibility: _initialPhoneVisibility,
    );

    if (!patch.hasChanges) {
      return;
    }

    final prevName = _initialName;
    final prevStatus = _initialStatus;
    final prevColor = _initialColorValue;
    final prevPhone = _initialPhoneVisibility;

    if (patch.displayName != null) _initialName = patch.displayName!;
    if (patch.status != null) _initialStatus = patch.status!;
    if (patch.avatarColor != null) _initialColorValue = patch.avatarColor!;
    if (patch.isPhonePublic != null) {
      _initialPhoneVisibility = patch.isPhonePublic!;
    }

    try {
      await UserService.updateProfile(
        uid: user.uid,
        displayName: patch.displayName,
        status: patch.status,
        avatarColor: patch.avatarColor,
        isPhonePublic: patch.isPhonePublic,
        isSearchableByPhone: patch.isPhonePublic,
      );
    } catch (e) {
      if (patch.displayName != null && _initialName == patch.displayName) {
        _initialName = prevName;
      }
      if (patch.status != null && _initialStatus == patch.status) {
        _initialStatus = prevStatus;
      }
      if (patch.avatarColor != null &&
          _initialColorValue == patch.avatarColor) {
        _initialColorValue = prevColor;
      }
      if (patch.isPhonePublic != null &&
          _initialPhoneVisibility == patch.isPhonePublic) {
        _initialPhoneVisibility = prevPhone;
      }
      debugPrint("Error auto-saving identity: $e");
    }
  }

  void _showAvatarOptions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text(
                "Choose from Gallery",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _uploadAvatar(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text(
                "Take a Photo",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _handleTakePhoto();
              },
            ),
            if (_avatarUrl != null) ...[
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  "Remove Photo",
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeAvatar();
                },
              ),
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _handleTakePhoto() async {
    if (kIsWeb) {
      final rawBytes = await WebCameraPhotoDialog.show(context);
      if (rawBytes == null || !mounted) return;
      final croppedBytes = await ImageCropperDialog.show(
        context,
        imageBytes: rawBytes,
        aspectRatio: 1.0,
        isCircle: true,
        title: 'Adjust Profile Photo',
        outputWidth: 1024,
        outputHeight: 1024,
      );
      if (croppedBytes == null || !mounted) return;
      await _uploadAvatarBytes(croppedBytes);
    } else {
      await _uploadAvatar(ImageSource.camera);
    }
  }

  Future<void> _uploadAvatarBytes(Uint8List imageBytes) async {
    if (!mounted) return;
    setState(() => _isUploadingAvatar = true);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isUploadingAvatar = false);
      return;
    }

    try {
      final downloadUrl = await UserService.uploadAvatar(
        uid: user.uid,
        imageBytes: imageBytes,
      );
      if (mounted) {
        setState(() => _avatarUrl = downloadUrl);
      }
    } catch (e) {
      debugPrint("Error uploading avatar: $e");
      AppToast.error("Failed to upload photo");
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _uploadAvatar(ImageSource source) async {
    final primaryColor = Theme.of(context).colorScheme.primary;

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    Uint8List? imageBytes;
    if (kIsWeb) {
      final rawBytes = await pickedFile.readAsBytes();
      if (!mounted) return;
      imageBytes = await ImageCropperDialog.show(
        context,
        imageBytes: rawBytes,
        aspectRatio: 1.0,
        isCircle: true,
        title: 'Adjust Profile Photo',
        outputWidth: 1024,
        outputHeight: 1024,
      );
      if (imageBytes == null || !mounted) return;
    } else {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: pickedFile.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressQuality: 100,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust Profile Photo',
            toolbarColor: primaryColor,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            hideBottomControls: false,
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: 'Adjust Profile Photo',
            cancelButtonTitle: 'Cancel',
            doneButtonTitle: 'Save',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
            cropStyle: CropStyle.circle,
          ),
        ],
      );

      if (croppedFile == null) return;
      imageBytes = await croppedFile.readAsBytes();
    }

    await _uploadAvatarBytes(imageBytes);
  }

  Future<void> _removeAvatar() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isUploadingAvatar = true);

    try {
      await UserService.deleteAvatar(uid: user.uid);
      if (mounted) {
        setState(() => _avatarUrl = null);
      }
    } catch (e) {
      debugPrint("Error removing avatar: $e");
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  void _showMyQrCode() {
    QrCodeSheet.show(
      context,
      username: _currentUsername ?? '',
      displayName: _nameController.text.isNotEmpty ? _nameController.text : 'Me',
      avatarUrl: _avatarUrl,
      avatarColor: _selectedColorValue,
    );
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Log Out"),
        content: const Text("Are you sure you want to log out?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text(
              "Log Out",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      _isSigningOutOrDeleting = true;
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          await NotificationService.instance.removeTokenOnLogout(user.uid);
        } catch (e) {
          debugPrint("Failed to remove FCM token on logout: $e");
        }
      }
      UserCacheRepository.instance.clear();
      PlaceService.clearCache();
      await FirebaseAuth.instance.signOut();
    }
  }

  Future<void> _deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Account?"),
        content: const Text(
          "This action is permanent. All your data, friends, and event history will be wiped. Are you sure?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Check token age for re-authentication
    try {
      final idTokenResult = await user.getIdTokenResult();
      final authTime = idTokenResult.authTime;
      if (authTime != null) {
        final diff = DateTime.now().difference(authTime);
        if (diff.inMinutes > 5) {
          if (mounted) {
            await showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text("Session Expired"),
                content: const Text(
                  "For your security, Firebase requires a recent login to delete an account. Please log out, log back in, and try again.",
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _logout();
                    },
                    child: const Text("Log Out Now"),
                  ),
                ],
              ),
            );
          }
          return;
        }
      }
    } catch (e) {
      debugPrint("Error checking token age: $e");
    }

    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      await UserService.deleteAccount(user);
    } catch (e) {
      debugPrint("Fatal Account Deletion Error: $e");
      AppToast.error("Error deleting account: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildTcgPreviewCard(bool isDark, Color primaryColor) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.visibility,
              color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
              size: 16,
            ),
            const SizedBox(width: 8),
            Text(
              "Public Profile Preview",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: Listenable.merge([_nameController, _statusController]),
          builder: (context, _) => TcgProfileCard(
            displayName: _nameController.text.trim().isNotEmpty
                ? _nameController.text
                : "No Name",
            username: _currentUsername ?? "",
            statusText: _statusController.text.trim(),
            hp: _hp,
            mana: _mana,
            originDate: _originDate,
            showPhone: _showPhoneNumber,
            displayPhone: _showPhoneNumber && _phoneNumber.isNotEmpty
                ? _phoneNumber
                : "Hidden",
            avatarUrl: _avatarUrl,
            avatarColor: Color(_selectedColorValue),
            isGoated: false,
            isSelf: true,
            onAvatarTap: _showAvatarOptions,
            isUploadingAvatar: _isUploadingAvatar,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isLandscape = context.isWideScreen;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final qrAction = Padding(
      padding: EdgeInsets.only(right: isLandscape ? 4.0 : 16.0),
      child: Center(
        child: InkWell(
          onTap: _showMyQrCode,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: themeProvider.pillBackgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.qr_code, color: themeProvider.pillTextColor, size: 16),
                const SizedBox(width: 6),
                Text(
                  "QR",
                  style: TextStyle(
                    color: themeProvider.pillTextColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (isLandscape) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 50,
              child: CustomScrollView(
                slivers: [
                  SharedSliverAppBar(
                    title: "Account",
                    collapsedTitle: "Account",
                    expandedHeight: 56.0,
                    hasBackButton: ModalRoute.of(context)?.canPop ?? false,
                    actions: [qrAction],
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          _buildTcgPreviewCard(isDark, primaryColor),
                          const SizedBox(height: 24),
                          AccountEditCard(
                            nameController: _nameController,
                            statusController: _statusController,
                            nameFocusNode: _nameFocusNode,
                            statusFocusNode: _statusFocusNode,
                            phoneNumber: _phoneNumber,
                            showPhoneNumber: _showPhoneNumber,
                            onShowPhoneChanged: (val) {
                              setState(() => _showPhoneNumber = val);
                            },
                            selectedColorValue: _selectedColorValue,
                            colors: _colors,
                            onColorSelected: (col) {
                              setState(() => _selectedColorValue = col.toARGB32());
                            },
                            onSave: _autoSaveIdentity,
                            onFieldChanged: _scheduleDebouncedSave,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
            ),
            Expanded(
              flex: 50,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    AccountSettingsCard(
                      onPreferencesTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PreferencesPage(),
                          ),
                        );
                      },
                      onTipJarTap: () => TipJarSheet.show(context),
                    ),
                    const SizedBox(height: 24),
                    AccountLogoutCard(onLogout: _logout),
                    const SizedBox(height: 36),
                    AccountDangerCard(onDeleteAccount: _deleteAccount),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          SharedSliverAppBar(
            title: "Account",
            collapsedTitle: "Account",
            expandedHeight: 140.0,
            hasBackButton: ModalRoute.of(context)?.canPop ?? false,
            actions: [qrAction],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  _buildTcgPreviewCard(isDark, primaryColor),
                  const SizedBox(height: 24),
                  AccountEditCard(
                    nameController: _nameController,
                    statusController: _statusController,
                    nameFocusNode: _nameFocusNode,
                    statusFocusNode: _statusFocusNode,
                    phoneNumber: _phoneNumber,
                    showPhoneNumber: _showPhoneNumber,
                    onShowPhoneChanged: (val) {
                      setState(() => _showPhoneNumber = val);
                    },
                    selectedColorValue: _selectedColorValue,
                    colors: _colors,
                    onColorSelected: (col) {
                      setState(() => _selectedColorValue = col.toARGB32());
                    },
                    onSave: _autoSaveIdentity,
                    onFieldChanged: _scheduleDebouncedSave,
                  ),
                  const SizedBox(height: 24),
                  AccountSettingsCard(
                    onPreferencesTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PreferencesPage(),
                        ),
                      );
                    },
                    onTipJarTap: () => TipJarSheet.show(context),
                  ),
                  const SizedBox(height: 24),
                  AccountLogoutCard(onLogout: _logout),
                  const SizedBox(height: 36),
                  AccountDangerCard(onDeleteAccount: _deleteAccount),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
