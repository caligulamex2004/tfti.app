import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme_personality.dart';

// master wrapper for the beautiful, elevated card UI ("The Vitals", "The Extras", etc.)
class RpgGlassCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  // Optional overrides & additions
  final Color? iconColor;
  final Color? titleColor;
  final Widget? trailing;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? contentPadding;

  const RpgGlassCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.iconColor,
    this.titleColor,
    this.trailing,
    this.margin,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final personality = AppThemePersonality.of(context);

    // Use the custom colors if provided, otherwise fall back to the defaults
    final effectiveIconColor = iconColor ?? primaryColor;
    final effectiveTitleColor =
        titleColor ?? (isDark ? Colors.white : Colors.black87);
    final shape = personality.cardShape();

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 24),
      decoration: personality.cardDecoration(context),
      foregroundDecoration: ShapeDecoration(shape: shape),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Row(
                children: [
                  Material(
                    color: effectiveIconColor.withValues(alpha: 0.15),
                    shape: personality.medallionShape,
                    child: Padding(
                      padding: const EdgeInsets.all(7.0),
                      child: Icon(icon, color: effectiveIconColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: personality.displayStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: effectiveTitleColor,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            Divider(
              height: 1,
              color: personality.cardBorderColor,
            ),
            Padding(
              padding: contentPadding ?? const EdgeInsets.all(20),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
