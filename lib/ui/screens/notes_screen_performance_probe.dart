import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NotesFrameSample {
  const NotesFrameSample({
    required this.buildDuration,
    required this.rasterDuration,
    required this.totalSpan,
  });

  final Duration buildDuration;
  final Duration rasterDuration;
  final Duration totalSpan;

  factory NotesFrameSample.fromFrameTiming(FrameTiming timing) {
    return NotesFrameSample(
      buildDuration: timing.buildDuration,
      rasterDuration: timing.rasterDuration,
      totalSpan: timing.totalSpan,
    );
  }
}

typedef NotesFrameSamplesListener = void Function(List<NotesFrameSample> samples);

abstract class NotesFrameSampler {
  void addListener(NotesFrameSamplesListener listener);

  void removeListener(NotesFrameSamplesListener listener);
}

final notesFrameSamplerProvider = Provider<NotesFrameSampler>((ref) {
  return const WidgetsBindingNotesFrameSampler();
});

class WidgetsBindingNotesFrameSampler implements NotesFrameSampler {
  const WidgetsBindingNotesFrameSampler();

  static final Map<NotesFrameSamplesListener, TimingsCallback> _callbacks =
      <NotesFrameSamplesListener, TimingsCallback>{};

  @override
  void addListener(NotesFrameSamplesListener listener) {
    if (_callbacks.containsKey(listener)) {
      return;
    }
    void callback(List<FrameTiming> timings) {
      listener(
        timings
            .map(NotesFrameSample.fromFrameTiming)
            .toList(growable: false),
      );
    }
    _callbacks[listener] = callback;
    SchedulerBinding.instance.addTimingsCallback(callback);
  }

  @override
  void removeListener(NotesFrameSamplesListener listener) {
    final callback = _callbacks.remove(listener);
    if (callback == null) {
      return;
    }
    SchedulerBinding.instance.removeTimingsCallback(callback);
  }
}
