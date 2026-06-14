import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final scriptPath = p.normalize(
    p.join(
      Directory.current.path,
      'tools',
      'windows_ai_lab',
      'run_app_golden_suite.ps1',
    ),
  );

  test('baseline creation rejects non-coverage Android reports', () async {
    final fixture = await _WindowsAiLabFixture.create();
    addTearDown(fixture.dispose);

    final smokeReportPath = await fixture.writeReport(
      'android-smoke.json',
      _buildScenarioReport(
        mode: 'smoke_sequential',
        scenarioIds: _smokeScenarioIds,
        passedIds: const <String>{},
      ),
    );
    final baselinePath = p.join(fixture.tempRoot.path, 'baseline.json');

    final result = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-CreateAndroidBaselineEnvelope',
        '-BaselineEnvelopePath',
        baselinePath,
        '-AndroidReportPath',
        smokeReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
      ],
    );

    expect(result.exitCode, isNot(0));
    expect(
      result.combinedOutput,
      contains('coverage_sequential'),
    );
  });

  test('baseline creation records report hash, mode, and scenario ids', () async {
    final fixture = await _WindowsAiLabFixture.create();
    addTearDown(fixture.dispose);

    final coverageReport = _buildScenarioReport(
      mode: 'coverage_sequential',
      scenarioIds: _coverageScenarioIds,
      passedIds: _coveragePassedIds,
    );
    final coverageReportPath = await fixture.writeReport(
      'android-coverage.json',
      coverageReport,
    );
    final baselinePath = p.join(fixture.tempRoot.path, 'baseline.json');

    final result = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-CreateAndroidBaselineEnvelope',
        '-BaselineEnvelopePath',
        baselinePath,
        '-AndroidReportPath',
        coverageReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
      ],
    );

    expect(result.exitCode, 0, reason: result.combinedOutput);

    final envelope = jsonDecode(
      await File(baselinePath).readAsString(),
    ) as Map<String, Object?>;
    expect(envelope['platform'], 'android');
    expect(envelope['scenarioMode'], 'coverage_sequential');
    expect(
      envelope['scenarioIds'],
      orderedEquals(_coverageScenarioIds),
    );
    expect(
      envelope['reportSha256'],
      _sha256HexFromJson(coverageReport),
    );
  });

  test('smoke comparison uses matching baseline subset instead of total pass count',
      () async {
    final fixture = await _WindowsAiLabFixture.create();
    addTearDown(fixture.dispose);

    final coverageReportPath = await fixture.writeReport(
      'android-coverage.json',
      _buildScenarioReport(
        mode: 'coverage_sequential',
        scenarioIds: _coverageScenarioIds,
        passedIds: _coveragePassedIds,
      ),
    );
    final baselinePath = p.join(fixture.tempRoot.path, 'baseline.json');
    final baselineResult = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-CreateAndroidBaselineEnvelope',
        '-BaselineEnvelopePath',
        baselinePath,
        '-AndroidReportPath',
        coverageReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
      ],
    );
    expect(baselineResult.exitCode, 0, reason: baselineResult.combinedOutput);

    final windowsSmokeReportPath = await fixture.writeReport(
      'windows-smoke.json',
      _buildScenarioReport(
        mode: 'smoke_sequential',
        scenarioIds: _smokeScenarioIds,
        passedIds: const <String>{},
      ),
    );

    final compareResult = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-Mode',
        'smoke',
        '-BaselineEnvelopePath',
        baselinePath,
        '-ScenarioReportPath',
        windowsSmokeReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
        '-OutputRoot',
        p.join(fixture.tempRoot.path, 'output'),
      ],
    );

    expect(compareResult.exitCode, 0, reason: compareResult.combinedOutput);
    expect(compareResult.combinedOutput, contains('qualityRegression=false'));
  });

  test('comparison rejects duplicate scenario ids', () async {
    final fixture = await _WindowsAiLabFixture.create();
    addTearDown(fixture.dispose);

    final coverageReportPath = await fixture.writeReport(
      'android-coverage.json',
      _buildScenarioReport(
        mode: 'coverage_sequential',
        scenarioIds: _coverageScenarioIds,
        passedIds: _coveragePassedIds,
      ),
    );
    final baselinePath = p.join(fixture.tempRoot.path, 'baseline.json');
    final baselineResult = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-CreateAndroidBaselineEnvelope',
        '-BaselineEnvelopePath',
        baselinePath,
        '-AndroidReportPath',
        coverageReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
      ],
    );
    expect(baselineResult.exitCode, 0, reason: baselineResult.combinedOutput);

    final duplicateSmokeIds = <String>[
      _smokeScenarioIds.first,
      _smokeScenarioIds.first,
      ..._smokeScenarioIds.skip(2),
    ];
    final duplicateReportPath = await fixture.writeReport(
      'windows-smoke-duplicate.json',
      _buildScenarioReport(
        mode: 'smoke_sequential',
        scenarioIds: duplicateSmokeIds,
        passedIds: const <String>{},
      ),
    );

    final compareResult = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-Mode',
        'smoke',
        '-BaselineEnvelopePath',
        baselinePath,
        '-ScenarioReportPath',
        duplicateReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
        '-OutputRoot',
        p.join(fixture.tempRoot.path, 'output'),
      ],
    );

    expect(compareResult.exitCode, isNot(0));
    expect(compareResult.combinedOutput, contains('duplicate scenario'));
  });

  test('baseline creation rejects a dirty worktree', () async {
    final fixture = await _WindowsAiLabFixture.create();
    addTearDown(fixture.dispose);

    final dirtyMarker = File(
      p.join(fixture.repoRoot.path, 'UNCOMMITTED.txt'),
    );
    await dirtyMarker.writeAsString('dirty\n');

    final coverageReportPath = await fixture.writeReport(
      'android-coverage.json',
      _buildScenarioReport(
        mode: 'coverage_sequential',
        scenarioIds: _coverageScenarioIds,
        passedIds: _coveragePassedIds,
      ),
    );
    final baselinePath = p.join(fixture.tempRoot.path, 'baseline.json');

    final result = await _runScript(
      scriptPath: scriptPath,
      arguments: <String>[
        '-CreateAndroidBaselineEnvelope',
        '-BaselineEnvelopePath',
        baselinePath,
        '-AndroidReportPath',
        coverageReportPath,
        '-RepoRoot',
        fixture.repoRoot.path,
      ],
    );

    expect(result.exitCode, isNot(0));
    expect(result.combinedOutput, contains('dirty worktree'));
  });
}

