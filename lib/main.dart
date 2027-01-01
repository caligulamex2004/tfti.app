import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/login_page.dart';
import 'pages/chat_page.dart';
import 'pages/hangout_details_page.dart';
import 'pages/hangout_editor_page.dart';
import 'pages/vibe_check_editor_page.dart';
import 'pages/squad_page.dart';
import 'pages/teams_page.dart';
import 'pages/account_page.dart';
import 'firebase_options.dart';
import 'utils/auth_service.dart';
import 'utils/feed_preferences.dart';
import 'utils/theme_provider.dart';
import 'theme/app_theme_personality.dart';
import 'services/user_cache_repository.dart';
import 'services/contact_resolver.dart';
import 'services/web_update_service.dart';
import 'services/notification_service.dart';
import 'services/badge_service.dart';
import 'services/app_shortcut_service.dart';
import 'services/pwa_install_service.dart';
import 'components/shared/web_update_banner.dart';
import 'components/shared/in_app_notification_toast.dart';
import 'pages/onboarding_tutorial.dart';
import 'pages/home_feed.dart';
import 'utils/responsive_layout.dart';

final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<
      NavigatorState
    >(); // Global navigator key for showing dialogs/snackbars from anywhere

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint("🚀 STARTING APP...");
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint("✅ Firebase Initialized");
  } catch (e) {
    debugPrint("❌ Firebase already initialized: $e");
  }

  try {
    if (!kIsWeb) {
      const appleApiKey = String.fromEnvironment('REVENUECAT_APPLE_API_KEY');
      const googleApiKey = String.fromEnvironment('REVENUECAT_GOOGLE_API_KEY');
      if (Platform.isIOS && appleApiKey.isNotEmpty) {
        await Purchases.configure(PurchasesConfiguration(appleApiKey));
      } else if (Platform.isAndroid && googleApiKey.isNotEmpty) {
        await Purchases.configure(PurchasesConfiguration(googleApiKey));
      }
    }
  } catch (e) {
    debugPrint("RevenueCat Init Error (ignore if no API keys yet): $e");
  }

  // Asynchronously warm up the contact resolver cache if permission was granted
  unawaited(ContactResolver.instance.warmUpIfPermitted());

  // Load persisted default feed view before rendering so Home opens with zero flicker
  await feedPreferences.load();

  // Scenario 1: The app is completely closed / terminated
  FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
    if (message != null && message.data.isNotEmpty) {
      handleNotificationRouting(message.data);
    }
  });

  // Scenario 2: The app is running in the background
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    if (message.data.isNotEmpty) {
      handleNotificationRouting(message.data);
    }
  });

  // Initialize notification service listeners
  await NotificationService.instance.init();
  unawaited(
    NotificationService.instance.registerNotificationTapHandler(
      handleNotificationRouting,
    ),
  );

  // Initialize home-screen / Dock / PWA app icon shortcuts
  await AppShortcutService.instance.init();

  // Handle Web Push launch routing via URL query parameters
  if (kIsWeb) {
    final params = Uri.base.queryParameters;
    if (params.containsKey('eventId')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        handleNotificationRouting(params);
      });
    }
    unawaited(PwaInstallService.instance.init());
  }

  // Start background update checker for Web/PWA clients
  WebUpdateService.instance.start();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeProvider,
      builder: (context, child) {
        return MaterialApp(
          navigatorKey: navigatorKey, // Attach global navigator key
          title: 'thanks for the invite',
          theme: themeProvider.themeData,
          debugShowCheckedModeBanner: false,
          builder: (context, widget) {
            // Bridge legacy flutter/material.dart third-party widgets (e.g.
            // intl_phone_field, emoji_picker_flutter, any_link_preview).
            // ignore: deprecated_member_use
            return MaterialUiCompatibilityBridge(
              child: InAppNotificationToastWrapper(
                onNotificationTap: (data) => handleNotificationRouting(data),
                child: WebUpdateBannerWrapper(
                  child: AppMaxWidthContainer(
                    child: widget ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
          home: const AuthWrapper(),
        );
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        return ValueListenableBuilder<bool>(
          valueListenable: AuthService.isProvisioningProfile,
          builder: (context, isProvisioning, _) {
            if (isProvisioning) {
              return const LoginPage();
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                body: const Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasData) {
              return const MainShell();
            }
            return const LoginPage();
          },
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _showTutorial = false;

  // Ghost Badge Fix: Keep track of REAL pending invites
  bool _hasRealPending = false;
  int _pendingInvitesSeq = 0;
  StreamSubscription? _pendingInvitesSub;

  final GlobalKey _contentKey = GlobalKey();

  final List<Widget> _pages = [
    const HomePage(),
    const TeamsPage(),
    const SquadPage(),
    const AccountPage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BadgeService.instance.addListener(_onBadgeServiceChanged);
    AppShortcutService.instance.pendingAction.addListener(_onShortcutPending);
    _clearAppBadge();
    _silentProfileRefresh();
    _checkTutorialStatus();
    _listenToPendingInvites(); // Initialize the smart badge listener
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumePendingShortcut();
      _consumePendingNotificationRoute();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BadgeService.instance.removeListener(_onBadgeServiceChanged);
    AppShortcutService.instance.pendingAction.removeListener(
      _onShortcutPending,
    );
    _pendingInvitesSub?.cancel(); // Clean up the listener
    super.dispose();
  }

  void _onShortcutPending() {
    if (!mounted) return;
    _consumePendingShortcut();
  }

  void _consumePendingShortcut() {
    final action = AppShortcutService.instance.consumePendingAction();
    if (action == null || !mounted) return;

    Navigator.of(context).popUntil((route) => route.isFirst);

    switch (action) {
      case AppShortcutAction.planHangout:
        setState(() => _selectedIndex = 0);
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const HangoutEditorPage()),
        );
        break;
      case AppShortcutAction.vibeCheck:
        setState(() => _selectedIndex = 0);
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const VibeCheckEditorPage()),
        );
        break;
      case AppShortcutAction.scanQr:
        setState(() => _selectedIndex = 2);
        AppShortcutService.instance.requestOpenQrScanner();
        break;
      case AppShortcutAction.squad:
        setState(() => _selectedIndex = 2);
        break;
    }
  }

  void _onBadgeServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clearAppBadge();
      unawaited(ContactResolver.instance.warmUpIfPermitted());
    }
  }

  void _consumePendingNotificationRoute() {
    final pending = _pendingNotificationRoute;
    if (pending == null) return;
    _pendingNotificationRoute = null;
    unawaited(handleNotificationRouting(pending));
  }

  // --- SMART BADGE LISTENER ---
  // This replaces the old StreamBuilder. It fetches pending invites and cross-references
  // them against the actual event time to ensure they aren't "Ghost Badges".
  void _listenToPendingInvites() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _pendingInvitesSub = FirebaseFirestore.instance
        .collectionGroup('invitations')
        .where('uid', isEqualTo: user.uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen(
          (snap) async {
            final int seq = ++_pendingInvitesSeq;
            final now = DateTime.now();

            final eventIds = snap.docs
                .where((doc) => doc.data()['isHidden'] != true)
                .map((doc) => doc.reference.parent.parent?.id)
                .whereType<String>()
                .toSet();

            if (eventIds.isEmpty) {
              if (mounted && seq == _pendingInvitesSeq) {
                setState(() => _hasRealPending = false);
              }
              return;
            }

            final eventsMap = await UserCacheRepository.instance.getEvents(
              eventIds,
            );
            if (!mounted || seq != _pendingInvitesSeq) return;

            bool foundRealPending = false;
            for (final eventId in eventIds) {
              final event = eventsMap[eventId];
              if (event == null) continue;

              final bool isPast = event.isCurrentlyPast(now);
              final bool isPastDeadline = now.isAfter(event.rsvpDeadlineTime);
              final bool isActuallyDeclined =
                  isPastDeadline && !event.isVibeCheck;

              if (!isPast && !isActuallyDeclined) {
                foundRealPending = true;
                break;
              }
            }

            if (mounted && seq == _pendingInvitesSeq) {
              setState(() {
                _hasRealPending = foundRealPending;
              });
            }
          },
          onError: (Object error) {
            debugPrint('Pending invites listener error: $error');
          },
        );
  }

  Future<void> _clearAppBadge() async {
    try {
      await BadgeService.instance.clearBadge();
    } catch (e) {
      debugPrint("App Badger Error: $e");
    }
  }

  Future<void> _checkTutorialStatus() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final hasSeen = prefs.getBool('has_seen_tutorial') ?? false;
    if (!hasSeen) {
      setState(() {
        _showTutorial = true;
      });
    }
  }

  Future<void> _silentProfileRefresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Sync FCM device token with multi-device array and VAPID key support
      await NotificationService.instance.syncDeviceToken();

      // Self-heal: If Firestore doc lost its displayName, restore from Auth profile
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (userDoc.exists) {
          final data = userDoc.data();
          final currentDocName =
              (data?['displayName'] as String?)?.trim() ?? '';
          final authName = (user.displayName ?? '').trim();
          if (currentDocName.isEmpty && authName.isNotEmpty) {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .set({'displayName': authName}, SetOptions(merge: true));
            UserCacheRepository.instance.invalidateUser(user.uid);
            debugPrint(
              '✨ Healed empty Firestore displayName from Auth profile: $authName',
            );
          }
        }
      } catch (healErr) {
        debugPrint('Profile self-healing check error: $healErr');
      }
    } catch (e) {
      debugPrint('FCM Token sync error: $e');
    }
  }

  void _onNavTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isWide = context.isWideScreen;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final personality = AppThemePersonality.of(context);
    final icons = personality.icons;

    // Use new smart variable to show the badge
    final showBadge =
        (_hasRealPending || BadgeService.instance.badgeCount > 0) &&
            _selectedIndex != 0;

    return Stack(
      children: [
        Scaffold(
          body: isWide
              ? Row(
                  children: [
                    SafeArea(
                      right: false,
                      child: NavigationRail(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: _onNavTapped,
                        backgroundColor: Theme.of(context).cardColor,
                        selectedIconTheme: IconThemeData(
                          color: isDark
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                        ),
                        unselectedIconTheme: IconThemeData(
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                        selectedLabelTextStyle: TextStyle(
                          color: isDark
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelTextStyle: TextStyle(
                          color: isDark ? Colors.white60 : Colors.black87,
                        ),
                        labelType: NavigationRailLabelType.all,
                        useIndicator: true,
                        indicatorShape: personality.navIndicatorShape,
                        indicatorColor: isDark
                            ? Color.lerp(
                                Theme.of(context).colorScheme.primary,
                                Colors.white,
                                0.15,
                              )!.withValues(alpha: 0.35)
                            : Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.2),
                        destinations: [
                          NavigationRailDestination(
                            icon: Badge(
                              isLabelVisible: showBadge,
                              backgroundColor:
                                  Theme.of(context).colorScheme.secondary,
                              smallSize: 8,
                              child: Icon(icons.home),
                            ),
                            selectedIcon: Badge(
                              isLabelVisible: showBadge,
                              backgroundColor:
                                  Theme.of(context).colorScheme.secondary,
                              smallSize: 8,
                              child: Icon(icons.homeSelected),
                            ),
                            label: const Text("Home"),
                          ),
                          NavigationRailDestination(
                            icon: Icon(icons.teams),
                            selectedIcon: Icon(icons.teamsSelected),
                            label: const Text("Teams"),
                          ),
                          NavigationRailDestination(
                            icon: Icon(icons.squad),
                            selectedIcon: Icon(icons.squadSelected),
                            label: const Text("Squad"),
                          ),
                          NavigationRailDestination(
                            icon: Icon(icons.account),
                            selectedIcon: Icon(icons.accountSelected),
                            label: const Text("Account"),
                          ),
                        ],
                      ),
                    ),
                    VerticalDivider(
                      thickness: 1,
                      width: 1,
                      color: isDark
                          ? Colors.grey.shade800
                          : Colors.grey.shade300,
                    ),
                    Expanded(
                      child: IndexedStack(
                        key: _contentKey,
                        index: _selectedIndex,
                        children: _pages,
                      ),
                    ),
                  ],
                )
              : IndexedStack(
                  key: _contentKey,
                  index: _selectedIndex,
                  children: _pages,
                ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _onNavTapped,
                  destinations: [
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: showBadge,
                        backgroundColor:
                            Theme.of(context).colorScheme.secondary,
                        smallSize: 8,
                        child: Icon(icons.home),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: showBadge,
                        backgroundColor:
                            Theme.of(context).colorScheme.secondary,
                        smallSize: 8,
                        child: Icon(icons.homeSelected),
                      ),
                      label: "Home",
                    ),
                    NavigationDestination(
                      icon: Icon(icons.teams),
                      selectedIcon: Icon(icons.teamsSelected),
                      label: "Teams",
                    ),
                    NavigationDestination(
                      icon: Icon(icons.squad),
                      selectedIcon: Icon(icons.squadSelected),
                      label: "Squad",
                    ),
                    NavigationDestination(
                      icon: Icon(icons.account),
                      selectedIcon: Icon(icons.accountSelected),
                      label: "Account",
                    ),
                  ],
                ),
        ),
        if (_showTutorial)
          Positioned.fill(
            child: OnboardingTutorial(
              onComplete: () {
                setState(() {
                  _showTutorial = false;
                });
              },
            ),
          ),
      ],
    );
  }
}

