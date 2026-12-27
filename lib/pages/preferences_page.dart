import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'saved_places_page.dart';
import '../components/feed/feed_filter_bar.dart';
import '../utils/feed_preferences.dart';
import '../utils/theme_provider.dart';
import '../utils/responsive_layout.dart';
import '../components/shared/shared_sliver_app_bar.dart';
import '../services/app_toast.dart';
import '../services/notification_service.dart';
import '../services/contact_resolver.dart';
import '../services/contact_service.dart';

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  @override
  void initState() {
    super.initState();
    ContactResolver.instance.loadFormatPreferences();
    feedPreferences.load();
  }
  // Theme metadata for the new visual selector
  final List<Map<String, dynamic>> _themeOptions = [
    // --- 8 LIGHT THEMES ---
    {
      'name': 'Daylight',
      'theme': AppTheme.original,
      'color': Colors.blue,
      'isDark': false,
    },
    {
      'name': 'Royal',
      'theme': AppTheme.royalPurple,
      'color': const Color(0xFF2E1065),
      'isDark': false,
    },
    {
      'name': 'Lip Gloss',
      'theme': AppTheme.lipGloss,
      'color': const Color(0xFFFF9A9E),
      'isDark': false,
    },
    {
      'name': 'Jade Edge',
      'theme': AppTheme.jadeEdge,
      'color': const Color(0xFF1C8D6C),
      'isDark': false,
    },
    {
      'name': 'Lavender Haze',
      'theme': AppTheme.lavenderHaze,
      'color': const Color(0xFF7B61FF),
      'isDark': false,
    },
    {
      'name': 'Golden Hour',
      'theme': AppTheme.goldenHour,
      'color': const Color(0xFFFF7E5F),
      'isDark': false,
    },
    {
      'name': 'E Pluribus',
      'theme': AppTheme.ePluribus,
      'color': const Color(0xFF1E3A63),
      'isDark': false,
    },
    {
      'name': 'Lychee Lily',
      'theme': AppTheme.lycheeLily,
      'color': const Color(0xFFFF6584),
      'isDark': false,
    },

    // --- 8 DARK THEMES ---
    {
      'name': 'Vigilante',
      'theme': AppTheme.darkBlue,
      'color': Colors.blueAccent,
      'isDark': true,
    },
    {
      'name': 'Midnight Sky',
      'theme': AppTheme.dark,
      'color': const Color(0xFF7637F3),
      'isDark': true,
    },
    {
      'name': 'Electric Amber',
      'theme': AppTheme.electricAmber,
      'color': const Color(0xFFFF6D00),
      'isDark': true,
    },
    {
      'name': 'Knight Beyond',
      'theme': AppTheme.beyondDark,
      'color': const Color(0xFFEE0909),
      'isDark': true,
    },
    {
      'name': 'CyberPunk',
      'theme': AppTheme.cyberPunk,
      'color': const Color(0xFF00E5FF),
      'isDark': true,
    },
    {
      'name': 'Velvet Dust',
      'theme': AppTheme.velvetDust,
      'color': const Color(0xFFFF2A7A),
      'isDark': true,
    },
    {
      'name': 'El Grito',
      'theme': AppTheme.elGrito,
      'color': const Color(0xFF228358),
      'isDark': true,
    },
    {
      'name': 'Yellowjacket',
      'theme': AppTheme.yellowjacket,
      'color': const Color(0xFFEAB308),
      'isDark': true,
    },
  ];

  Future<void> _toggleNotification(String key, bool newValue) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'notificationSettings.$key': newValue});
      } catch (e) {
        AppToast.error("Error saving setting: $e");
      }
    }
  }

  // Modern Card Wrapper
  Widget _buildSettingsCard({
    required String title,
    required Widget child,
    required bool isDark,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
            ),
            child,
          ],
        ),
      ),
    );
  }

  // --- NEW: Automation Section (Calendar Auto-Export) ---
  Widget _buildAutomationSection(bool isDark, Color primaryColor, User? user) {
    return StreamBuilder<DocumentSnapshot>(
      stream: user != null
          ? FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .snapshots()
          : null,
      builder: (context, snapshot) {
        bool autoExportCalendar = false;

        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          // Safely extracts the setting; defaults to false if it doesn't exist yet
          autoExportCalendar = data['autoExportCalendar'] ?? false;
        }

        return _buildSettingsCard(
          title: "Automation",
          isDark: isDark,
          child: Column(
            children: [
              _buildModernSwitch(
                title: "Auto-Export to Calendar",
                subtitle: "Prompt to save when you RSVP 'LET'S GO'",
                icon: Icons.calendar_month,
                iconColor:
                    primaryColor, // Matches the user's current signature theme
                value: autoExportCalendar,
                onChanged: (val) async {
                  if (user != null) {
                    try {
                      // Uses SetOptions(merge: true) to safely add this field without deleting other profile data
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(user.uid)
                          .set({
                            'autoExportCalendar': val,
                          }, SetOptions(merge: true));
                    } catch (e) {
                      debugPrint("Error saving calendar setting: $e");
                    }
                  }
                },
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // Modernized Notifications Section
  Widget _buildNotificationsSection(
    bool isDark,
    Color primaryColor,
    User? user,
  ) {
    return StreamBuilder<DocumentSnapshot>(
      stream: user != null
          ? FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .snapshots()
          : null,
      builder: (context, snapshot) {
        bool notifyInvites = true;
        bool notifyUpdates = true;
        bool notifyRsvp = true;
        bool notifyChat = true;
        bool notifyMentions = true;
        bool notifyReminderHour = true;
        bool notifyReminderStart = true;
        bool notifyPoints = true;

        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          if (data.containsKey('notificationSettings')) {
            final settings = data['notificationSettings'] ?? {};
            notifyInvites = settings['invites'] ?? true;
            notifyUpdates = settings['updates'] ?? true;
            notifyRsvp = settings['rsvp'] ?? true;
            notifyChat = settings['chat'] ?? true;
            notifyMentions = settings['mentions'] ?? true;
            notifyReminderHour = settings['reminder_hour'] ?? true;
            notifyReminderStart = settings['reminder_start'] ?? true;
            notifyPoints = settings['points'] ?? true;
          }
        }

        return _buildSettingsCard(
          title: "Notifications",
          isDark: isDark,
          child: Column(
            children: [
              _buildWebNotificationStatusTile(isDark, primaryColor),
              _buildModernSwitch(
                title: "Event Invites",
                subtitle: "When you get invited",
                icon: Symbols.mail,
                iconColor: Colors.blue,
                value: notifyInvites,
                onChanged: (val) => _toggleNotification('invites', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "Event Updates",
                subtitle: "Time or location changes",
                icon: Icons.update,
                iconColor: Colors.orange,
                value: notifyUpdates,
                onChanged: (val) => _toggleNotification('updates', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "Crew RSVPs",
                subtitle: "When guests RSVP or change plans",
                icon: Icons.how_to_reg_rounded,
                iconColor: Colors.teal,
                value: notifyRsvp,
                onChanged: (val) => _toggleNotification('rsvp', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "1-Hour Reminder",
                subtitle: "Better get going! 🏃",
                icon: Icons.hourglass_bottom,
                iconColor: Colors.purple,
                value: notifyReminderHour,
                onChanged: (val) => _toggleNotification('reminder_hour', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "Event Start",
                subtitle: "Happening Now! 🔥",
                icon: Icons.local_fire_department_outlined,
                iconColor: Colors.red,
                value: notifyReminderStart,
                onChanged: (val) => _toggleNotification('reminder_start', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "Loot Drops",
                subtitle: "When you earn 🔥HP & 💧Mana",
                icon: Icons
                    .workspace_premium, // Fits the RPG gamification vibe perfectly
                iconColor: Colors.amber,
                value: notifyPoints,
                onChanged: (val) => _toggleNotification('points', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),
              _buildDivider(isDark),
              _buildModernSwitch(
                title: "Chat Messages",
                subtitle: "New messages in events",
                icon: Icons.chat_bubble_outline,
                iconColor: Colors.green,
                value: notifyChat,
                onChanged: (val) => _toggleNotification('chat', val),
                isDark: isDark,
                primaryColor: primaryColor,
              ),

              // Visually indented sub-category for @Mentions
              Padding(
                padding: const EdgeInsets.only(
                  left: 64.0,
                ), // Indents to match the text above
                child: SwitchListTile(
                  contentPadding: const EdgeInsets.only(right: 20),
                  activeThumbColor: primaryColor,
                  title: const Text(
                    "@Mentions in Chat",
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    "Notify me when someone tags me",
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                    ),
                  ),
                  value: notifyMentions,
                  onChanged: (val) => _toggleNotification(
                    'mentions',
                    val,
                  ), // Uses your existing clean helper
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWebNotificationStatusTile(bool isDark, Color primaryColor) {
    if (!kIsWeb) return const SizedBox.shrink();

    return FutureBuilder<AuthorizationStatus>(
      future: NotificationService.instance.getAuthorizationStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? AuthorizationStatus.notDetermined;
        final isEnabled =
            status == AuthorizationStatus.authorized ||
            status == AuthorizationStatus.provisional;
        final isDenied = status == AuthorizationStatus.denied;

        Widget trailing;
        String subtitle;
        Color iconColor;
        IconData icon;

        if (isEnabled) {
          icon = Icons.notifications_active_rounded;
          iconColor = Colors.green;
          subtitle = "Active — alerts will fire even when tab is closed";
          trailing = Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check, size: 14, color: Colors.green),
                SizedBox(width: 4),
                Text(
                  "Active",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          );
        } else if (isDenied) {
          icon = Icons.notifications_off_rounded;
          iconColor = Colors.red;
          subtitle = "Blocked. Please allow notifications in site settings.";
          trailing = Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              "Blocked",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          );
        } else {
          icon = Icons.notifications_outlined;
          iconColor = primaryColor;
          subtitle = "Receive desktop alerts when you are invited or messaged";
          trailing = ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              elevation: 0,
            ),
            onPressed: () async {
              final granted = await NotificationService.instance
                  .requestPermissionAndRegister();
              if (context.mounted) {
                setState(() {});
                if (!granted) {
                  AppToast.warning(
                    "Permission not granted or blocked by browser settings.",
                  );
                }
              }
            },
            child: const Text(
              "Enable",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          );
        }

        return Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 6,
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              title: const Text(
                "Browser Push Notifications",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              subtitle: Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
              ),
              trailing: trailing,
            ),
            _buildDivider(isDark),
          ],
        );
      },
    );
  }

  Widget _buildModernSwitch({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required bool value,
    required Function(bool) onChanged,
    required bool isDark,
    required Color primaryColor,
  }) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
        ),
      ),
      value: value,
      activeThumbColor: primaryColor,
      onChanged: onChanged,
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
      indent: 64,
    );
  }

  // Feed Settings Section (Default View)
  Widget _buildFeedSection(bool isDark) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeProvider, feedPreferences]),
      builder: (context, child) {
        final defaultFilter = feedPreferences.defaultFilter;

        return _buildSettingsCard(
          title: "Feed",
          isDark: isDark,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Default View",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Choose which view opens when you launch the app",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: FeedFilter.values
                      .map(
                        (filter) => _buildDefaultViewChip(
                          key: ValueKey('default_view_${filter.name}'),
                          filter: filter,
                          isSelected: defaultFilter == filter,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            feedPreferences.setDefaultFilter(filter);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDefaultViewChip({
    Key? key,
    required FeedFilter filter,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? themeProvider.pillBackgroundColor
                : themeProvider.chipUnselectedBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? themeProvider.pillBackgroundColor
                  : themeProvider.chipBorderColor,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Text(
            filter.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? themeProvider.pillTextColor
                  : themeProvider.chipUnselectedTextColor,
            ),
          ),
        ),
      ),
    );
  }

  // Modernized Theme & Display Name Selector
  Widget _buildAppearanceSection(bool isDark, Color primaryColor) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeProvider, ContactResolver.instance]),
      builder: (context, child) {
        final miniFormat = ContactResolver.instance.miniProfileFormat;
        final fullFormat = ContactResolver.instance.fullProfileFormat;

        return _buildSettingsCard(
          title: "Appearance",
          isDark: isDark,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Light Themes",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: _themeOptions
                      .where((t) => !t['isDark'])
                      .map((opt) => _buildThemeChip(opt, isDark, primaryColor))
                      .toList(),
                ),
                const SizedBox(height: 24),
                Text(
                  "Dark Themes",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: _themeOptions
                      .where((t) => t['isDark'])
                      .map((opt) => _buildThemeChip(opt, isDark, primaryColor))
                      .toList(),
                ),
                const SizedBox(height: 24),
                Divider(
                  height: 1,
                  color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                ),
                const SizedBox(height: 20),
                Text(
                  "Mini Profiles (Tiles & Mini Cards)",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Display name priority • Fallback: DisplayName | @username",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: DisplayNameFormat.values
                      .map(
                        (fmt) => _buildNameFormatChip(
                          key: ValueKey('mini_format_${fmt.name}'),
                          format: fmt,
                          isSelected: miniFormat == fmt,
                          onTap: () =>
                              ContactResolver.instance.setMiniProfileFormat(fmt),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 20),
                Divider(
                  height: 1,
                  color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                ),
                const SizedBox(height: 20),
                Text(
                  "Full Profiles (Bottom Sheet Profile)",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Display name priority • Fallback: DisplayName | @username",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: DisplayNameFormat.values
                      .map(
                        (fmt) => _buildNameFormatChip(
                          key: ValueKey('full_format_${fmt.name}'),
                          format: fmt,
                          isSelected: fullFormat == fmt,
                          onTap: () =>
                              ContactResolver.instance.setFullProfileFormat(fmt),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNameFormatChip({
    Key? key,
    required DisplayNameFormat format,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? themeProvider.pillBackgroundColor
                : themeProvider.chipUnselectedBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? themeProvider.pillBackgroundColor
                  : themeProvider.chipBorderColor,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Text(
            format.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? themeProvider.pillTextColor
                  : themeProvider.chipUnselectedTextColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeChip(
    Map<String, dynamic> opt,
    bool isDark,
    Color primaryColor,
  ) {
    final bool isSelected = themeProvider.currentTheme == opt['theme'];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => themeProvider.setTheme(opt['theme']),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? themeProvider.pillBackgroundColor
                : themeProvider.chipUnselectedBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? themeProvider.pillBackgroundColor
                  : themeProvider.chipBorderColor,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: opt['color'] as Color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? themeProvider.pillTextColor
                        : themeProvider.chipBorderColor,
                    width: isSelected ? 1.5 : 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                opt['name'],
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? themeProvider.pillTextColor
                      : themeProvider.chipUnselectedTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Location Settings Section
  Widget _buildLocationSection(bool isDark) {
    return _buildSettingsCard(
      title: "Saved Locations",
      isDark: isDark,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Symbols.star,
            fill: 1.0,
            color: Colors.amber,
            size: 20,
          ),
        ),
        title: const Text(
          "VIP Places",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          "Manage your saved hangout spots",
          style: TextStyle(fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right, size: 16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const SavedPlacesPage()),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final user = FirebaseAuth.instance.currentUser;
    final isLandscape = context.isWideScreen;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: isLandscape
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 50,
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
                          title: null,
                          actions: null,
                          flexibleSpace: ClipRect(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                              child: SafeArea(
                                bottom: false,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.arrow_back),
                                        onPressed: () => Navigator.pop(context),
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          "Preferences", 
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold, 
                                            fontSize: 18,
                                            color: isDark ? Colors.white : Colors.black87,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              children: [
                                _buildAutomationSection(
                                  isDark,
                                  primaryColor,
                                  user,
                                ),
                                const SizedBox(height: 24),
                                _buildNotificationsSection(isDark, primaryColor, user),
                              ],
                            ),
                          ),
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
                  flex: 50,
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    body: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24.0, 56.0, 24.0, 24.0),
                            child: Column(
                              children: [
                                _buildFeedSection(isDark),
                                const SizedBox(height: 24),
                                _buildAppearanceSection(isDark, primaryColor),
                                const SizedBox(height: 24),
                                _buildLocationSection(isDark),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : CustomScrollView(
              slivers: [
                const SharedSliverAppBar(
                  title: "Preferences",
                  collapsedTitle: "Preferences",
                  expandedHeight: 140.0,
                  hasBackButton: true,
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        _buildAutomationSection(isDark, primaryColor, user),
                        const SizedBox(height: 24),
                        _buildNotificationsSection(isDark, primaryColor, user),
                        const SizedBox(height: 24),
                        _buildFeedSection(isDark),
                        const SizedBox(height: 24),
                        _buildAppearanceSection(isDark, primaryColor),
                        const SizedBox(height: 24),
                        _buildLocationSection(isDark),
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
