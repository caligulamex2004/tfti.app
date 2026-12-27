import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/feed/feed_filter_bar.dart';

/// Persists local feed preferences (such as the user's default Home feed filter)
/// using [SharedPreferences] and notifies listeners when updated.
class FeedPreferences extends ChangeNotifier {
  static const String defaultFilterPrefKey = 'default_feed_filter';

  FeedFilter _defaultFilter = FeedFilter.thisWeek;
  bool _hasExplicitSelection = false;

  FeedFilter get defaultFilter => _defaultFilter;

  FeedPreferences() {
    unawaited(load());
  }

  /// Loads persisted feed preferences from [SharedPreferences].
  Future<void> load({bool force = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasExplicitSelection && !force) return;

      final saved = FeedFilter.fromStorageKey(
        prefs.getString(defaultFilterPrefKey),
        fallback: FeedFilter.thisWeek,
      );

      if (_defaultFilter != saved) {
        _defaultFilter = saved;
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to load default feed view from SharedPreferences: $e");
    }
  }

  /// Updates and persists the user's default Home feed filter.
  Future<void> setDefaultFilter(FeedFilter filter) async {
    final bool changed = _defaultFilter != filter;
    _hasExplicitSelection = true;
    _defaultFilter = filter;
    if (changed) {
      notifyListeners();
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(defaultFilterPrefKey, filter.name);
    } catch (e) {
      debugPrint("Failed to save default feed view to SharedPreferences: $e");
    }
  }

  @visibleForTesting
  void resetForTesting({FeedFilter initial = FeedFilter.thisWeek}) {
    _hasExplicitSelection = false;
    _defaultFilter = initial;
    notifyListeners();
  }
}

// Global instance
final feedPreferences = FeedPreferences();