const List<String> _smokeScenarioIds = <String>[
  'small_buy_milk',
  'grammar_failure',
  'clear_event_and_task',
  'long_journal',
  'big_mixed_plan',
  'large_note_2k_mixed',
];

final List<String> _coverageScenarioIds = <String>[
  ..._smokeScenarioIds,
  for (var index = 1; index <= 36; index++)
    'coverage_case_${index.toString().padLeft(2, '0')}',
];

final Set<String> _coveragePassedIds = <String>{
  for (var index = 1; index <= 12; index++)
    'coverage_case_${index.toString().padLeft(2, '0')}',
};

Map<String, Object?> _buildScenarioReport({
  required String mode,
  required List<String> scenarioIds,
  required Set<String> passedIds,
}) {
  final results = <Map<String, Object?>>[
    for (final scenarioId in scenarioIds)
      _buildScenarioResult(
        scenarioId: scenarioId,
        passesCertification: passedIds.contains(scenarioId),
      ),
  ];
  final passedCount = results.where((item) => item['passed'] == true).length;
  return <String, Object?>{
    'reportType': 'golden_note_certification',
    'mode': mode,
    'scenarioCount': scenarioIds.length,
    'passed': passedCount,
    'failed': scenarioIds.length - passedCount,
    'backendSummary': <String, Object?>{
      'android_litert_lm': <String, Object?>{
        'count': scenarioIds.length,
      },
    },
    'evaluationSummary': <String, Object?>{
      'runtime': <String, Object?>{
        'success': scenarioIds.length,
        'degraded': 0,
        'failure': 0,
      },
      'quality': <String, Object?>{
        'pass': passedCount,
        'fail': scenarioIds.length - passedCount,
        'blocked': 0,
      },
    },
    'results': results,
  };
}

