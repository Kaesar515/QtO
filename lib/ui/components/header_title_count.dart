import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class HeaderTitleCount extends StatelessWidget {
  const HeaderTitleCount({
    super.key,
    required this.title,
    required this.countText,
    required this.titleFontSize,
    this.onCountTap,
  });

  final String title;
  final String countText;
  final double titleFontSize;
  final VoidCallback? onCountTap;

  @override
  Widget build(BuildContext context) {
    final titleColor = AppTheme.mutedTextColor(
      context,
      opacity: AppTheme.isDark(context) ? 0.92 : 0.88,
    );
    final countStyle = TextStyle(
      fontSize: titleFontSize * 0.48,
      fontWeight: FontWeight.w500,
      color: titleColor,
      letterSpacing: -0.15,
      height: 1,
    );

    Widget count = Text(countText, style: countStyle);
    if (onCountTap != null) {
      count = InkWell(
        onTap: onCountTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: count,
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: titleFontSize,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
              color: titleColor,
              height: 1,
            ),
          ),
          SizedBox(width: titleFontSize * 0.18),
          count,
        ],
      ),
    );
  }
}
