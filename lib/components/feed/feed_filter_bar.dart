import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../utils/theme_provider.dart';

enum FeedFilter {
  all,
  vip,
  thisWeek,
  nextWeek,
  thisMonth,
  nextMonth;

  // Backward compatibility alias
  static const FeedFilter goated = FeedFilter.vip;

  String get label {
    switch (this) {
      case FeedFilter.all:
        return 'All';
      case FeedFilter.vip:
        return '⭐ VIP';
      case FeedFilter.thisWeek:
        return 'This Week';
      case FeedFilter.nextWeek:
        return 'Next Week';
      case FeedFilter.thisMonth:
        return 'This Month';
      case FeedFilter.nextMonth:
        return 'Next Month';
    }
  }

  static FeedFilter fromStorageKey(
    String? raw, {
    FeedFilter fallback = FeedFilter.thisWeek,
  }) {
    if (raw == null || raw.isEmpty) return fallback;
    if (raw == 'goated') return FeedFilter.vip;
    for (final value in FeedFilter.values) {
      if (value.name == raw) return value;
    }
    return fallback;
  }
}

class FeedFilterBar extends StatelessWidget {
  final FeedFilter selectedFilter;
  final ValueChanged<FeedFilter> onFilterChanged;

  const FeedFilterBar({
    super.key,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    const filters = FeedFilter.values;

    return SizedBox(
      height: 55,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final bool isSelected = selectedFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(
                filter.label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isSelected
                      ? themeProvider.pillTextColor
                      : themeProvider.chipUnselectedTextColor,
                ),
              ),
              selected: isSelected,
              checkmarkColor: themeProvider.pillTextColor,
              selectedColor: themeProvider.pillBackgroundColor,
              backgroundColor: themeProvider.chipUnselectedBackgroundColor,
              side: BorderSide(
                color: isSelected
                    ? themeProvider.pillBackgroundColor
                    : themeProvider.chipBorderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onSelected: (bool selected) {
                if (selected) {
                  HapticFeedback.lightImpact();
                  onFilterChanged(filter);
                }
              },
            ),
          );
        },
      ),
    );
  }
}
