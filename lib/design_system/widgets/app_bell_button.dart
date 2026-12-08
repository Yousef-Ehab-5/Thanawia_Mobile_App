import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';

/// A bell with a count badge for the notification feed. 48-dp tap target; the
/// count is also in the screen-reader label.
class AppBellButton extends StatelessWidget {
  const AppBellButton({
    required this.count,
    required this.onPressed,
    super.key,
  });

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      label: count == 0 ? 'Notifications' : 'Notifications, $count new',
      excludeSemantics: true,
      onTap: onPressed,
      child: SizedBox.square(
        dimension: 48,
        child: InkResponse(
          onTap: onPressed,
          radius: 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none,
                color: colors.textPrimary,
                size: 26,
              ),
              if (count > 0)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      count > 9 ? '9+' : '$count',
                      style: context.appText.caption.copyWith(
                        color: Theme.of(context).colorScheme.onError,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
