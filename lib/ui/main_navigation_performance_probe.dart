import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';

final shellNavFrameSamplerProvider = Provider<NotesFrameSampler>((ref) {
  return ref.watch(notesFrameSamplerProvider);
});

class ShellNavFrameStats {
  int _frameCount = 0;
  int _framesOver16ms = 0;
  int _framesOver33ms = 0;
  int _buildMsTotal = 0;
  int _rasterMsTotal = 0;
  int _frameMsTotal = 0;
  int _maxBuildMs = 0;
  int _maxRasterMs = 0;
  int _maxFrameMs = 0;

  int get frameCount => _frameCount;
  int get framesOver16ms => _framesOver16ms;
  int get framesOver33ms => _framesOver33ms;
  int get averageBuildMs => _frameCount == 0 ? 0 : (_buildMsTotal / _frameCount).round();
  int get averageRasterMs => _frameCount == 0 ? 0 : (_rasterMsTotal / _frameCount).round();
  int get averageFrameMs => _frameCount == 0 ? 0 : (_frameMsTotal / _frameCount).round();
  int get maxBuildMs => _maxBuildMs;
  int get maxRasterMs => _maxRasterMs;
  int get maxFrameMs => _maxFrameMs;

  void addAll(List<NotesFrameSample> samples) {
    for (final sample in samples) {
      final buildMs = sample.buildDuration.inMilliseconds;
      final rasterMs = sample.rasterDuration.inMilliseconds;
      final frameMs = sample.totalSpan.inMilliseconds;
      _frameCount += 1;
      _buildMsTotal += buildMs;
      _rasterMsTotal += rasterMs;
      _frameMsTotal += frameMs;
      if (frameMs > 16) {
        _framesOver16ms += 1;
      }
      if (frameMs > 33) {
        _framesOver33ms += 1;
      }
      if (buildMs > _maxBuildMs) {
        _maxBuildMs = buildMs;
      }
      if (rasterMs > _maxRasterMs) {
        _maxRasterMs = rasterMs;
      }
      if (frameMs > _maxFrameMs) {
        _maxFrameMs = frameMs;
      }
    }
  }

  void reset() {
    _frameCount = 0;
    _framesOver16ms = 0;
    _framesOver33ms = 0;
    _buildMsTotal = 0;
    _rasterMsTotal = 0;
    _frameMsTotal = 0;
    _maxBuildMs = 0;
    _maxRasterMs = 0;
    _maxFrameMs = 0;
  }
}
