import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class AppHeaderMetricBadge extends StatelessWidget {
  const AppHeaderMetricBadge({
    super.key,
    required this.current,
    required this.total,
    this.onTap,
  });

  final int current;
  final int total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('header-metric-badge'),
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: AppTheme.primary.withValues(alpha: 0.12),
            border: Border.all(
              color: AppTheme.primary.withValues(alpha: 0.28),
            ),
          ),
          child: Text(
            '$current/$total',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
