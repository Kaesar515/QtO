import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/note_list_query.dart';
import 'package:mind_flow/database/note_editor_state.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final databaseProvider =
    Provider<AppDatabase>((ref) => throw UnimplementedError());

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return NotesRepository(db);
});

final noteAttachmentsByNoteProvider =
    StreamProvider.autoDispose<Map<int, List<NoteAttachment>>>((ref) {
  return ref.watch(notesRepositoryProvider).watchAllAttachmentsByNote();
});

final noteAttachmentsProvider =
    StreamProvider.autoDispose.family<List<NoteAttachment>, int>((ref, noteId) {
  return ref.watch(notesRepositoryProvider).watchAttachmentsForNote(noteId);
});

final searchQueryProvider = StateProvider<String>((ref) => '');
final selectedLabelProvider = StateProvider<String?>((ref) => null);
final labelColorDefaultsProvider =
    StreamProvider.autoDispose<Map<String, int>>((ref) {
  return ref.watch(notesRepositoryProvider).watchLabelColorDefaults();
});

class AiQualityReviewCandidateCounts {
  const AiQualityReviewCandidateCounts({
    required this.eligibleRealNotes,
    required this.excludedScenarioNotes,
  });

  final int eligibleRealNotes;
  final int excludedScenarioNotes;
}

int? resolveDefaultNoteColorForLabels(
  Iterable<String> labels, {
  Map<String, int>? colorDefaults,
}) {
  final defaults = colorDefaults;
  if (defaults == null || defaults.isEmpty) {
    return null;
  }
  for (final label in labels) {
    final color = defaults[label.toLowerCase()];
    if (color != null) {
      return color;
    }
  }
  return null;
}

typedef NoteAttachmentsDirectoryResolver = Future<Directory> Function();

class NotesRepository {
  NotesRepository(
    this.db, {
    NoteAttachmentsDirectoryResolver? attachmentsDirectoryResolver,
  }) : _attachmentsDirectoryResolver =
            attachmentsDirectoryResolver ?? _defaultNoteAttachmentsDirectory;

  final AppDatabase db;
  final NoteAttachmentsDirectoryResolver _attachmentsDirectoryResolver;

  Stream<List<Note>> watchActiveNotes() {
    return _orderedNotesQuery(
      filter: (t) => t.isArchived.equals(false) & t.trashedAt.isNull(),
    ).watch();
  }

