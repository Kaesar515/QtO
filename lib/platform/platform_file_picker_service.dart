import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final platformFilePickerServiceProvider = Provider<PlatformFilePickerService>(
  (ref) => const PlatformFilePickerService(),
);

class PickedImportFile {
  const PickedImportFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
}

class PlatformFilePickerService {
  const PlatformFilePickerService();

  Future<PickedImportFile?> pickNoteImportFile() async {
    final result = await FilePicker.pickFiles(
      dialogTitle: 'Import note export file',
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['txt', 'md', 'json'],
      withData: false,
    );
    final file = result?.files.singleOrNull;
    final path = file?.path;
    if (file == null || path == null || path.trim().isEmpty) {
      return null;
    }

    return PickedImportFile(
      path: path,
      name: file.name,
      sizeBytes: file.size,
    );
  }

  Future<PickedImportFile?> pickBackupImportFile() async {
    final result = await FilePicker.pickFiles(
      dialogTitle: 'Restore backup file',
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['zip'],
      withData: false,
    );
    final file = result?.files.singleOrNull;
    final path = file?.path;
    if (file == null || path == null || path.trim().isEmpty) {
      return null;
    }

    return PickedImportFile(
      path: path,
      name: file.name,
      sizeBytes: file.size,
    );
  }

  Future<PickedImportFile?> pickAiModelImportFile() async {
    final result = await FilePicker.pickFiles(
      dialogTitle: 'Import LiteRT model file',
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['litertlm'],
      withData: false,
    );
    final file = result?.files.singleOrNull;
    final path = file?.path;
    if (file == null || path == null || path.trim().isEmpty) {
      return null;
    }

    return PickedImportFile(
      path: path,
      name: file.name,
      sizeBytes: file.size,
    );
  }

  Future<String?> saveFileCopy({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
    List<String>? allowedExtensions,
  }) async {
    final normalizedExtensions = (allowedExtensions ?? const <String>[])
        .map((extension) => extension.trim().toLowerCase())
        .where((extension) => extension.isNotEmpty)
        .toSet()
        .toList(growable: false);

    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      type: normalizedExtensions.isEmpty ? FileType.any : FileType.custom,
      allowedExtensions:
          normalizedExtensions.isEmpty ? null : normalizedExtensions,
      bytes: bytes,
    );
  }
}