Map<String, dynamic>? _pendingNotificationRoute;

Future<void> handleNotificationRouting(Map<String, dynamic> data) async {
  await BadgeService.instance.clearBadge();
  final rawEventId = data['eventId'];
  final String? eventId = rawEventId is String && rawEventId.trim().isNotEmpty
      ? rawEventId.trim()
      : null;
  final type = data['type']?.toString();

  if (eventId == null) return;

  // Defer routing until a user is signed in so cold-start taps/URL params
  // don't hit PERMISSION_DENIED or push routes over LoginPage.
  if (FirebaseAuth.instance.currentUser == null) {
    _pendingNotificationRoute = Map<String, dynamic>.from(data);
    return;
  }

  try {
    final doc = await FirebaseFirestore.instance
        .collection('events')
        .doc(eventId)
        .get();

    if (!doc.exists) {
      debugPrint("Event no longer exists.");
      return;
    }

    final eventData = doc.data();
    if (eventData == null) return;
    final eventTitle = eventData['title']?.toString() ?? 'Event';

    // Only wait briefly on cold start while Navigator mounts; navigate immediately when warm.
    if (navigatorKey.currentState == null) {
      for (int i = 0; i < 10 && navigatorKey.currentState == null; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
    }

    final nav = navigatorKey.currentState;
    if (nav == null) return;

    if (type == 'chat' || type == 'chat_mention' || type == 'whisper') {
      nav.push(
        MaterialPageRoute(
          builder: (_) => ChatPage(eventId: eventId, eventTitle: eventTitle),
        ),
      );
    } else {
      nav.push(
        MaterialPageRoute(
          builder: (_) =>
              HangoutDetailsPage(eventId: eventId, eventData: eventData),
        ),
      );
    }
  } catch (e) {
    debugPrint("Failed to route from notification: $e");
  }
}
