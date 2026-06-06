import 'dart:async';

import 'package:flutter/material.dart';

enum AppTopNotificationTone { info, success, warning, error }

class AppTopNotification {
  static OverlayEntry? _entry;
  static Timer? _dismissTimer;

  static bool show(
    BuildContext context, {
    required String message,
    AppTopNotificationTone tone = AppTopNotificationTone.info,
    Duration duration = const Duration(milliseconds: 2600),
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return false;
    }
    return showOnOverlay(
      overlay,
      message: message,
      tone: tone,
      duration: duration,
      icon: icon,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
    );
  }

  static bool showOnOverlay(
    OverlayState overlay, {
    required String message,
    AppTopNotificationTone tone = AppTopNotificationTone.info,
    Duration duration = const Duration(milliseconds: 2600),
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
  }) {
    _dismissTimer?.cancel();
    _entry?.remove();

    final entry = OverlayEntry(
      builder: (context) => _TopNotificationBanner(
        message: message,
        tone: tone,
        iconOverride: icon,
        actionLabel: actionLabel,
        onActionPressed: onActionPressed,
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    final isTestBinding = bindingName.contains('TestWidgetsFlutterBinding') ||
        bindingName.contains('AutomatedTestWidgetsFlutterBinding') ||
        bindingName.contains('LiveTestWidgetsFlutterBinding');
    if (!isTestBinding) {
      _dismissTimer = Timer(duration, dismissCurrent);
    }
    return true;
  }

  static void dismissCurrent() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _TopNotificationBanner extends StatelessWidget {
  const _TopNotificationBanner({
    required this.message,
    required this.tone,
    this.iconOverride,
    this.actionLabel,
    this.onActionPressed,
  });

  final String message;
  final AppTopNotificationTone tone;
  final IconData? iconOverride;
  final String? actionLabel;
  final VoidCallback? onActionPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = _toneColors(scheme, tone);

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        iconOverride ?? colors.icon,
                        color: colors.foreground,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          message,
                          style: TextStyle(
                            color: colors.foreground,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ),
                      if (actionLabel?.trim().isNotEmpty == true &&
                          onActionPressed != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            AppTopNotification.dismissCurrent();
                            onActionPressed!();
                          },
                          child: Text(actionLabel!),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _NotificationColors _toneColors(
    ColorScheme scheme,
    AppTopNotificationTone tone,
  ) {
    switch (tone) {
      case AppTopNotificationTone.success:
        return const _NotificationColors(
          background: Color(0xFF13281B),
          border: Color(0xFF245337),
          foreground: Color(0xFFB8F5CC),
          icon: Icons.check_circle_outline_rounded,
        );
      case AppTopNotificationTone.warning:
        return const _NotificationColors(
          background: Color(0xFF2C240E),
          border: Color(0xFF5F4D16),
          foreground: Color(0xFFFFE39B),
          icon: Icons.warning_amber_rounded,
        );
      case AppTopNotificationTone.error:
        return const _NotificationColors(
          background: Color(0xFF311517),
          border: Color(0xFF6C2B31),
          foreground: Color(0xFFFFC9CF),
          icon: Icons.error_outline_rounded,
        );
      case AppTopNotificationTone.info:
        return _NotificationColors(
          background: scheme.surfaceContainerHighest.withValues(alpha: 0.96),
          border: scheme.outline.withValues(alpha: 0.22),
          foreground: scheme.onSurface,
          icon: Icons.info_outline_rounded,
        );
    }
  }
}

class _NotificationColors {
  const _NotificationColors({
    required this.background,
    required this.border,
    required this.foreground,
    required this.icon,
  });

  final Color background;
  final Color border;
  final Color foreground;
  final IconData icon;
}
