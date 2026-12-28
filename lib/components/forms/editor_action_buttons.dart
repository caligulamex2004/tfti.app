import 'package:material_ui/material_ui.dart';
import '../../theme/app_theme_personality.dart';
import '../../utils/theme_provider.dart';

class EditorActionButtons extends StatelessWidget {
  final bool isEditing;
  final bool isMainHost;
  final bool isPast;
  final bool isLoading;
  final String submitText;
  final VoidCallback onSubmit;
  final VoidCallback onDelete;

  const EditorActionButtons({
    super.key,
    required this.isEditing,
    required this.isMainHost,
    required this.isPast,
    required this.isLoading,
    required this.submitText,
    required this.onSubmit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final personality = AppThemePersonality.of(context);
    final icons = personality.icons;

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 60,
          child: ElevatedButton(
            onPressed: (isPast || isLoading) ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: themeProvider.onPrimaryColor,
              shape: personality.buttonShape(),
            ),
            child: Text(
              submitText,
              style: personality.ctaTextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        if (isEditing && isMainHost) ...[
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: (isPast || isLoading) ? null : onDelete,
            icon: Icon(icons.delete, color: Colors.red),
            label: const Text(
              "Delete Hangout",
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );
  }
}
