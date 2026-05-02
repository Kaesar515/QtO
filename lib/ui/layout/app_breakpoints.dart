import 'dart:math' as math;

import 'package:flutter/widgets.dart';

enum AppLayoutSize { compactPhone, regularPhone, tablet, desktop }

const double compactPhoneMaxWidth = 380;
const double phoneMaxWidth = 720;
const double tabletMaxWidth = 1100;
const double compactHeaderMaxWidth = 620;
const double singleColumnCardsMaxWidth = 560;
const double largeScreenContentMaxWidth = 1320;
const double largeScreenNavMaxWidth = 1080;

AppLayoutSize appLayoutSizeForWidth(double width) {
  if (width < compactPhoneMaxWidth) {
    return AppLayoutSize.compactPhone;
  }
  if (width < phoneMaxWidth) {
    return AppLayoutSize.regularPhone;
  }
  if (width < tabletMaxWidth) {
    return AppLayoutSize.tablet;
  }
  return AppLayoutSize.desktop;
}

bool isCompactLayout(double width) =>
    appLayoutSizeForWidth(width) == AppLayoutSize.compactPhone;

bool useCompactHeaderLayout(double width) => width < compactHeaderMaxWidth;

bool useSingleColumnCards(double width) => width < singleColumnCardsMaxWidth;

bool isPhoneLayout(double width) {
  final size = appLayoutSizeForWidth(width);
  return size == AppLayoutSize.compactPhone ||
      size == AppLayoutSize.regularPhone;
}

double responsiveDrawerWidth(double viewportWidth) {
  if (viewportWidth >= tabletMaxWidth) {
    return 380;
  }
  if (viewportWidth >= phoneMaxWidth) {
    return 360;
  }
  return math.min(viewportWidth * 0.88, 340);
}

EdgeInsets responsiveDialogInsetPadding(double width) {
  if (width < compactPhoneMaxWidth) {
    return const EdgeInsets.all(12);
  }
  if (width < phoneMaxWidth) {
    return const EdgeInsets.all(16);
  }
  return const EdgeInsets.all(20);
}

EdgeInsets responsiveScreenPadding(double width) {
  final double horizontalInset;
  if (width < compactPhoneMaxWidth) {
    horizontalInset = 16;
  } else if (width < phoneMaxWidth) {
    horizontalInset = 20;
  } else {
    final centeredInset = math.max(
      24,
      (width - math.min(width, largeScreenContentMaxWidth)) / 2,
    ).toDouble();
    horizontalInset = centeredInset;
  }

  if (width < compactPhoneMaxWidth) {
    return EdgeInsets.fromLTRB(horizontalInset, 16, horizontalInset, 24);
  }
  if (width < phoneMaxWidth) {
    return EdgeInsets.fromLTRB(horizontalInset, 20, horizontalInset, 28);
  }
  return EdgeInsets.fromLTRB(horizontalInset, 24, horizontalInset, 32);
}

double responsiveHorizontalInset(double width) {
  return responsiveScreenPadding(width).left;
}
