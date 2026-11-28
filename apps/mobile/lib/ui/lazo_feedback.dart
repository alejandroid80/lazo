import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

class LazoAlertDialog extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final Widget content;
  final List<Widget> actions;

  const LazoAlertDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.content,
    required this.actions,
    this.accentColor = LazoPalette.primary,
  });

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w600);

    return AlertDialog(
      backgroundColor: LazoPalette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: Center(
        child: SizedBox(
          width: 56,
          height: 56,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: accentColor, size: 28),
          ),
        ),
      ),
      iconPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      title: Text(title, textAlign: TextAlign.center, style: titleStyle),
      titlePadding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
      content: content,
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      actionsAlignment: MainAxisAlignment.end,
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      actions: actions,
    );
  }
}

void showLazoSnackBar(
  BuildContext context,
  String message, {
  required IconData icon,
  bool isError = false,
}) {
  final accentColor = isError ? LazoPalette.errorText : LazoPalette.success;
  final backgroundColor = isError
      ? LazoPalette.errorContainer
      : LazoPalette.surfaceRaised;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor,
        duration: Duration(seconds: isError ? 5 : 3),
        elevation: 3,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(icon, color: accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: LazoPalette.foreground),
              ),
            ),
          ],
        ),
      ),
    );
}