  Stream<List<Note>> watchNotesByIds(Iterable<int> noteIds) {
    final ids = noteIds.toSet();
    if (ids.isEmpty) {
      return Stream.value(const <Note>[]);
    }
    return (db.select(db.notes)
          ..where((t) => t.id.isIn(ids) & t.trashedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Stream<Note?> watchNoteByIdStream(int id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Stream<List<Note>> watchInboxActivityNotes() {
    return (db.select(db.notes)
          ..where(
            (t) =>
                t.isArchived.equals(false) &
                t.trashedAt.isNull() &
                t.aiStatus.isIn(const <String>[
                  AiNoteStatus.queued,
                  AiNoteStatus.processing,
                  AiNoteStatus.retrying,
                  AiNoteStatus.failed,
                ]),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Stream<List<Note>> watchArchivedNotes() {
    return _orderedNotesQuery(
      filter: (t) => t.isArchived.equals(true) & t.trashedAt.isNull(),
    ).watch();
  }

  Stream<List<Note>> watchTrashedNotes() {
    return (db.select(db.notes)
          ..where((t) => t.trashedAt.isNotNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.trashedAt),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  Stream<List<Note>> watchNotesWithLabel(String label) {
    final normalized = normalizeLabelName(label);
    if (normalized == null) {
      return Stream.value(const <Note>[]);
    }
    return watchActiveNotes().map(
      (notes) => notes
          .where((note) => storedLabelsContain(note.tags, normalized))
          .toList(growable: false),
    );
  }

  Stream<List<Note>> watchAllNotes() {
    return (db.select(db.notes)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<VisibleNoteRow>> watchVisibleNoteRows({
    required NotesListQuery query,
  }) {
    final normalizedQuery = query.normalized();
    final normalizedSearch = normalizedQuery.searchQuery.toLowerCase();
    final normalizedLabel =
        normalizeLabelName(normalizedQuery.selectedLabel)?.toLowerCase();

    final whereParts = <String>[
      'is_archived = 0',
      'trashed_at IS NULL',
    ];
    final variables = <Variable<Object>>[];

    if (normalizedSearch.isNotEmpty) {
      whereParts.add('''
        (
          lower(title) LIKE ? ESCAPE '\\'
          OR lower(original_text) LIKE ? ESCAPE '\\'
          OR lower(coalesce(refined_text, '')) LIKE ? ESCAPE '\\'
        )
      ''');
      final like = '%${_escapeSqlLike(normalizedSearch)}%';
      variables.addAll(<Variable<Object>>[
        Variable.withString(like),
        Variable.withString(like),
        Variable.withString(like),
      ]);
    }

    if (normalizedLabel != null && normalizedLabel.isNotEmpty) {
      whereParts.add('''
        (',' || replace(lower(coalesce(tags, '')), ', ', ',') || ',')
        LIKE ? ESCAPE '\\'
      ''');
      variables.add(
        Variable.withString('%,${_escapeSqlLike(normalizedLabel)},%'),
      );
    }

    final orderBy = switch (normalizedQuery.sortMode) {
      NotesSortMode.modified => 'is_pinned DESC, updated_at DESC, id DESC',
      NotesSortMode.created => 'is_pinned DESC, created_at DESC, id DESC',
      NotesSortMode.manual => 'is_pinned DESC, manual_order ASC, id DESC',
    };
    variables.add(Variable.withInt(normalizedQuery.pageSize));

    return db
        .customSelect(
          '''
          SELECT
            id,
            title,
            original_text,
            refined_text,
            tags,
            ai_status,
            color_index,
            is_checklist,
            is_pinned,
            manual_order,
            created_at,
            updated_at
          FROM notes
          WHERE ${whereParts.join(' AND ')}
          ORDER BY $orderBy
          LIMIT ?
          ''',
          variables: variables,
          readsFrom: {db.notes},
        )
        .watch()
        .map((rows) => rows
            .map((row) => VisibleNoteRow(
                  id: row.read<int>('id'),
                  title: row.read<String>('title'),
                  originalText: row.read<String>('original_text'),
                  refinedText: row.read<String?>('refined_text'),
                  tags: row.read<String?>('tags'),
                  aiStatus: row.read<String>('ai_status'),
                  colorIndex: row.read<int?>('color_index'),
                  isChecklist: row.read<bool>('is_checklist'),
                  isPinned: row.read<bool>('is_pinned'),
                  manualOrder: row.read<int>('manual_order'),
                  createdAt: row.read<DateTime>('created_at'),
                  updatedAt: row.read<DateTime>('updated_at'),
                ))
            .toList(growable: false))
        .distinct(
          (previous, next) => _visibleRowListsEqualForSortMode(
            previous,
            next,
            normalizedQuery.sortMode,
          ),
        );
  }

  Future<List<int>> getActiveSourceOrderIdsForReorder({
    String? selectedLabel,
  }) async {
    final normalizedLabel = normalizeLabelName(selectedLabel)?.toLowerCase();
    final whereParts = <String>[
      'is_archived = 0',
      'trashed_at IS NULL',
    ];
    final variables = <Variable<Object>>[];

    if (normalizedLabel != null && normalizedLabel.isNotEmpty) {
      whereParts.add('''
        (',' || replace(lower(coalesce(tags, '')), ', ', ',') || ',')
        LIKE ? ESCAPE '\\'
      ''');
      variables.add(
        Variable.withString('%,${_escapeSqlLike(normalizedLabel)},%'),
      );
    }

    final rows = await db
        .customSelect(
          '''
      SELECT id
      FROM notes
      WHERE ${whereParts.join(' AND ')}
      ORDER BY is_pinned DESC, manual_order ASC, updated_at DESC, id DESC
      ''',
          variables: variables,
          readsFrom: {db.notes},
        )
        .get();

    return rows.map((row) => row.read<int>('id')).toList(growable: false);
  }

  Stream<List<String>> watchAllLabels() {
    return (db.select(db.labels)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch()
        .map((rows) => rows.map((row) => row.name).toList(growable: false));
  }

  Stream<List<AppLabel>> watchAllLabelRecords() {
    return (db.select(db.labels)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Stream<List<String>> watchLabels() => watchAllLabels();

  Stream<Map<String, int>> watchLabelColorDefaults() {
    return watchAllLabelRecords().map((rows) {
      final map = <String, int>{};
      for (final row in rows) {
        final color = row.defaultColorIndex;
        if (color != null) {
          map[row.name.toLowerCase()] = color;
        }
      }
      return map;
    });
  }

  Stream<List<String>> watchPinnedLabels() {
    return (db.select(db.pinnedLabels)
          ..orderBy([(t) => OrderingTerm.asc(t.label)]))
        .watch()
        .map((rows) => rows.map((row) => row.label).toList(growable: false));
  }

  Stream<List<NoteAttachment>> watchAttachmentsForNote(int noteId) {
    return (db.select(db.noteAttachments)
          ..where((t) => t.noteId.equals(noteId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Stream<Map<int, List<NoteAttachment>>> watchAllAttachmentsByNote() {
    return (db.select(db.noteAttachments)
          ..orderBy([
            (t) => OrderingTerm.asc(t.noteId),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch()
        .map((rows) {
      final map = <int, List<NoteAttachment>>{};
      for (final attachment in rows) {
        map
            .putIfAbsent(attachment.noteId, () => <NoteAttachment>[])
            .add(attachment);
      }
      return map;
    });
  }

  Future<List<String>> getAllLabels() async {
    final rows = await (db.select(db.labels)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    return rows.map((row) => row.name).toList(growable: false);
  }

  Future<List<AppLabel>> getAllLabelRecords() {
    return (db.select(db.labels)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  List<String> labelsForNote(Note note) => decodeStoredLabels(note.tags);

  Future<String> createLabel(String name) async {
    final normalized = normalizeLabelName(name);
    if (normalized == null) {
      throw ArgumentError.value(name, 'name', 'Label cannot be empty.');
    }

    final existing = await _findLabelIgnoreCase(normalized);
    final resolved = existing ?? normalized;
    if (existing == null) {
      await db.into(db.labels).insert(
            LabelsCompanion.insert(name: resolved),
            mode: InsertMode.insertOrIgnore,
          );
    }
    return resolved;
  }

  Future<void> ensureLabelsExist(Iterable<String> labels) async {
    for (final label in labels) {
      await createLabel(label);
    }
  }

  Future<void> setLabelDefaultColor(String label, int? colorIndex) async {
    final normalized = await createLabel(label);
    await (db.update(db.labels)..where((t) => t.name.equals(normalized))).write(
      LabelsCompanion(
        defaultColorIndex: Value(colorIndex),
      ),
    );
  }

  int? resolveDefaultColorForLabels(
    Iterable<String> labels, {
    Map<String, int>? colorDefaults,
  }) {
    return resolveDefaultNoteColorForLabels(
      labels,
      colorDefaults: colorDefaults,
    );
  }

  Future<void> togglePinnedLabel(String label) async {
    final normalized = await createLabel(label);
    final existing = await (db.select(db.pinnedLabels)
          ..where((t) => t.label.equals(normalized)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.delete(db.pinnedLabels)
            ..where((t) => t.label.equals(normalized)))
          .go();
      return;
    }

    await db.into(db.pinnedLabels).insert(
          PinnedLabelsCompanion.insert(label: normalized),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<bool> isLabelPinned(String label) async {
    final normalized = normalizeLabelName(label);
    if (normalized == null) return false;
    final existing = await (db.select(db.pinnedLabels)
          ..where((t) => t.label.equals(normalized)))
        .getSingleOrNull();
    return existing != null;
  }

  Future<void> renameLabel(String oldLabel, String newLabel) async {
    final normalizedOld = normalizeLabelName(oldLabel);
    final normalizedNew = normalizeLabelName(newLabel);
    if (normalizedOld == null || normalizedNew == null) return;
    if (normalizedOld.toLowerCase() == normalizedNew.toLowerCase()) return;

    final oldRecord = await (db.select(db.labels)
          ..where((t) => t.name.equals(normalizedOld)))
        .getSingleOrNull();
    final resolvedNew = await createLabel(normalizedNew);
    final notes =
        await (db.select(db.notes)..where((t) => t.tags.isNotNull())).get();
    for (final note in notes) {
      final currentLabels = labelsForNote(note);
      if (!currentLabels
          .any((label) => label.toLowerCase() == normalizedOld.toLowerCase())) {
        continue;
      }
      final updatedLabels = currentLabels
          .map((label) => label.toLowerCase() == normalizedOld.toLowerCase()
              ? resolvedNew
              : label)
          .toList(growable: false);
      await _writeLabelsToNote(note, updatedLabels);
    }

    final wasPinned = await isLabelPinned(normalizedOld);
    await (db.delete(db.pinnedLabels)
          ..where((t) => t.label.equals(normalizedOld)))
        .go();
    if (wasPinned) {
      await db.into(db.pinnedLabels).insert(
            PinnedLabelsCompanion.insert(label: resolvedNew),
            mode: InsertMode.insertOrIgnore,
          );
    }

    if (oldRecord?.defaultColorIndex != null) {
      await setLabelDefaultColor(resolvedNew, oldRecord!.defaultColorIndex);
    }

    await (db.delete(db.labels)..where((t) => t.name.equals(normalizedOld)))
        .go();
  }

  Future<void> renameLabelGlobal(String oldLabel, String newLabel) {
    return renameLabel(oldLabel, newLabel);
  }

  Future<void> deleteLabel(String label) async {
    final normalized = normalizeLabelName(label);
    if (normalized == null) return;

    final notes =
        await (db.select(db.notes)..where((t) => t.tags.isNotNull())).get();
    for (final note in notes) {
      final currentLabels = labelsForNote(note);
      if (!currentLabels
          .any((item) => item.toLowerCase() == normalized.toLowerCase())) {
        continue;
      }
      final updatedLabels = currentLabels
          .where((item) => item.toLowerCase() != normalized.toLowerCase())
          .toList(growable: false);
      await _writeLabelsToNote(note, updatedLabels);
    }

    await (db.delete(db.pinnedLabels)..where((t) => t.label.equals(normalized)))
        .go();
    await (db.delete(db.labels)..where((t) => t.name.equals(normalized))).go();
  }

  Future<void> deleteLabelGlobal(String label) => deleteLabel(label);

  Future<void> setLabelsOnNote(int noteId, Iterable<String> labels) async {
    final note = await getNoteById(noteId);
    if (note == null) return;

    final cleaned = decodeStoredLabels(encodeStoredLabels(labels));
    await ensureLabelsExist(cleaned);
    await _writeLabelsToNote(note, cleaned);
  }

  Future<void> assignLabelsToNote(int noteId, Iterable<String> labels) async {
    final note = await getNoteById(noteId);
    if (note == null) return;

    final merged = <String>[
      ...labelsForNote(note),
      ...labels,
    ];
    await setLabelsOnNote(noteId, merged);
  }

  Future<void> toggleLabelOnNote(int noteId, String label) async {
    final note = await getNoteById(noteId);
    if (note == null) return;

    final normalized = normalizeLabelName(label);
    if (normalized == null) return;

    final currentLabels = labelsForNote(note);
    final exists = currentLabels
        .any((item) => item.toLowerCase() == normalized.toLowerCase());
    if (exists) {
      await setLabelsOnNote(
        noteId,
        currentLabels
            .where((item) => item.toLowerCase() != normalized.toLowerCase()),
      );
      return;
    }

    await setLabelsOnNote(noteId, [...currentLabels, normalized]);
  }

  Future<void> removeLabelFromNote(int noteId, String label) async {
    final note = await getNoteById(noteId);
    if (note == null) return;

    final normalized = normalizeLabelName(label);
    if (normalized == null) return;
    await setLabelsOnNote(
      noteId,
      labelsForNote(note)
          .where((item) => item.toLowerCase() != normalized.toLowerCase()),
    );
  }

  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
    int aiRevision = 0,
    String? aiPrimaryKind,
    String? aiPrimaryCategory,
    double? aiConfidence,
    String? aiIntentClass,
    String? aiDecisionReason,
    DateTime? lastAiProcessedAt,
    int? manualOrder,
    bool isPinned = false,
    bool isArchived = false,
    DateTime? trashedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? colorIndex,
    bool isChecklist = false,
    bool storeAsFinalContent = false,
    Iterable<String> attachmentSourcePaths = const <String>[],
  }) async {
    final now = DateTime.now();
    final created = createdAt ?? now;
    final updated = updatedAt ?? created;
    final resolvedOrder = manualOrder ?? await _nextManualOrder();
    final encodedTags = encodeStoredLabels(decodeStoredLabels(tags));
    if (encodedTags != null) {
      await ensureLabelsExist(decodeStoredLabels(encodedTags));
    }

    final resolvedRefinedText = storeAsFinalContent
        ? (refinedText?.trim().isNotEmpty == true ? refinedText : originalText)
        : refinedText;
    final resolvedAiStatus =
        storeAsFinalContent ? AiNoteStatus.succeeded : aiStatus;

    final noteId = await db.into(db.notes).insert(NotesCompanion.insert(
          title: title,
          originalText: originalText,
          refinedText: Value(resolvedRefinedText),
          aiStatus: Value(resolvedAiStatus),
          aiError: Value(aiError),
          aiRevision: Value(aiRevision),
          aiPrimaryKind: Value(aiPrimaryKind),
          aiPrimaryCategory: Value(aiPrimaryCategory),
          aiConfidence: Value(aiConfidence),
          aiIntentClass: Value(aiIntentClass),
          aiDecisionReason: Value(aiDecisionReason),
          lastAiProcessedAt: Value(lastAiProcessedAt),
          createdAt: Value(created),
          updatedAt: Value(updated),
          tags: Value(encodedTags),
          manualOrder: Value(resolvedOrder),
          isPinned: Value(isPinned),
          isArchived: Value(isArchived),
          trashedAt: Value(trashedAt),
          colorIndex: Value(colorIndex),
          isChecklist: Value(isChecklist),
        ));
    await addAttachmentsToNote(
      noteId: noteId,
      attachmentSourcePaths: attachmentSourcePaths,
      touchNote: false,
    );
    return noteId;
  }

  Future<Note?> getNoteById(int id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<AiQualityReviewCandidateCounts> getAiQualityReviewCandidateCounts({
    int limit = 100,
  }) async {
    final fetchLimit = limit < 25 ? 100 : limit * 4;
    final rows = await (db.select(db.notes)
          ..where(
            (t) =>
                t.trashedAt.isNull() &
                (t.aiRevision.isBiggerThanValue(0) |
                    t.lastAiProcessedAt.isNotNull() |
                    t.refinedText.isNotNull()),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.lastAiProcessedAt),
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ])
          ..limit(fetchLimit))
        .get();

    var eligibleRealNotes = 0;
    var excludedScenarioNotes = 0;
    for (final note in rows) {
      if (storedLabelsContain(note.tags, 'diagnostic-scenario')) {
        excludedScenarioNotes += 1;
        continue;
      }
      if (eligibleRealNotes < limit) {
        eligibleRealNotes += 1;
      }
    }
    return AiQualityReviewCandidateCounts(
      eligibleRealNotes: eligibleRealNotes,
      excludedScenarioNotes: excludedScenarioNotes,
    );
  }

  Future<List<Note>> getNotesForAiQualityReview({int limit = 100}) async {
    final fetchLimit = limit < 25 ? 100 : limit * 4;
    final rows = await (db.select(db.notes)
          ..where(
            (t) =>
                t.trashedAt.isNull() &
                (t.aiRevision.isBiggerThanValue(0) |
                    t.lastAiProcessedAt.isNotNull() |
                    t.refinedText.isNotNull()),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.lastAiProcessedAt),
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ])
          ..limit(fetchLimit))
        .get();
    final realNotes = rows
        .where((note) => !storedLabelsContain(note.tags, 'diagnostic-scenario'))
        .take(limit)
        .toList(growable: false);
    if (realNotes.isNotEmpty) {
      return realNotes;
    }
    return rows
        .where((note) => storedLabelsContain(note.tags, 'diagnostic-scenario'))
        .take(limit)
        .toList(growable: false);
  }

  Future<List<NoteAttachment>> getAttachmentsForNote(int noteId) {
    return (db.select(db.noteAttachments)
          ..where((t) => t.noteId.equals(noteId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<bool> saveEditorChanges({
    required Note baseline,
    required Note edited,
    required bool aiInputChanged,
    bool resetAiStatus = false,
  }) {
    return db.transaction(() async {
      final current = await getNoteById(baseline.id);
      if (current == null) return false;
      final originalChanged = edited.originalText != baseline.originalText;
      final refinedChanged = edited.refinedText != baseline.refinedText;
      final tagsChanged = encodeStoredLabels(labelsForNote(edited)) != encodeStoredLabels(labelsForNote(baseline));
      return updateNote(current.copyWith(
        title: edited.title != baseline.title ? edited.title : current.title,
        originalText: originalChanged ? edited.originalText : current.originalText,
        refinedText: refinedChanged || (aiInputChanged && resetAiStatus && edited.aiStatus == AiNoteStatus.queued)
            ? Value(edited.refinedText) : Value(current.refinedText),
        aiRevision: aiInputChanged ? current.aiRevision + 1 : current.aiRevision,
        aiStatus: aiInputChanged && resetAiStatus ? edited.aiStatus : current.aiStatus,
        aiError: aiInputChanged && resetAiStatus ? Value(edited.aiError) : Value(current.aiError),
        colorIndex: Value(edited.colorIndex != baseline.colorIndex ? edited.colorIndex : current.colorIndex),
        isChecklist: edited.isChecklist != baseline.isChecklist ? edited.isChecklist : current.isChecklist,
        isPinned: edited.isPinned != baseline.isPinned ? edited.isPinned : current.isPinned,
        isArchived: edited.isArchived != baseline.isArchived ? edited.isArchived : current.isArchived,
        tags: Value(tagsChanged ? edited.tags : current.tags),
      ));
    });
  }

  Future<bool> updateNote(Note note) async {
    final encodedTags = encodeStoredLabels(labelsForNote(note));
    if (encodedTags != null) {
      await ensureLabelsExist(decodeStoredLabels(encodedTags));
    }

    final updated = note.copyWith(
      tags: Value(encodedTags),
      updatedAt: DateTime.now(),
    );
    return db.update(db.notes).replace(updated);
  }

  Future<NoteEditorStateRecord> loadNoteEditorState(int noteId) async {
    final row = await db.customSelect(
      '''
      SELECT
        original_body_size,
        original_style_ranges_json,
        original_typing_style_json,
        refined_body_size,
        refined_style_ranges_json,
        refined_typing_style_json
      FROM note_editor_states
      WHERE note_id = ?
      LIMIT 1
      ''',
      variables: <Variable<Object>>[Variable.withInt(noteId)],
    ).getSingleOrNull();
    if (row == null) {
      return NoteEditorStateRecord.empty;
    }

    return NoteEditorStateRecord(
      original: NoteEditorTextState(
        bodySize: NoteBodySize.fromValue(
          row.read<String>('original_body_size'),
        ),
        styleRanges: NoteInlineStyleRange.decodeAll(
          row.read<String?>('original_style_ranges_json'),
        ),
        typingStyle: NoteInlineStyle.decode(
          row.read<String?>('original_typing_style_json'),
        ),
      ),
      refined: NoteEditorTextState(
        bodySize: NoteBodySize.fromValue(
          row.read<String>('refined_body_size'),
        ),
        styleRanges: NoteInlineStyleRange.decodeAll(
          row.read<String?>('refined_style_ranges_json'),
        ),
        typingStyle: NoteInlineStyle.decode(
          row.read<String?>('refined_typing_style_json'),
        ),
      ),
    );
  }

  Future<void> saveNoteEditorState({
    required int noteId,
    required NoteEditorStateRecord state,
  }) async {
    await db.customStatement(
      '''
      INSERT INTO note_editor_states (
        note_id,
        original_body_size,
        original_style_ranges_json,
        original_typing_style_json,
        refined_body_size,
        refined_style_ranges_json,
        refined_typing_style_json,
        updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(note_id) DO UPDATE SET
        original_body_size = excluded.original_body_size,
        original_style_ranges_json = excluded.original_style_ranges_json,
        original_typing_style_json = excluded.original_typing_style_json,
        refined_body_size = excluded.refined_body_size,
        refined_style_ranges_json = excluded.refined_style_ranges_json,
        refined_typing_style_json = excluded.refined_typing_style_json,
        updated_at = excluded.updated_at
      ''',
      <Object?>[
        noteId,
        state.original.bodySize.value,
        NoteInlineStyleRange.encodeAll(state.original.styleRanges),
        NoteInlineStyle.encode(state.original.typingStyle),
        state.refined.bodySize.value,
        NoteInlineStyleRange.encodeAll(state.refined.styleRanges),
        NoteInlineStyle.encode(state.refined.typingStyle),
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  Future<Note?> appendTextToNote({
    required int noteId,
    required String text,
    Iterable<String> attachmentSourcePaths = const <String>[],
    bool storeAsFinalContent = false,
  }) async {
    return db.transaction(() async {
    final note = await getNoteById(noteId);
    if (note == null) return null;

    final normalized = text.trim();
    final normalizedAttachmentPaths = _normalizeAttachmentPaths(
      attachmentSourcePaths,
    );
    if (normalized.isEmpty && normalizedAttachmentPaths.isEmpty) {
      return note;
    }

    var updated = note;
    if (normalized.isNotEmpty) {
      final mergedText = [
        note.originalText.trimRight(),
        normalized,
      ].where((item) => item.isNotEmpty).join('\n\n');

      updated = note.copyWith(
        originalText: mergedText,
        refinedText: Value(storeAsFinalContent
            ? [note.refinedText?.trim().isNotEmpty == true
                  ? note.refinedText!.trimRight() : note.originalText.trimRight(), normalized]
                .where((item) => item.isNotEmpty).join('\n\n')
            : null),
        aiRevision: note.aiRevision + 1,
        aiStatus:
            storeAsFinalContent ? AiNoteStatus.succeeded : AiNoteStatus.queued,
        aiError: const Value(null),
        updatedAt: DateTime.now(),
      );
      await db.update(db.notes).replace(updated);
    } else if (normalizedAttachmentPaths.isNotEmpty) {
      updated = note.copyWith(updatedAt: DateTime.now());
      await db.update(db.notes).replace(updated);
    }

    if (normalizedAttachmentPaths.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: noteId,
        attachmentSourcePaths: normalizedAttachmentPaths,
      );
    }
    return updated;
    });
  }

  Future<void> moveToTrash(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    final now = DateTime.now();
    await db.update(db.notes).replace(
          note.copyWith(
            aiRevision: note.aiRevision + 1,
            aiStatus: AiNoteStatus.dismissed,
            aiError: const Value(null),
            aiPrimaryKind: const Value(null),
            aiPrimaryCategory: const Value(null),
            aiConfidence: const Value(null),
            aiIntentClass: const Value(null),
            aiDecisionReason: const Value(null),
            lastAiProcessedAt: const Value(null),
            isArchived: false,
            trashedAt: Value(now),
            updatedAt: now,
          ),
        );
    await (db.update(db.aiSuggestions)
          ..where(
            (t) => t.sourceNoteId.equals(id) & t.status.equals('pending'),
          ))
        .write(
      AiSuggestionsCompanion(
        trashedAt: Value(now),
        trashedWithSourceNote: const Value(true),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> restoreFromTrash(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    final now = DateTime.now();
    await db.transaction(() async {
      await db.update(db.notes).replace(
            note.copyWith(
              trashedAt: const Value(null),
              updatedAt: now,
            ),
          );
      await (db.update(db.aiSuggestions)
            ..where(
              (t) =>
                  t.sourceNoteId.equals(id) &
                  t.status.equals('pending') &
                  t.trashedWithSourceNote.equals(true),
            ))
          .write(
        AiSuggestionsCompanion(
          noteRevision: Value(note.aiRevision),
          trashedAt: const Value(null),
          trashedWithSourceNote: const Value(false),
          updatedAt: Value(now),
        ),
      );
    });
  }

  Future<int> permanentlyDeleteNote(int id, {bool deleteFiles = true}) async {
    final attachmentPaths = deleteFiles
        ? (await getAttachmentsForNote(id))
            .map((attachment) => attachment.filePath)
            .toList(growable: false)
        : const <String>[];

    var deletedCount = 0;
    await db.transaction(() async {
      await (db.update(db.tasks)..where((t) => t.sourceNoteId.equals(id)))
          .write(const TasksCompanion(sourceNoteId: Value(null)));
      await (db.update(
        db.routineItems,
      )..where((t) => t.sourceNoteId.equals(id)))
          .write(
        const RoutineItemsCompanion(sourceNoteId: Value(null)),
      );
      await (db.delete(db.eventSuggestions)
            ..where((t) => t.sourceNoteId.equals(id)))
          .go();
      await (db.delete(db.aiSuggestions)
            ..where((t) => t.sourceNoteId.equals(id)))
          .go();
      await (db.delete(db.aiJobs)..where((t) => t.noteId.equals(id))).go();
      await (db.delete(db.noteAttachments)..where((t) => t.noteId.equals(id))).go();
      await db.customStatement('DELETE FROM note_editor_states WHERE note_id = ?', [id]);
      deletedCount =
          await (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
    });
    if (deletedCount > 0 && deleteFiles && attachmentPaths.isNotEmpty) {
      await deleteAttachmentFiles(attachmentPaths);
    }
    return deletedCount;
  }

  Future<int> deleteNote(int id, {bool deleteFiles = true}) async {
    final note = await getNoteById(id);
    if (note == null) {
      return 0;
    }
    await moveToTrash(id);
    return 1;
  }

  Future<List<NoteAttachment>> addAttachmentsToNote({
    required int noteId,
    required Iterable<String> attachmentSourcePaths,
    bool touchNote = true,
  }) async {
    final normalizedPaths = _normalizeAttachmentPaths(attachmentSourcePaths);
    if (normalizedPaths.isEmpty) {
      return getAttachmentsForNote(noteId);
    }

    for (final sourcePath in normalizedPaths) {
      final storedPath = await _copyAttachmentToManagedStorage(
        noteId: noteId,
        sourcePath: sourcePath,
      );
      if (storedPath == null) continue;

      await db.into(db.noteAttachments).insert(
            NoteAttachmentsCompanion.insert(
              noteId: noteId,
              filePath: storedPath,
            ),
          );
    }

    if (touchNote) {
      await _touchNote(noteId);
    }

    return getAttachmentsForNote(noteId);
  }

  Future<void> syncAttachments({
    required int noteId,
    required Iterable<int> keptAttachmentIds,
    Iterable<String> newAttachmentSourcePaths = const <String>[],
  }) async {
    final keepIds = keptAttachmentIds.toSet();
    final existingAttachments = await getAttachmentsForNote(noteId);
    final toRemove = existingAttachments
        .where((attachment) => !keepIds.contains(attachment.id))
        .toList(growable: false);
    final normalizedNewPaths =
        _normalizeAttachmentPaths(newAttachmentSourcePaths);

    if (toRemove.isEmpty && normalizedNewPaths.isEmpty) {
      return;
    }

    if (toRemove.isNotEmpty) {
      await (db.delete(db.noteAttachments)
            ..where((t) => t.id.isIn(toRemove.map((item) => item.id))))
          .go();
      await deleteAttachmentFiles(toRemove.map((item) => item.filePath));
    }

    if (normalizedNewPaths.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: noteId,
        attachmentSourcePaths: normalizedNewPaths,
      );
    } else {
      await _touchNote(noteId);
    }
  }

  Future<void> deleteAttachmentFiles(Iterable<String> filePaths) async {
    for (final filePath in filePaths) {
      if (filePath.trim().isEmpty) continue;
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> replaceManualOrder(List<int> orderedIds) async {
    await db.batch((batch) {
      for (var index = 0; index < orderedIds.length; index++) {
        batch.update(
          db.notes,
          NotesCompanion(manualOrder: Value(index)),
          where: (table) => table.id.equals(orderedIds[index]),
        );
      }
    });
  }

  Future<void> togglePin(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    await db.update(db.notes).replace(
          note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now()),
        );
  }

  Future<void> archiveNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    await db.update(db.notes).replace(
          note.copyWith(
            isArchived: true,
            trashedAt: const Value(null),
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<void> restoreArchivedNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    await db.update(db.notes).replace(
          note.copyWith(
            isArchived: false,
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<void> toggleArchive(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    if (note.isArchived) {
      await restoreArchivedNote(id);
      return;
    }
    await archiveNote(id);
  }

  Future<int> duplicateNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) throw Exception('Note not found');
    final attachments = await getAttachmentsForNote(id);
    final now = DateTime.now();
    final order = await _nextManualOrder();
    final duplicateId = await db.into(db.notes).insert(NotesCompanion.insert(
          title: '${note.title} (copy)',
          originalText: note.originalText,
          refinedText: Value(note.refinedText),
          aiStatus: Value(note.aiStatus),
          aiError: Value(note.aiError),
          aiRevision: Value(note.aiRevision),
          aiPrimaryKind: Value(note.aiPrimaryKind),
          aiPrimaryCategory: Value(note.aiPrimaryCategory),
          aiConfidence: Value(note.aiConfidence),
          aiIntentClass: Value(note.aiIntentClass),
          aiDecisionReason: Value(note.aiDecisionReason),
          lastAiProcessedAt: Value(note.lastAiProcessedAt),
          createdAt: Value(now),
          updatedAt: Value(now),
          tags: Value(encodeStoredLabels(labelsForNote(note))),
          manualOrder: Value(order),
          isPinned: Value(note.isPinned),
          isArchived: const Value(false),
          trashedAt: const Value(null),
          colorIndex: Value(note.colorIndex),
          isChecklist: Value(note.isChecklist),
        ));
    if (attachments.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: duplicateId,
        attachmentSourcePaths: attachments.map((item) => item.filePath),
        touchNote: false,
      );
    }
    return duplicateId;
  }

  Future<void> mergeTags(int noteId, Iterable<String> tags) {
    return assignLabelsToNote(noteId, tags);
  }

  Future<int> _nextManualOrder() async {
    final maxExpr = db.notes.manualOrder.max();
    final query = db.selectOnly(db.notes)..addColumns([maxExpr]);
    final row = await query.getSingleOrNull();
    final currentMax = row?.read(maxExpr);
    return (currentMax ?? -1) + 1;
  }

  Future<void> _touchNote(int noteId) async {
    final note = await getNoteById(noteId);
    if (note == null) return;
    await db.update(db.notes).replace(note.copyWith(updatedAt: DateTime.now()));
  }

  Future<void> _writeLabelsToNote(Note note, Iterable<String> labels) async {
    final encoded = encodeStoredLabels(labels);
    await db.update(db.notes).replace(
          note.copyWith(
            tags: Value(encoded),
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<String?> _findLabelIgnoreCase(String label) async {
    final rows = await db.select(db.labels).get();
    for (final row in rows) {
      if (row.name.toLowerCase() == label.toLowerCase()) {
        return row.name;
      }
    }
    return null;
  }

  SimpleSelectStatement<$NotesTable, Note> _orderedNotesQuery({
    required Expression<bool> Function($NotesTable table) filter,
  }) {
    return db.select(db.notes)
      ..where(filter)
      ..orderBy([
        (t) => OrderingTerm.desc(t.isPinned),
        (t) => OrderingTerm.asc(t.manualOrder),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
  }

  Future<String?> _copyAttachmentToManagedStorage({
    required int noteId,
    required String sourcePath,
  }) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      return null;
    }

    final attachmentsRoot = await _attachmentsDirectoryResolver();
    if (!await attachmentsRoot.exists()) {
      await attachmentsRoot.create(recursive: true);
    }

    final noteDirectory =
        Directory(p.join(attachmentsRoot.path, 'note_$noteId'));
    if (!await noteDirectory.exists()) {
      await noteDirectory.create(recursive: true);
    }

    final sanitizedName = _sanitizeAttachmentFileName(p.basename(sourcePath));
    final destinationPath = p.join(
      noteDirectory.path,
      '${DateTime.now().microsecondsSinceEpoch}_$sanitizedName',
    );
    final copiedFile = await sourceFile.copy(destinationPath);
    return copiedFile.path;
  }

  List<String> _normalizeAttachmentPaths(
      Iterable<String> attachmentSourcePaths) {
    return attachmentSourcePaths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  String _sanitizeAttachmentFileName(String fileName) {
    return fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
  }

  String _escapeSqlLike(String value) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  bool _visibleRowListsEqualForSortMode(
    List<VisibleNoteRow> previous,
    List<VisibleNoteRow> next,
    NotesSortMode sortMode,
  ) {
    if (identical(previous, next)) {
      return true;
    }
    if (previous.length != next.length) {
      return false;
    }
    for (var index = 0; index < previous.length; index++) {
      final a = previous[index];
      final b = next[index];
      if (a.id != b.id || a.isPinned != b.isPinned) {
        return false;
      }
      final sortFieldMatches = switch (sortMode) {
        NotesSortMode.modified => a.updatedAt == b.updatedAt,
        NotesSortMode.created => a.createdAt == b.createdAt,
        NotesSortMode.manual => a.manualOrder == b.manualOrder,
      };
      if (!sortFieldMatches) {
        return false;
      }
    }
    return true;
  }
}

Future<Directory> _defaultNoteAttachmentsDirectory() async {
  final documentsDirectory = await getApplicationDocumentsDirectory();
  return Directory(p.join(documentsDirectory.path, 'note_attachments'));
}