Map<String, Object?> _buildScenarioResult({
  required String scenarioId,
  required bool passesCertification,
}) {
  final qualityFailureClasses = passesCertification
      ? const <String>[]
      : const <String>['missing_title'];
  return <String, Object?>{
    'scenarioId': scenarioId,
    'passed': passesCertification,
    'evaluation': <String, Object?>{
      'runtimeVerdict': 'success',
      'qualityVerdict': passesCertification ? 'pass' : 'fail',
      'primaryFailureClass': passesCertification ? 'none' : 'missing_title',
      'runtimeFailureClasses': const <String>[],
      'qualityFailureClasses': qualityFailureClasses,
      'passesCertification': passesCertification,
    },
  };
}

class _WindowsAiLabFixture {
  _WindowsAiLabFixture._({
    required this.tempRoot,
    required this.repoRoot,
  });

  final Directory tempRoot;
  final Directory repoRoot;

  static Future<_WindowsAiLabFixture> create() async {
    final tempRoot = await Directory.systemTemp.createTemp(
      'windows_ai_lab_fixture_',
    );
    final repoRoot = Directory(p.join(tempRoot.path, 'repo'));
    await repoRoot.create(recursive: true);

    await _writeFile(
      p.join(repoRoot.path, 'native', 'ai_core', 'include', 'prompt_templates.h'),
      '// test prompt template\n',
    );
    await _writeFile(
      p.join(repoRoot.path, 'lib', 'ai', 'application', 'ai_note_processor.dart'),
      '// test note processor\n',
    );

    await _runProcess(
      'git',
      <String>['init'],
      workingDirectory: repoRoot.path,
    );
    await _runProcess(
      'git',
      <String>['config', 'user.email', 'test@example.com'],
      workingDirectory: repoRoot.path,
    );
    await _runProcess(
      'git',
      <String>['config', 'user.name', 'Test User'],
      workingDirectory: repoRoot.path,
    );
    await _runProcess(
      'git',
      <String>['add', '.'],
      workingDirectory: repoRoot.path,
    );
    await _runProcess(
      'git',
      <String>['commit', '-m', 'init'],
      workingDirectory: repoRoot.path,
    );

    return _WindowsAiLabFixture._(tempRoot: tempRoot, repoRoot: repoRoot);
  }

  Future<String> writeReport(String fileName, Map<String, Object?> report) async {
    final path = p.join(tempRoot.path, fileName);
    await _writeFile(path, const JsonEncoder.withIndent('  ').convert(report));
    return path;
  }

  Future<void> dispose() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  }
}

Future<void> _writeFile(String path, String contents) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsString(contents);
}

Future<_ProcessResult> _runScript({
  required String scriptPath,
  required List<String> arguments,
}) async {
  final result = await Process.run(
    'powershell',
    <String>[
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      scriptPath,
      ...arguments,
    ],
  );
  return _ProcessResult(
    exitCode: result.exitCode,
    stdout: result.stdout.toString(),
    stderr: result.stderr.toString(),
  );
}

Future<void> _runProcess(
  String executable,
  List<String> arguments, {
  required String workingDirectory,
}) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
  );
  if (result.exitCode != 0) {
    throw StateError(
      'Command failed: $executable ${arguments.join(' ')}\n'
      'stdout:\n${result.stdout}\n'
      'stderr:\n${result.stderr}',
    );
  }
}

String _sha256HexFromJson(Object? value) {
  final bytes = utf8.encode(jsonEncode(value));
  return sha256.convert(bytes).toString();
}

class _ProcessResult {
  const _ProcessResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;

  String get combinedOutput => '$stdout\n$stderr';
}
