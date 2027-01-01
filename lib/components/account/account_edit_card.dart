import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

class AccountEditCard extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController statusController;
  final FocusNode? nameFocusNode;
  final FocusNode? statusFocusNode;
  final String phoneNumber;
  final bool showPhoneNumber;
  final ValueChanged<bool> onShowPhoneChanged;
  final int selectedColorValue;
  final List<Color> colors;
  final ValueChanged<Color> onColorSelected;
  final VoidCallback onSave;
  final VoidCallback? onFieldChanged;

  const AccountEditCard({
    super.key,
    required this.nameController,
    required this.statusController,
    this.nameFocusNode,
    this.statusFocusNode,
    required this.phoneNumber,
    required this.showPhoneNumber,
    required this.onShowPhoneChanged,
    required this.selectedColorValue,
    required this.colors,
    required this.onColorSelected,
    required this.onSave,
    this.onFieldChanged,
  });

  void _showPhonePrivacyInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, size: 22),
            SizedBox(width: 8),
            Text(
              "Phone Privacy",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          "When enabled, your phone number is displayed on your Squad profile card, and friends can find you by your phone number.\n\n"
          "When disabled, your phone number is hidden from your profile and blocked from manual phone searches. Friends who already have your number saved in their phone contacts can still find and squad up with you.",
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "Got it",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(24.0),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Edit Profile",
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 24),

          // DISPLAY NAME
          TextField(
            controller: nameController,
            focusNode: nameFocusNode,
            textInputAction: TextInputAction.next,
            maxLength: 50,
            onChanged: (_) => onFieldChanged?.call(),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: isDark ? Colors.white : Colors.black87,
            ),
            decoration: InputDecoration(
              labelText: "Display Name",
              labelStyle: TextStyle(
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
              prefixIcon: Icon(Icons.person, color: primaryColor),
              filled: true,
              fillColor: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: primaryColor.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              counterText: "",
            ),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
            onEditingComplete: () {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
            onSubmitted: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
          ),
          const SizedBox(height: 16),

          // MOOD / STATUS
          TextField(
            controller: statusController,
            focusNode: statusFocusNode,
            textInputAction: TextInputAction.done,
            maxLength: 35,
            onChanged: (_) => onFieldChanged?.call(),
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 15,
              color: isDark ? Colors.white : Colors.black87,
            ),
            decoration: InputDecoration(
              labelText: "I'm feeling like...",
              labelStyle: TextStyle(
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
              prefixIcon: Icon(Symbols.mood, color: primaryColor),
              filled: true,
              fillColor: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: primaryColor.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              counterText: "",
            ),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
            onEditingComplete: () {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
            onSubmitted: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
          ),
          const SizedBox(height: 16),

          // PHONE NUMBER & PRIVACY TOGGLE
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.phone_android, size: 20, color: primaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phoneNumber.isNotEmpty
                            ? phoneNumber
                            : "No phone number",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: isDark
                              ? Colors.grey.shade300
                              : Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "Show to Squad",
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.grey.shade500
                                  : Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          GestureDetector(
                            key: const ValueKey('phone_privacy_info_icon'),
                            onTap: () => _showPhonePrivacyInfo(context),
                            child: Tooltip(
                              message: "Phone privacy info",
                              child: Icon(
                                Icons.info_outline,
                                size: 14,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const ValueKey('phone_privacy_switch'),
                  value: showPhoneNumber,
                  activeThumbColor: primaryColor,
                  onChanged: (val) {
                    onShowPhoneChanged(val);
                    onSave();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // SIGNATURE COLOR
          Text(
            "Signature Color",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            children: colors.map((color) {
              final isSelected = selectedColorValue == color.toARGB32();
              final isWhite = color == Colors.white;

              return GestureDetector(
                onTap: () {
                  onColorSelected(color);
                  onSave();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: isSelected ? 48 : 42,
                  height: isSelected ? 48 : 42,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? (isWhite && !isDark
                                ? Colors.grey.shade400
                                : Colors.white)
                          : (isWhite && !isDark
                                ? Colors.grey.shade300
                                : Colors.transparent),
                      width: isSelected ? 3 : 1,
                    ),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: color.withValues(alpha: 0.4),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          color: isWhite ? Colors.grey.shade800 : Colors.white,
                          size: 20,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
