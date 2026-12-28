import 'package:material_ui/material_ui.dart';

/// Geometric icon family paired with each theme personality.
enum AppThemeIconFamily {
  rounded,
  sharp,
  outlined,
}

/// Centralized semantic registry for shell & high-visibility chrome icons
/// (NavigationBar/Rail, FAB, AppBars, Card headers, Event status badges,
/// RSVP/Vibe actions, Chat, and Preferences).
@immutable
class AppThemeIcons {
  const AppThemeIcons._({
    required this.home,
    required this.homeSelected,
    required this.teams,
    required this.teamsSelected,
    required this.squad,
    required this.squadSelected,
    required this.account,
    required this.accountSelected,
    required this.add,
    required this.back,
    required this.close,
    required this.settings,
    required this.chevronRight,
    required this.arrowForward,
    required this.search,
    required this.notifications,
    required this.notificationsOff,
    required this.calendar,
    required this.location,
    required this.chat,
    required this.send,
    required this.hangoutVote,
    required this.going,
    required this.declined,
    required this.past,
    required this.happeningNow,
    required this.startingSoon,
    required this.important,
    required this.timer,
    required this.star,
    required this.qrCode,
    required this.palette,
    required this.edit,
    required this.delete,
    required this.share,
    required this.check,
    required this.camera,
    required this.phone,
    required this.trophy,
    required this.update,
    required this.rsvp,
    required this.hourglass,
    required this.mail,
  });

  final IconData home;
  final IconData homeSelected;
  final IconData teams;
  final IconData teamsSelected;
  final IconData squad;
  final IconData squadSelected;
  final IconData account;
  final IconData accountSelected;
  final IconData add;
  final IconData back;
  final IconData close;
  final IconData settings;
  final IconData chevronRight;
  final IconData arrowForward;
  final IconData search;
  final IconData notifications;
  final IconData notificationsOff;
  final IconData calendar;
  final IconData location;
  final IconData chat;
  final IconData send;
  final IconData hangoutVote;
  final IconData going;
  final IconData declined;
  final IconData past;
  final IconData happeningNow;
  final IconData startingSoon;
  final IconData important;
  final IconData timer;
  final IconData star;
  final IconData qrCode;
  final IconData palette;
  final IconData edit;
  final IconData delete;
  final IconData share;
  final IconData check;
  final IconData camera;
  final IconData phone;
  final IconData trophy;
  final IconData update;
  final IconData rsvp;
  final IconData hourglass;
  final IconData mail;

  static AppThemeIcons forFamily(AppThemeIconFamily family) => switch (family) {
    AppThemeIconFamily.rounded => rounded,
    AppThemeIconFamily.sharp => sharp,
    AppThemeIconFamily.outlined => outlined,
  };

  /// Friendly soft-corner icons for Daylight, Lip Gloss, Lychee Lily,
  /// Lavender Haze, and Golden Hour.
  static const AppThemeIcons rounded = AppThemeIcons._(
    home: Icons.cottage_outlined,
    homeSelected: Icons.cottage_rounded,
    teams: Icons.supervised_user_circle_outlined,
    teamsSelected: Icons.supervised_user_circle_rounded,
    squad: Icons.group_outlined,
    squadSelected: Icons.group_rounded,
    account: Icons.account_circle_outlined,
    accountSelected: Icons.account_circle_rounded,
    add: Icons.add_rounded,
    back: Icons.arrow_back_rounded,
    close: Icons.close_rounded,
    settings: Icons.settings_rounded,
    chevronRight: Icons.chevron_right_rounded,
    arrowForward: Icons.arrow_forward_rounded,
    search: Icons.search_rounded,
    notifications: Icons.notifications_active_rounded,
    notificationsOff: Icons.notifications_off_rounded,
    calendar: Icons.calendar_month_rounded,
    location: Icons.location_on_rounded,
    chat: Icons.chat_bubble_outline_rounded,
    send: Icons.send_rounded,
    hangoutVote: Icons.how_to_vote_rounded,
    going: Icons.check_circle_rounded,
    declined: Icons.cancel_rounded,
    past: Icons.history_rounded,
    happeningNow: Icons.whatshot_rounded,
    startingSoon: Icons.directions_run_rounded,
    important: Icons.priority_high_rounded,
    timer: Icons.timer_rounded,
    star: Icons.star_rounded,
    qrCode: Icons.qr_code_rounded,
    palette: Icons.palette_rounded,
    edit: Icons.edit_rounded,
    delete: Icons.delete_forever_rounded,
    share: Icons.share_rounded,
    check: Icons.check_rounded,
    camera: Icons.camera_alt_rounded,
    phone: Icons.phone_iphone_rounded,
    trophy: Icons.workspace_premium_rounded,
    update: Icons.update_rounded,
    rsvp: Icons.how_to_reg_rounded,
    hourglass: Icons.hourglass_bottom_rounded,
    mail: Icons.mail_rounded,
  );

