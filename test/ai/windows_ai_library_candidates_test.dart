import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/windows_ai_library_candidates.dart';

void main() {
  group('windowsAiLibraryCandidates', () {
    test('prefers packaged runtime locations beside the executable', () {
      final candidates = windowsAiLibraryCandidates(
        resolvedExecutablePath: r'C:\Apps\MindFlow\mind_flow.exe',
      );

      expect(
        candidates,
        containsAllInOrder(<String>[
          r'C:\Apps\MindFlow\ai_runtime\x64\mindflow_ai.dll',
          r'C:\Apps\MindFlow\mindflow_ai.dll',
        ]),
      );
    });

    test('adds repo-local development candidates only when project root exists',
        () {
      final candidates = windowsAiLibraryCandidates(
        resolvedExecutablePath: r'C:\Apps\MindFlow\mind_flow.exe',
        projectRootPath: r'C:\NoteAppProject',
      );

      expect(
        candidates,
        containsAllInOrder(<String>[
          r'C:\NoteAppProject\native\ai_core\build-windows-release\runtime\x64\mindflow_ai.dll',
          r'C:\NoteAppProject\native\ai_core\build-windows-release\mindflow_ai.dll',
        ]),
      );
      expect(
        candidates,
        contains(
          r'C:\NoteAppProject\build\windows\x64\runner\Release\ai_runtime\x64\mindflow_ai.dll',
        ),
      );
    });

    test('keeps only absolute unique candidates', () {
      final candidates = windowsAiLibraryCandidates(
        resolvedExecutablePath: r'C:\Apps\MindFlow\mind_flow.exe',
        projectRootPath: r'C:\Apps\MindFlow',
      );

      expect(
        candidates.where(
            (candidate) => candidate == r'C:\Apps\MindFlow\mindflow_ai.dll'),
        hasLength(1),
      );
      expect(candidates.every((candidate) => candidate.startsWith(r'C:\')),
          isTrue);
    });
  });

  group('windowsAiDependencyCandidates', () {
    test('keeps all dependency paths beside the selected native library', () {
      final dependencies = windowsAiDependencyCandidates(
        r'C:\Apps\MindFlow\ai_runtime\x64\mindflow_ai.dll',
      );

      expect(
        dependencies,
        containsAll(<String>[
          r'C:\Apps\MindFlow\ai_runtime\x64\ggml-base.dll',
          r'C:\Apps\MindFlow\ai_runtime\x64\llama.dll',
          r'C:\Apps\MindFlow\ai_runtime\x64\libLiteRt.dll',
          r'C:\Apps\MindFlow\ai_runtime\x64\libGemmaModelConstraintProvider.dll',
        ]),
      );
    });

    test('does not preload the LiteRT core runtime from Dart', () {
      final dependencies = windowsAiDependencyCandidates(
        r'C:\Apps\MindFlow\ai_runtime\x64\mindflow_ai.dll',
      );

      expect(
        dependencies,
        isNot(
          contains(r'C:\Apps\MindFlow\ai_runtime\x64\litert_lm_c_api.dll'),
        ),
      );
    });
  });
}
