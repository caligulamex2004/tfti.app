import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_contacts/flutter_contacts.dart';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

// --- COMPONENTS & UTILITIES ---
import '../models/squad_request_model.dart';
import '../models/user_profile.dart';
import '../components/squad/add_friend_section.dart';
import '../components/squad/suggested_squad_rail.dart';
import '../components/squad/qr_duo_sheet.dart';
import '../components/squad/friend_list_feed.dart';
import '../components/squad/contact_import_sheet.dart';
import '../components/squad/squad_requests_section.dart';
import '../components/teams/assign_teams_sheet.dart';
import '../services/app_shortcut_service.dart';
import '../services/app_toast.dart';
import '../services/contact_service.dart';
import '../services/contact_resolver.dart';
import '../services/friend_service.dart';
import '../services/user_cache_repository.dart';
import '../components/shared/shared_sliver_app_bar.dart';
import '../utils/responsive_layout.dart';

class SquadPage extends StatefulWidget {
  const SquadPage({super.key});

  @override
  State<SquadPage> createState() => _SquadPageState();
}

class _SquadPageState extends State<SquadPage> {
  bool _sortByScore = true;

  final Set<String> _removedFriendUids = {};
  Set<String> _myFriendUids = {};
  StreamSubscription? _friendsSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSubscription;
  final ValueNotifier<UserProfile?> _myProfileNotifier =
      ValueNotifier<UserProfile?>(null);

  // Current user profile details for QR and Link sharing
  String _myUsername = "";
  String _myDisplayName = "";
  String? _myAvatarUrl;
  int _myAvatarColor = Colors.blue.toARGB32();

  // Suggested Squad state
  List<Map<String, dynamic>> _suggestedUsers = [];
  final Set<String> _suggestedAddedUids = {};
  final Set<String> _addingSuggestedUids = {};
  bool _isLoadingSuggestions = false;
  bool _hasLoadedInitialContactSuggestions = false;
  Stream<List<SquadRequest>>? _incomingRequestsStream;
  String? _incomingRequestsUid;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserProfile();
    _listenToCurrentUserProfile();
    _listenToFriends();
    AppShortcutService.instance.scanQrTrigger.addListener(_onScanQrTriggered);