  /// Chiseled angular icons for CyberPunk, Yellowjacket, Jade Edge,
  /// Electric Amber, Vigilante, and Knight Beyond.
  static const AppThemeIcons sharp = AppThemeIcons._(
    home: Icons.cottage_sharp,
    homeSelected: Icons.cottage_sharp,
    teams: Icons.supervised_user_circle_sharp,
    teamsSelected: Icons.supervised_user_circle_sharp,
    squad: Icons.group_sharp,
    squadSelected: Icons.group_sharp,
    account: Icons.account_circle_sharp,
    accountSelected: Icons.account_circle_sharp,
    add: Icons.add_sharp,
    back: Icons.arrow_back_sharp,
    close: Icons.close_sharp,
    settings: Icons.settings_sharp,
    chevronRight: Icons.chevron_right_sharp,
    arrowForward: Icons.arrow_forward_sharp,
    search: Icons.search_sharp,
    notifications: Icons.notifications_active_sharp,
    notificationsOff: Icons.notifications_off_sharp,
    calendar: Icons.calendar_month_sharp,
    location: Icons.location_on_sharp,
    chat: Icons.chat_bubble_outline_sharp,
    send: Icons.send_sharp,
    hangoutVote: Icons.how_to_vote_sharp,
    going: Icons.check_circle_sharp,
    declined: Icons.cancel_sharp,
    past: Icons.history_sharp,
    happeningNow: Icons.whatshot_sharp,
    startingSoon: Icons.directions_run_sharp,
    important: Icons.priority_high_sharp,
    timer: Icons.timer_sharp,
    star: Icons.star_sharp,
    qrCode: Icons.qr_code_sharp,
    palette: Icons.palette_sharp,
    edit: Icons.edit_sharp,
    delete: Icons.delete_forever_sharp,
    share: Icons.share_sharp,
    check: Icons.check_sharp,
    camera: Icons.camera_alt_sharp,
    phone: Icons.phone_iphone_sharp,
    trophy: Icons.workspace_premium_sharp,
    update: Icons.update_sharp,
    rsvp: Icons.how_to_reg_sharp,
    hourglass: Icons.hourglass_bottom_sharp,
    mail: Icons.mail_sharp,
  );

  /// Fine-stroke editorial icons for Royal, E Pluribus, El Grito,
  /// Velvet Dust, and Midnight Sky.
  static const AppThemeIcons outlined = AppThemeIcons._(
    home: Icons.cottage_outlined,
    homeSelected: Icons.cottage,
    teams: Icons.supervised_user_circle_outlined,
    teamsSelected: Icons.supervised_user_circle,
    squad: Icons.group_outlined,
    squadSelected: Icons.group,
    account: Icons.account_circle_outlined,
    accountSelected: Icons.account_circle,
    add: Icons.add,
    back: Icons.arrow_back_outlined,
    close: Icons.close_outlined,
    settings: Icons.settings_outlined,
    chevronRight: Icons.chevron_right_outlined,
    arrowForward: Icons.arrow_forward_outlined,
    search: Icons.search_outlined,
    notifications: Icons.notifications_active_outlined,
    notificationsOff: Icons.notifications_off_outlined,
    calendar: Icons.calendar_month_outlined,
    location: Icons.location_on_outlined,
    chat: Icons.chat_bubble_outline,
    send: Icons.send_outlined,
    hangoutVote: Icons.how_to_vote_outlined,
    going: Icons.check_circle_outline,
    declined: Icons.cancel_outlined,
    past: Icons.history_outlined,
    happeningNow: Icons.whatshot_outlined,
    startingSoon: Icons.directions_run_outlined,
    important: Icons.priority_high_outlined,
    timer: Icons.timer_outlined,
    star: Icons.star_outline,
    qrCode: Icons.qr_code_outlined,
    palette: Icons.palette_outlined,
    edit: Icons.edit_outlined,
    delete: Icons.delete_forever_outlined,
    share: Icons.share_outlined,
    check: Icons.check_outlined,
    camera: Icons.camera_alt_outlined,
    phone: Icons.phone_iphone_outlined,
    trophy: Icons.workspace_premium_outlined,
    update: Icons.update_outlined,
    rsvp: Icons.how_to_reg_outlined,
    hourglass: Icons.hourglass_bottom_outlined,
    mail: Icons.mail_outlined,
  );
}
