import 'package:path/path.dart' as p;

const _windowsAiLibraryFileName = 'mindflow_ai.dll';
const _windowsAiDependencyFileNames = <String>[
  'ggml-base.dll',
  'ggml-cpu.dll',
  'ggml.dll',
  'llama.dll',
  'libLiteRt.dll',
  'libGemmaModelConstraintProvider.dll',
  'libLiteRtWebGpuAccelerator.dll',
  'libLiteRtTopKWebGpuSampler.dll',
];

List<String> windowsAiLibraryCandidates({
  required String resolvedExecutablePath,
  String? projectRootPath,
}) {
  final candidates = <String>[];
  final executableDir = p.normalize(p.dirname(resolvedExecutablePath));

  void addCandidate(String candidatePath) {
    final normalized = p.normalize(candidatePath);
    if (!p.isAbsolute(normalized) || candidates.contains(normalized)) {
      return;
    }
    candidates.add(normalized);
  }

  addCandidate(
    p.join(executableDir, 'ai_runtime', 'x64', _windowsAiLibraryFileName),
  );
  addCandidate(p.join(executableDir, _windowsAiLibraryFileName));

  if (projectRootPath != null && projectRootPath.trim().isNotEmpty) {
    final projectRoot = p.normalize(projectRootPath);
    addCandidate(
      p.join(projectRoot, 'build', 'windows', 'x64', 'runner', 'Debug',
          'ai_runtime', 'x64', _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'build', 'windows', 'x64', 'runner', 'Debug',
          _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'build', 'windows', 'x64', 'runner', 'Release',
          'ai_runtime', 'x64', _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'build', 'windows', 'x64', 'runner', 'Release',
          _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows', 'runtime',
          'x64', _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows',
          _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows-debug', 'runtime',
          'x64', _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows-debug',
          _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows-release',
          'runtime', 'x64', _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build-windows-release',
          _windowsAiLibraryFileName),
    );
    addCandidate(
      p.join(projectRoot, 'native', 'ai_core', 'build_final_release', 'Release',
          _windowsAiLibraryFileName),
    );
  }

  return List<String>.unmodifiable(candidates);
}

List<String> windowsAiDependencyCandidates(String mindflowLibraryPath) {
  final libraryDir = p.normalize(p.dirname(mindflowLibraryPath));
  return List<String>.unmodifiable(
    _windowsAiDependencyFileNames
        .map((fileName) => p.normalize(p.join(libraryDir, fileName))),
  );
}
