import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme_personality.dart';

class InfoCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onIconTap;
  final EdgeInsetsGeometry? margin;

  const InfoCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.onIconTap,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final personality = AppThemePersonality.of(context);
    final shape = personality.cardShape();

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 24, left: 20, right: 20),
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
                    color: primaryColor.withValues(alpha: 0.15),
                    shape: personality.medallionShape,
                    child: InkWell(
                      onTap: onIconTap,
                      customBorder: personality.medallionShape,
                      child: Padding(
                        padding: const EdgeInsets.all(7.0),
                        child: Icon(icon, color: primaryColor, size: 18),
                      ),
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
                        color: isDark ? Colors.white : Colors.black87,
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
            Padding(padding: const EdgeInsets.all(20), child: child),
          ],
        ),
      ),
    );
  }
}