    if (!kIsWeb) {
      ContactResolver.instance.warmUpIfPermitted();
      ContactResolver.instance.addListener(_onContactResolverUpdated);
    }
  }

  @override
  void dispose() {
    _friendsSubscription?.cancel();
    _profileSubscription?.cancel();
    _myProfileNotifier.dispose();
    AppShortcutService.instance.scanQrTrigger.removeListener(
      _onScanQrTriggered,
    );
    if (!kIsWeb) {
      ContactResolver.instance.removeListener(_onContactResolverUpdated);
    }
    super.dispose();
  }

  void _onScanQrTriggered() {
    if (!mounted) return;
    _openQrDuo(initialScanTab: true);
  }

  void _onContactResolverUpdated() {
    if (mounted) {
      setState(() {});
      if (ContactResolver.instance.hasWarmedUp &&
          !_hasLoadedInitialContactSuggestions) {
        _hasLoadedInitialContactSuggestions = true;
        _loadSuggestedContacts();
      }
    }
  }

  void _applyCurrentUserProfile(UserProfile profile) {
    _myProfileNotifier.value = profile;
    if (!mounted) return;
    setState(() {
      _myUsername = profile.username;
      _myDisplayName = profile.displayName;
      _myAvatarUrl = profile.avatarUrl;
      _myAvatarColor = profile.avatarColor ?? Colors.blue.toARGB32();
    });
  }

  Future<void> _loadCurrentUserProfile({bool forceRefresh = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final profile = await UserCacheRepository.instance.getUser(
      user.uid,
      forceRefresh: forceRefresh,
    );
    if (!mounted || profile == null) return;
    _applyCurrentUserProfile(profile);
  }

  void _listenToCurrentUserProfile() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _profileSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen(
          (doc) {
            if (!mounted || !doc.exists) return;
            final profile = UserProfile.fromFirestore(doc);
            UserCacheRepository.instance.putUser(profile);
            _applyCurrentUserProfile(profile);
          },
          onError: (e) {
            debugPrint("Error listening to current user profile: $e");
          },
        );
  }

  void _listenToFriends() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _friendsSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('friends')
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      final updatedFriendUids = snap.docs.map((doc) => doc.id).toSet();
      late final Set<String> removedUids;
      setState(() {
        removedUids = reconcileSuggestedSquadState(
          previousFriendUids: _myFriendUids,
          updatedFriendUids: updatedFriendUids,
          suggestedAddedUids: _suggestedAddedUids,
          suggestedUsers: _suggestedUsers,
        );
        _myFriendUids = updatedFriendUids;
      });

      if (removedUids.isNotEmpty) {
        _loadSuggestedContacts();
      }
    });
  }

  void _handleFriendRemoved(String uid) {
    setState(() {
      _removedFriendUids.add(uid);
      _suggestedAddedUids.remove(uid);
    });
  }

  Future<void> _loadSuggestedContacts() async {
    if (kIsWeb) return;
    if (_isLoadingSuggestions) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final cache = ContactResolver.instance.cache;
    if (cache.isEmpty) return;

    _isLoadingSuggestions = true;
    try {
      final List<String> allPhones = cache.keys.toList();
      final List<Map<String, dynamic>> matches = [];

      final callable = FirebaseFunctions.instance.httpsCallable(
        'matchContactPhones',
      );
      final result = await callable.call(<String, dynamic>{
        'phoneNumbers': allPhones,
        'excludeUids': _myFriendUids.toList(),
        'limit': 15,
      });

      final rawMatches = result.data is Map
          ? ((result.data as Map)['matches'] as List? ?? const [])
          : const [];

      for (final raw in rawMatches) {
        if (raw is! Map) continue;
        final data = Map<String, dynamic>.from(raw);
        final uid = data['uid'] as String?;
        final phone = data['phoneNumber'] as String?;
        if (uid == null || uid == user.uid || _myFriendUids.contains(uid)) {
          continue;
        }
        if (phone != null && cache.containsKey(phone)) {
          data['contactName'] = cache[phone];
        }
        matches.add(data);
      }

      if (!mounted) return;
      setState(() {
        _suggestedUsers = matches;
        for (final match in matches) {
          final uid = match['uid'] as String?;
          if (uid != null && !_addingSuggestedUids.contains(uid)) {
            _suggestedAddedUids.remove(uid);
          }
        }
      });
    } catch (e) {
      debugPrint("Error loading suggested contacts: $e");
    } finally {
      _isLoadingSuggestions = false;
    }
  }

  void _openQrDuo({bool initialScanTab = false}) {
    if (!initialScanTab && _myUsername.isEmpty) {
      unawaited(_reloadProfileAndOpenQrDuo());
      return;
    }
    _showQrDuoSheet(initialScanTab: initialScanTab);
  }

  Future<void> _reloadProfileAndOpenQrDuo() async {
    await _loadCurrentUserProfile(forceRefresh: true);
    if (!mounted) return;
    _showQrDuoSheet(initialScanTab: false);
  }

  void _showQrDuoSheet({required bool initialScanTab}) {
    QrDuoSheet.show(
      context,
      username: _myUsername,
      displayName: _myDisplayName,
      avatarUrl: _myAvatarUrl,
      avatarColor: _myAvatarColor,
      initialScanTab: initialScanTab,
      profileListenable: _myProfileNotifier,
      onScanned: (scannedUsername) {
        _addFriend(overrideUsername: scannedUsername, isFromQrCode: true);
      },
    );
  }

  void _shareInviteLink() {
    if (_myUsername.trim().isEmpty) {
      AppToast.info("Loading your profile handle...");
      return;
    }
    final link = "https://tfti-app.web.app/add/@$_myUsername";
    Clipboard.setData(ClipboardData(text: link));
    HapticFeedback.lightImpact();

    AppToast.success(
      "Invite link copied to clipboard!",
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _importContacts() async {
    if (kIsWeb) {
      AppToast.info("Contact import is only available on mobile devices.");
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final contacts = await ContactHelper.getContacts();
      if (contacts == null) {
        if (!mounted) return;
        Navigator.pop(context);
        AppToast.warning("Permission denied for contacts.");
        return;
      }

      final myUid = FirebaseAuth.instance.currentUser!.uid;
      final myFriendUids = await FriendService.getFriendUids(myUid);

      List<String> allPhones = [];
      Map<String, Contact> phoneToContact = {};

      for (var c in contacts) {
        for (var p in c.phones) {
          final raw = p.number;
          final norm = ContactHelper.normalizePhone(raw);
          if (norm != null && !allPhones.contains(norm)) {
            allPhones.add(norm);
            phoneToContact[norm] = c;
          }
        }
      }

      List<Map<String, dynamic>> onTfti = [];
      List<Contact> notOnTfti = [];
      Set<String> allTftiPhones = {};

      if (allPhones.isNotEmpty) {
        final callable = FirebaseFunctions.instance.httpsCallable(
          'matchContactPhones',
        );
        final result = await callable.call(<String, dynamic>{
          'phoneNumbers': allPhones,
          'excludeUids': myFriendUids.toList(),
          'limit': 500,
        });

        if (result.data is Map) {
          final map = result.data as Map;
          final rawMatchedPhones = map['matchedPhones'] as List? ?? const [];
          for (final p in rawMatchedPhones) {
            if (p is String && p.isNotEmpty) {
              allTftiPhones.add(p);
            }
          }

          final rawMatches = map['matches'] as List? ?? const [];
          for (final raw in rawMatches) {
            if (raw is! Map) continue;
            final data = Map<String, dynamic>.from(raw);
            final uid = data['uid'] as String?;
            final phone = data['phoneNumber'] as String?;
            if (uid == null || uid == myUid || myFriendUids.contains(uid)) {
              continue;
            }
            if (phone != null && phone.isNotEmpty) {
              allTftiPhones.add(phone);
              final contact = phoneToContact[phone];
              final contactDisplayName = contact?.displayName?.trim();
              if (contactDisplayName != null &&
                  contactDisplayName.isNotEmpty) {
                data['contactName'] = contactDisplayName;
              }
            }
            onTfti.add(data);
          }
        }
      }

      final Set<String> seenNotOnTftiKeys = {};
      for (var phone in allPhones) {
        if (!allTftiPhones.contains(phone)) {
          final contact = phoneToContact[phone]!;
          final dedupKey = contact.id != null && contact.id!.isNotEmpty
              ? contact.id!
              : '${contact.displayName ?? ''}|$phone';
          if (seenNotOnTftiKeys.add(dedupKey)) {
            notOnTfti.add(contact);
          }
        }
      }

      onTfti.sort(
        (a, b) {
          final nameA =
              (a['contactName'] ?? a['displayName'] ?? '').toString().toLowerCase();
          final nameB =
              (b['contactName'] ?? b['displayName'] ?? '').toString().toLowerCase();
          return nameA.compareTo(nameB);
        },
      );
      notOnTfti.sort(
        (a, b) => (a.displayName ?? '')
            .toLowerCase()
            .compareTo((b.displayName ?? '').toLowerCase()),
      );

      if (!mounted) return;
      Navigator.pop(context);

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) => ContactImportSheet(
          onTfti: onTfti,
          notOnTfti: notOnTfti,
          myUid: myUid,
          onInviteSms: _inviteViaSms,
          onFriendAdded: (uid) {
            setState(() {
              _removedFriendUids.remove(uid);
              _suggestedAddedUids.remove(uid);
            });
            _loadSuggestedContacts();
          },
        ),
      );

      _loadSuggestedContacts();
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
      }
      debugPrint("Error fetching contacts: $e");
      AppToast.error("Could not load contacts. Please try again.");
    }
  }

  Future<bool> _inviteViaSms(String phone) async {
    const String kAppUrl = "https://tfti-app.web.app";
    final String message =
        "Hey! Join me on tfti.app so I can invite you to events! Check it out: $kAppUrl";
    final Uri smsLaunchUri = Uri.parse(
      'sms:$phone?body=${Uri.encodeComponent(message)}',
    );
    try {
      final launched = await launchUrl(smsLaunchUri);
      if (!launched && mounted) {
        AppToast.error("Could not launch SMS app.");
      }
      return launched;
    } catch (e) {
      AppToast.error("Could not launch SMS.");
      return false;
    }
  }

  void _openAssignTeamsForFriend({
    required String friendUid,
    required String friendName,
    String? avatarUrl,
    int? avatarColorValue,
  }) {
    if (!mounted) return;
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) return;

    AssignTeamsSheet.show(
      context,
      myUid: myUid,
      friendUid: friendUid,
      friendName: friendName,
      friendAvatarUrl: avatarUrl,
      friendAvatarColor: avatarColorValue != null
          ? Color(avatarColorValue)
          : Colors.blue.shade100,
    );
  }

  Future<void> _addFriend({
    required String overrideUsername,
    bool isFromQrCode = false,
  }) async {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    String input = overrideUsername.trim().toLowerCase();
    if (input.startsWith('@')) {
      input = input.substring(1);
    }
    if (input.isEmpty) return;

    final targetUid = await FriendService.findUidByUsername(input);
    if (!mounted) return;
    if (targetUid == null) {
      AppToast.error("Username @$input not found.");
      return;
    }

    if (targetUid == myUid) {
      AppToast.warning("You can't add yourself!");
      return;
    }

    final myFriends = await FriendService.getFriendUids(myUid);
    if (myFriends.contains(targetUid)) {
      AppToast.info("@$input is already in your squad!");
      return;
    }

    if (isFromQrCode) {
      // In-person QR fast-path directly adds friend
      final targetUser = await UserCacheRepository.instance.getUser(targetUid);
      if (!mounted) return;
      final targetPhone = targetUser?.phoneNumber ?? '';

      await FriendService.addFriend(
        myUid: myUid,
        friendUid: targetUid,
        phoneNumber: targetPhone,
      );

      if (!mounted) return;
      setState(() {
        _removedFriendUids.remove(targetUid);
      });
      final resolvedQrName =
          ContactResolver.instance.resolveMiniProfileName(
            targetPhone,
            fallbackName: targetUser?.displayName ?? '@$input',
          ) ??
          ((targetUser?.displayName.isNotEmpty ?? false)
              ? targetUser!.displayName
              : '@$input');
      AppToast.success(
        "Added @$input to the squad!",
        duration: const Duration(seconds: 5),
        actionLabel: "Add to Teams",
        onAction: () => _openAssignTeamsForFriend(
          friendUid: targetUid,
          friendName: resolvedQrName,
          avatarUrl: targetUser?.avatarUrl,
          avatarColorValue: targetUser?.avatarColor,
        ),
      );
    } else {
      await FriendService.sendSquadRequest(
        fromUid: myUid,
        toUid: targetUid,
        source: 'username',
      );

      if (!mounted) return;
      AppToast.success("Squad request sent to @$input!");
    }
  }

  Future<void> _sendSquadRequest(String targetUid, String username) async {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    await FriendService.sendSquadRequest(
      fromUid: myUid,
      toUid: targetUid,
      source: 'search',
    );
    AppToast.success("Squad request sent to @$username!");
  }

  Future<void> _handleSuggestedSquadUp(Map<String, dynamic> user) async {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final targetUid = user['uid'] as String;
    final username = user['username'] as String? ?? '';
    final phone = user['phoneNumber'] as String?;
    final contactName = user['contactName'] as String?;
    final displayName = user['displayName'] as String? ?? '';

    setState(() {
      _addingSuggestedUids.add(targetUid);
      _suggestedAddedUids.add(targetUid);
      _removedFriendUids.remove(targetUid);
    });

    try {
      // If the user already sent an incoming squad request, accept it to clean it up
      final hasIncoming = await FriendService.hasPendingRequest(
        fromUid: targetUid,
        toUid: myUid,
      );
      if (hasIncoming) {
        await FriendService.acceptSquadRequest(
          myUid: myUid,
          requesterUid: targetUid,
        );
      } else {
        await FriendService.addFriend(
          myUid: myUid,
          friendUid: targetUid,
          phoneNumber: phone,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _suggestedAddedUids.remove(targetUid);
        });
      }
      AppToast.error("Could not add friend. Please try again.");
      return;
    } finally {
      _addingSuggestedUids.remove(targetUid);
    }

    final resolvedName = (contactName != null && contactName.isNotEmpty)
        ? contactName
        : (displayName.isNotEmpty
            ? displayName
            : (username.isNotEmpty ? '@$username' : 'friend'));

    AppToast.success(
      "Added $resolvedName to the squad!",
      duration: const Duration(seconds: 5),
      actionLabel: "Add to Teams",
      onAction: () => _openAssignTeamsForFriend(
        friendUid: targetUid,
        friendName: resolvedName,
        avatarUrl: user['avatarUrl'] as String?,
        avatarColorValue: user['avatarColor'] is int
            ? user['avatarColor'] as int
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final myUid = user.uid;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isLandscape = context.isWideScreen;
    final hasContactsPermission =
        !kIsWeb && ContactResolver.instance.hasWarmedUp && ContactResolver.instance.cache.isNotEmpty;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: isLandscape
          ? Row(
              children: [
                Expanded(
                  flex: 40,
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    body: CustomScrollView(
                      slivers: [
                        SliverAppBar(
                          pinned: true,
                          toolbarHeight: 56,
                          primary: true,
                          backgroundColor: isDark
                              ? Colors.black.withValues(alpha: 0.6)
                              : Colors.white.withValues(alpha: 0.7),
                          automaticallyImplyLeading: false,
                          flexibleSpace: ClipRect(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: 15.0,
                                sigmaY: 15.0,
                              ),
                              child: SafeArea(
                                bottom: false,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      "The Squad",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: AddFriendSection(
                            isDark: isDark,
                            primaryColor: primaryColor,
                            isLandscape: true,
                            myUid: myUid,
                            myFriendUids: _myFriendUids,
                            onOpenQrDuo: _openQrDuo,
                            onShareLink: _shareInviteLink,
                            onImportContacts: _importContacts,
                            onSendSquadRequest: _sendSquadRequest,
                            onInvitePhone: _inviteViaSms,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SuggestedSquadRail(
                            isDark: isDark,
                            primaryColor: primaryColor,
                            isLandscape: true,
                            suggestions: _suggestedUsers,
                            hasContactsPermission: hasContactsPermission,
                            addedUids: _suggestedAddedUids,
                            onRequestContacts: _importContacts,
                            onSquadUp: _handleSuggestedSquadUp,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: _buildSquadRequestsStream(myUid),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                ),
                Expanded(
                  flex: 60,
                  child: FriendListFeed(
                    myUid: myUid,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    sortByScore: _sortByScore,
                    removedFriendUids: _removedFriendUids,
                    headerSlivers: const [
                      SharedSliverAppBar(
                        title: "Squad List",
                        collapsedTitle: "Squad List",
                        expandedHeight: 56.0,
                        hasBackButton: false,
                      ),
                    ],
                    onToggleSort: () {
                      HapticFeedback.lightImpact();
                      setState(() => _sortByScore = !_sortByScore);
                    },
                    onFriendRemoved: _handleFriendRemoved,
                  ),
                ),
              ],
            )
          : FriendListFeed(
              myUid: myUid,
              isDark: isDark,
              primaryColor: primaryColor,
              sortByScore: _sortByScore,
              removedFriendUids: _removedFriendUids,
              headerSlivers: [
                SharedSliverAppBar(
                  title: "The Squad",
                  collapsedTitle: "The Squad",
                  expandedHeight: 140.0,
                  hasBackButton: false,
                ),
                SliverToBoxAdapter(
                  child: AddFriendSection(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    useGradient: false,
                    isLandscape: false,
                    myUid: myUid,
                    myFriendUids: _myFriendUids,
                    onOpenQrDuo: _openQrDuo,
                    onShareLink: _shareInviteLink,
                    onImportContacts: _importContacts,
                    onSendSquadRequest: _sendSquadRequest,
                    onInvitePhone: _inviteViaSms,
                  ),
                ),
                SliverToBoxAdapter(
                  child: SuggestedSquadRail(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    isLandscape: false,
                    suggestions: _suggestedUsers,
                    hasContactsPermission: hasContactsPermission,
                    addedUids: _suggestedAddedUids,
                    onRequestContacts: _importContacts,
                    onSquadUp: _handleSuggestedSquadUp,
                  ),
                ),
                SliverToBoxAdapter(child: _buildSquadRequestsStream(myUid)),
              ],
              onToggleSort: () {
                HapticFeedback.lightImpact();
                setState(() => _sortByScore = !_sortByScore);
              },
              onFriendRemoved: _handleFriendRemoved,
            ),
    );
  }

  Widget _buildSquadRequestsStream(String myUid) {
    if (_incomingRequestsStream == null || _incomingRequestsUid != myUid) {
      _incomingRequestsUid = myUid;
      _incomingRequestsStream = FriendService.incomingRequestsStream(myUid);
    }
    return StreamBuilder<List<SquadRequest>>(
      stream: _incomingRequestsStream,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          return const SizedBox.shrink();
        }
        return SquadRequestsSection(
          requests: requests,
          onSquadUp: (req) async {
            try {
              await FriendService.acceptSquadRequest(
                myUid: myUid,
                requesterUid: req.fromUid,
              );
              if (mounted) {
                setState(() {
                  _removedFriendUids.remove(req.fromUid);
                });
              }
              final reqName = req.displayName.isNotEmpty
                  ? req.displayName
                  : '@${req.username}';
              AppToast.success(
                "Squadded up with $reqName!",
                duration: const Duration(seconds: 5),
                actionLabel: "Add to Teams",
                onAction: () => _openAssignTeamsForFriend(
                  friendUid: req.fromUid,
                  friendName: reqName,
                  avatarUrl: req.avatarUrl,
                  avatarColorValue: req.avatarColor,
                ),
              );
            } catch (e) {
              AppToast.error("Could not accept squad request.");
            }
          },
          onPass: (req) async {
            try {
              await FriendService.passSquadRequest(
                myUid: myUid,
                requesterUid: req.fromUid,
              );
              AppToast.info("Passed on squad request.");
            } catch (e) {
              AppToast.error("Could not dismiss squad request.");
            }
          },
          onBlock: (req) async {
            try {
              await FriendService.blockSquadRequest(
                myUid: myUid,
                requesterUid: req.fromUid,
              );
              AppToast.info("Blocked user.");
            } catch (e) {
              AppToast.error("Could not block user.");
            }
          },
        );
      },
    );
  }
}

/// Reconciles local Suggested Squad state when the user's friends set updates,
/// clearing any stale optimistic "Added" flags and filtering confirmed friends.
/// Returns the set of friend UIDs that were removed since [previousFriendUids].
@visibleForTesting
Set<String> reconcileSuggestedSquadState({
  required Set<String> previousFriendUids,
  required Set<String> updatedFriendUids,
  required Set<String> suggestedAddedUids,
  required List<Map<String, dynamic>> suggestedUsers,
}) {
  final removedUids = previousFriendUids.difference(updatedFriendUids);
  if (removedUids.isNotEmpty) {
    suggestedAddedUids.removeAll(removedUids);
  }
  suggestedAddedUids.removeWhere(updatedFriendUids.contains);
  if (suggestedUsers.isNotEmpty) {
    suggestedUsers.removeWhere((u) => updatedFriendUids.contains(u['uid']));
  }
  return removedUids;
}
