import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';

Map<String, Object?> buildUiDiagnosticsContext({
  required Size viewportSize,
  required double devicePixelRatio,
  String? route,
  Locale? locale,
  double? textScaleFactor,
  EdgeInsets? viewInsets,
  EdgeInsets? viewPadding,
  TextDirection? shellDirection,
}) {
  final width = viewportSize.width;
  final height = viewportSize.height;

  return <String, Object?>{
    if (route != null && route.isNotEmpty) 'route': route,
    'viewportWidth': _round(width),
    'viewportHeight': _round(height),
    'orientation': width >= height ? 'landscape' : 'portrait',
    'widthClass': appLayoutSizeForWidth(width).name,
    'devicePixelRatio': _round(devicePixelRatio),
    if (textScaleFactor != null) 'textScaleFactor': _round(textScaleFactor),
    if (locale != null) 'locale': locale.toLanguageTag(),
    if (shellDirection != null) 'shellDirection': shellDirection.name,
    if (viewInsets != null) 'viewInsetBottom': _round(viewInsets.bottom),
    if (viewPadding != null) 'viewPaddingTop': _round(viewPadding.top),
    if (viewPadding != null) 'viewPaddingBottom': _round(viewPadding.bottom),
  };
}

Map<String, Object?> buildViewDiagnosticsContext(
  ui.FlutterView view, {
  String? route,
}) {
  final devicePixelRatio = view.devicePixelRatio;
  final logicalSize = Size(
    view.physicalSize.width / devicePixelRatio,
    view.physicalSize.height / devicePixelRatio,
  );

  return buildUiDiagnosticsContext(
    viewportSize: logicalSize,
    devicePixelRatio: devicePixelRatio,
    route: route,
    viewInsets: EdgeInsets.fromViewPadding(view.viewInsets, devicePixelRatio),
    viewPadding: EdgeInsets.fromViewPadding(view.viewPadding, devicePixelRatio),
  );
}

double _round(double value) => double.parse(value.toStringAsFixed(2));
