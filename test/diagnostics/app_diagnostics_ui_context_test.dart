import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_diagnostics_context.dart';

void main() {
  test('buildUiDiagnosticsContext captures the viewport class and route', () {
    final context = buildUiDiagnosticsContext(
      route: '/notes',
      viewportSize: const Size(320, 640),
      devicePixelRatio: 2,
      locale: const Locale('ar'),
      textScaleFactor: 1.3,
      viewInsets: const EdgeInsets.only(bottom: 12),
      viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
      shellDirection: TextDirection.ltr,
    );

    expect(context['route'], '/notes');
    expect(context['viewportWidth'], 320.0);
    expect(context['viewportHeight'], 640.0);
    expect(context['orientation'], 'portrait');
    expect(context['widthClass'], 'compactPhone');
    expect(context['devicePixelRatio'], 2.0);
    expect(context['locale'], 'ar');
    expect(context['textScaleFactor'], 1.3);
    expect(context['viewInsetBottom'], 12.0);
    expect(context['viewPaddingTop'], 24.0);
    expect(context['viewPaddingBottom'], 16.0);
    expect(context['shellDirection'], 'ltr');
  });

  test('uiContextSnapshot merges fallback data and prefers stored route', () {
    final diagnostics = AppDiagnosticsService.instance;
    diagnostics.setUiContext(
      const <String, Object?>{
        'route': '/tasks',
        'widthClass': 'regularPhone',
        'viewportWidth': 390,
      },
    );

    final snapshot = diagnostics.uiContextSnapshot(
      fallbackData: const <String, Object?>{
        'route': '/notes',
        'viewportHeight': 844,
      },
    );

    expect(snapshot['route'], '/tasks');
    expect(snapshot['widthClass'], 'regularPhone');
    expect(snapshot['viewportWidth'], 390);
    expect(snapshot['viewportHeight'], 844);
  });

  test('deviceContextSnapshot merges fallback data and prefers stored device identity',
      () {
    final diagnostics = AppDiagnosticsService.instance;
    diagnostics.setDeviceContext(
      const <String, Object?>{
        'manufacturer': 'Samsung',
        'model': 'SM-S908B',
      },
    );

    final snapshot = diagnostics.deviceContextSnapshot(
      fallbackData: const <String, Object?>{
        'model': 'fallback-model',
        'sdkInt': 34,
      },
    );

    expect(snapshot['manufacturer'], 'Samsung');
    expect(snapshot['model'], 'SM-S908B');
    expect(snapshot['sdkInt'], 34);
  });
}
