import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class CustomCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?> onChanged;
  final double size;

  const CustomCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: value ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusXs),
          border: Border.all(
            color: value
                ? AppTheme.primary
                : (isDark ? Colors.white24 : Colors.black26),
            width: 2,
          ),
        ),
        child: value
            ? Icon(
                Icons.check,
                size: size * 0.7,
                color: AppTheme
                    .background, // The background color of the checkmark is always the dark background
              )
            : null,
      ),
    );
  }
}
