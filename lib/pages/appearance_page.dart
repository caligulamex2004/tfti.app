import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../components/shared/shared_sliver_app_bar.dart';
import '../theme/app_theme_craft.dart';
import '../theme/app_theme_personality.dart';
import '../utils/responsive_layout.dart';
import '../utils/theme_provider.dart';

/// Dedicated **Appearance Gallery** showcasing all 16 `tftiapp` themes
/// (8 Light + 8 Dark) with live miniature Home Feed & Hangout Details previews,
/// bundled Display font samples, color swatches, shape/icon badges, and craft
/// tags.
class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  late bool _showDarkTab;

  @override
  void initState() {
    super.initState();
    _showDarkTab = themeProvider.personality.isDark;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeProvider,
      builder: (context, _) {
        final activeTheme = themeProvider.currentTheme;
        final activePersonality = themeProvider.personality;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isWide = context.isWideScreen;
        final themes = _showDarkTab
            ? AppThemePersonality.darkThemes
            : AppThemePersonality.lightThemes;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: CustomScrollView(
            slivers: [
              SharedSliverAppBar(
                title: 'Appearance',
                collapsedTitle: 'Appearance',
                subtitle: '${activePersonality.displayName} • ${activePersonality.craftTag}',
                expandedHeight: 150.0,
                hasBackButton: true,
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isWide ? 24 : 16,
                    16,
                    isWide ? 24 : 16,
                    8,
                  ),
                  child: _BrightnessTabBar(
                    showDark: _showDarkTab,
                    onChanged: (showDark) {
                      HapticFeedback.selectionClick();
                      setState(() => _showDarkTab = showDark);
                    },
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 24 : 16,
                  8,
                  isWide ? 24 : 16,
                  36,
                ),
                sliver: isWide
                    ? SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              mainAxisExtent: 344,
                            ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final theme = themes[index];
                            return _ThemeGalleryCard(
                              theme: theme,
                              isSelected: theme == activeTheme,
                              onSelect: () => _selectTheme(theme),
                            );
                          },
                          childCount: themes.length,
                        ),
                      )
                    : SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final theme = themes[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _ThemeGalleryCard(
                                theme: theme,
                                isSelected: theme == activeTheme,
                                onSelect: () => _selectTheme(theme),
                              ),
                            );
                          },
                          childCount: themes.length,
                        ),
                      ),
              ),
              if (!isWide)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Center(
                      child: Text(
                        '16 handcrafted themes • Tap any card to apply live',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? Colors.grey.shade500
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _selectTheme(AppTheme theme) {
    HapticFeedback.selectionClick();
    themeProvider.setTheme(theme);
  }
}

class _BrightnessTabBar extends StatelessWidget {
  const _BrightnessTabBar({
    required this.showDark,
    required this.onChanged,
  });

  final bool showDark;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final personality = AppThemePersonality.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final onPrimary = themeProvider.onPrimaryColor;

    Widget buildTab({
      required Key key,
      required String label,
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
    }) {
      final borderColor = selected ? primaryColor : personality.cardBorderColor;
      final shape = personality.pillShape(
        borderColor: borderColor,
        borderWidth: selected ? 1.8 : personality.borderWidth,
      );

      return Expanded(
        child: Material(
          key: key,
          color: selected ? primaryColor : Theme.of(context).cardColor,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected
                        ? onPrimary
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? onPrimary
                            : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        buildTab(
          key: const Key('appearance_tab_light'),
          label: 'Light (${AppThemePersonality.lightThemes.length})',
          icon: Icons.wb_sunny_outlined,
          selected: !showDark,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 12),
        buildTab(
          key: const Key('appearance_tab_dark'),
          label: 'Dark (${AppThemePersonality.darkThemes.length})',
          icon: Icons.dark_mode_outlined,
          selected: showDark,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}

class _ThemeGalleryCard extends StatelessWidget {
  const _ThemeGalleryCard({
    required this.theme,
    required this.isSelected,
    required this.onSelect,
  });

  final AppTheme theme;
  final bool isSelected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final previewPersonality = themeProvider.personalityFor(theme);
    final previewThemeData = themeProvider.themeDataFor(theme);
    final previewGradient = themeProvider.gradientFor(theme);
    final previewOnPrimary = themeProvider.onPrimaryColorFor(theme);
    final previewOnGradient = themeProvider.onGradientColorFor(theme);
    final previewChipBg = themeProvider.chipUnselectedBackgroundColorFor(theme);
    final previewChipFg = themeProvider.chipUnselectedTextColorFor(theme);
    final previewChipBorder = themeProvider.chipBorderColorFor(theme);

    final isDarkCard = previewPersonality.isDark;
    final cardBg = previewThemeData.cardColor;
    final primary = previewThemeData.colorScheme.primary;
    final secondary = previewThemeData.colorScheme.secondary;
    final tertiary = previewThemeData.colorScheme.tertiary;
    final ink = isDarkCard ? Colors.white : Colors.black87;
    final mutedInk = isDarkCard ? Colors.white70 : Colors.black54;

    final cardShape = previewPersonality.cardShape(
      borderColor: isSelected ? primary : previewPersonality.cardBorderColor,
      borderWidth: isSelected ? 2.2 : previewPersonality.borderWidth,
    );

    final badgeShape = previewPersonality.pillShape(
      borderColor: primary.withValues(alpha: 0.45),
      borderWidth: 1.0,
    );

    return Container(
      key: ValueKey('appearance_theme_card_${theme.name}'),
      decoration: ShapeDecoration(
        color: cardBg,
        shape: cardShape,
        shadows: [
          BoxShadow(
            color: isSelected
                ? primary.withValues(alpha: isDarkCard ? 0.30 : 0.20)
                : Colors.black.withValues(alpha: isDarkCard ? 0.28 : 0.06),
            blurRadius: isSelected ? 18 : 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      foregroundDecoration: ShapeDecoration(shape: cardShape),
      child: Material(
        color: Colors.transparent,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: cardShape,
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header row: Display font name + Aa specimen + Active pill
                Row(
                  children: [
                    // Live "Aa" specimen medallion in theme's own shape & gradient
                    Container(
                      width: 34,
                      height: 34,
                      decoration: ShapeDecoration(
                        gradient: previewGradient,
                        shape: previewPersonality.medallionShape,
                      ),
                      child: Center(
                        child: Text(
                          'Aa',
                          style: previewPersonality.displayStyle(
                            fontSize: 14,
                            color: previewOnGradient,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            previewPersonality.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: previewPersonality.displayStyle(
                              fontSize: 18,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            previewPersonality.tagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isSelected)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: ShapeDecoration(
                          color: primary,
                          shape: previewPersonality.pillShape(),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              previewPersonality.icons.check,
                              size: 12,
                              color: previewOnPrimary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Active',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: previewOnPrimary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: ShapeDecoration(
                          color: primary.withValues(alpha: 0.12),
                          shape: badgeShape,
                        ),
                        child: Text(
                          previewPersonality.craftTag,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Dual miniature live phone previews (Home Feed + Hangout Details)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: ShapeDecoration(
                    color: previewThemeData.scaffoldBackgroundColor,
                    shape: previewPersonality.buttonShape(
                      side: BorderSide(
                        color: previewPersonality.cardBorderColor.withValues(
                          alpha: 0.65,
                        ),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _MiniPhonePreview(
                          label: 'Home Feed',
                          personality: previewPersonality,
                          themeData: previewThemeData,
                          gradient: previewGradient,
                          onPrimary: previewOnPrimary,
                          onGradient: previewOnGradient,
                          chipBg: previewChipBg,
                          chipFg: previewChipFg,
                          chipBorder: previewChipBorder,
                          kind: _MiniPreviewKind.homeFeed,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniPhonePreview(
                          label: 'Hangout Card',
                          personality: previewPersonality,
                          themeData: previewThemeData,
                          gradient: previewGradient,
                          onPrimary: previewOnPrimary,
                          onGradient: previewOnGradient,
                          chipBg: previewChipBg,
                          chipFg: previewChipFg,
                          chipBorder: previewChipBorder,
                          kind: _MiniPreviewKind.hangoutDetails,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Footer row: 3 color swatches + craft tag + icon-family glyph preview
                Row(
                  children: [
                    for (var i = 0;
                        i < previewPersonality.swatchColors.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Container(
                        width: 14,
                        height: 14,
                        decoration: ShapeDecoration(
                          color: previewPersonality.swatchColors[i],
                          shape: previewPersonality.medallionShape,
                          shadows: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        previewPersonality.craftTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: mutedInk,
                        ),
                      ),
                    ),
                    Icon(
                      previewPersonality.icons.homeSelected,
                      size: 14,
                      color: primary,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      previewPersonality.icons.calendar,
                      size: 14,
                      color: secondary,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      previewPersonality.icons.star,
                      size: 14,
                      color: tertiary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _MiniPreviewKind { homeFeed, hangoutDetails }

class _MiniPhonePreview extends StatelessWidget {
  const _MiniPhonePreview({
    required this.label,
    required this.personality,
    required this.themeData,
    required this.gradient,
    required this.onPrimary,
    required this.onGradient,
    required this.chipBg,
    required this.chipFg,
    required this.chipBorder,
    required this.kind,
  });

  final String label;
  final AppThemePersonality personality;
  final ThemeData themeData;
  final LinearGradient gradient;
  final Color onPrimary;
  final Color onGradient;
  final Color chipBg;
  final Color chipFg;
  final Color chipBorder;
  final _MiniPreviewKind kind;

  @override
  Widget build(BuildContext context) {
    final isDark = personality.isDark;
    final ink = isDark ? Colors.white : Colors.black87;
    final muted = isDark ? Colors.white60 : Colors.black54;
    final primary = themeData.colorScheme.primary;
    final secondary = themeData.colorScheme.secondary;
    final tertiary = themeData.colorScheme.tertiary;

    final phoneShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.black.withValues(alpha: 0.12),
        width: 1.2,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 158,
          decoration: ShapeDecoration(
            color: themeData.scaffoldBackgroundColor,
            shape: phoneShape,
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: kind == _MiniPreviewKind.homeFeed
              ? _buildHomeFeed(
                  primary: primary,
                  secondary: secondary,
                  tertiary: tertiary,
                  ink: ink,
                  muted: muted,
                )
              : _buildHangoutDetails(
                  primary: primary,
                  secondary: secondary,
                  tertiary: tertiary,
                  ink: ink,
                  muted: muted,
                ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: muted,
          ),
        ),
      ],
    );
  }

  Widget _buildHomeFeed({
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required Color ink,
    required Color muted,
  }) {
    final miniCardShape = personality.cardShape(borderWidth: 1.0);
    final miniSelectedPill = personality.pillShape();
    final miniUnselectedPill = personality.pillShape(
      borderColor: chipBorder,
      borderWidth: 0.8,
    );

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Mini SharedSliverAppBar + Layer 4 Craft Trim
            Container(
              height: 36,
              decoration: BoxDecoration(gradient: gradient),
              child: Stack(
                children: [
                  Positioned(
                    left: 8,
                    bottom: 6,
                    right: 8,
                    child: Text(
                      'My Feed',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: personality.displayStyle(
                        fontSize: 12,
                        color: onGradient,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SliverAppBarCraftTrim(
                      accent: personality.craftAccent,
                      primaryColor: primary,
                      secondaryColor: secondary,
                      tertiaryColor: tertiary,
                      isDark: personality.isDark,
                      height: 3.0,
                    ),
                  ),
                ],
              ),
            ),

            // Mini filter chips
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 6, 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: ShapeDecoration(
                      color: primary,
                      shape: miniSelectedPill,
                    ),
                    child: Text(
                      'Week',
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w800,
                        color: onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: ShapeDecoration(
                      color: chipBg,
                      shape: miniUnselectedPill,
                    ),
                    child: Text(
                      'VIP',
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w700,
                        color: chipFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Mini Event Hero Card
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                child: Container(
                  decoration: ShapeDecoration(
                    color: themeData.cardColor,
                    shape: miniCardShape,
                  ),
                  foregroundDecoration: ShapeDecoration(shape: miniCardShape),
                  child: ClipPath(
                    clipper: ShapeBorderClipper(shape: miniCardShape),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(gradient: gradient),
                            padding: const EdgeInsets.all(6),
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              'Taco Night',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: personality.displayStyle(
                                fontSize: 10,
                                color: onGradient,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          color: themeData.cardColor,
                          child: Row(
                            children: [
                              Icon(
                                personality.icons.chat,
                                size: 8,
                                color: muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: muted.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Mini Bottom NavigationBar
            Container(
              height: 22,
              color: themeData.cardColor,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: ShapeDecoration(
                      color: primary.withValues(alpha: 0.22),
                      shape: personality.navIndicatorShape,
                    ),
                    child: Icon(
                      personality.icons.homeSelected,
                      size: 10,
                      color: personality.isDark ? Colors.white : primary,
                    ),
                  ),
                  Icon(personality.icons.teams, size: 10, color: muted),
                  Icon(personality.icons.squad, size: 10, color: muted),
                  Icon(personality.icons.account, size: 10, color: muted),
                ],
              ),
            ),
          ],
        ),

        // Mini FloatingActionButton
        Positioned(
          right: 8,
          bottom: 26,
          child: Container(
            width: 20,
            height: 20,
            decoration: ShapeDecoration(
              color: primary,
              shape: personality.fabShape,
              shadows: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 3,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
            child: Icon(
              personality.icons.add,
              size: 12,
              color: onPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHangoutDetails({
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required Color ink,
    required Color muted,
  }) {
    final miniCardShape = personality.cardShape(borderWidth: 1.0);
    final miniButtonShape = personality.buttonShape();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Slim AppBar strip
        Container(
          height: 26,
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(
            children: [
              Positioned(
                left: 6,
                bottom: 5,
                right: 6,
                child: Row(
                  children: [
                    Icon(
                      personality.icons.back,
                      size: 10,
                      color: onGradient,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Hangout',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: personality.displayStyle(
                          fontSize: 10,
                          color: onGradient,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SliverAppBarCraftTrim(
                  accent: personality.craftAccent,
                  primaryColor: primary,
                  secondaryColor: secondary,
                  tertiaryColor: tertiary,
                  isDark: personality.isDark,
                  height: 3.0,
                ),
              ),
            ],
          ),
        ),

        // Mini RpgGlassCard
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
            child: Container(
              decoration: ShapeDecoration(
                color: themeData.cardColor,
                shape: miniCardShape,
              ),
              foregroundDecoration: ShapeDecoration(shape: miniCardShape),
              child: ClipPath(
                clipper: ShapeBorderClipper(shape: miniCardShape),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: ShapeDecoration(
                              color: primary.withValues(alpha: 0.16),
                              shape: personality.medallionShape,
                            ),
                            child: Icon(
                              personality.icons.calendar,
                              size: 9,
                              color: primary,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'THE VITALS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: personality.displayStyle(
                                fontSize: 8.5,
                                color: ink,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 1,
                        color: personality.cardBorderColor,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            personality.icons.location,
                            size: 9,
                            color: secondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: ink.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: 4.5,
                        width: 64,
                        decoration: BoxDecoration(
                          color: muted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const Spacer(),
                      // Mini Primary CTA button in theme's exact buttonShape
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: ShapeDecoration(
                          color: primary,
                          shape: miniButtonShape,
                        ),
                        child: Center(
                          child: Text(
                            "LET'S GO",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: personality.ctaTextStyle(
                              fontSize: 8.5,
                              color: onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
