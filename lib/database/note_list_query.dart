import 'package:flutter/foundation.dart';

enum NotesSortMode {
  modified,
  created,
  manual,
}

@immutable
class NotesListQuery {
  const NotesListQuery({
    required this.sortMode,
    this.searchQuery = '',
    this.selectedLabel,
    this.pageSize = 80,
  });

  final NotesSortMode sortMode;
  final String searchQuery;
  final String? selectedLabel;
  final int pageSize;

  NotesListQuery normalized() {
    return NotesListQuery(
      sortMode: sortMode,
      searchQuery: searchQuery.trim(),
      selectedLabel: selectedLabel?.trim(),
      pageSize: pageSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotesListQuery &&
          other.sortMode == sortMode &&
          other.searchQuery == searchQuery &&
          other.selectedLabel == selectedLabel &&
          other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(
        sortMode,
        searchQuery,
        selectedLabel,
        pageSize,
      );
}

@immutable
class VisibleNoteRow {
  const VisibleNoteRow({
    required this.id,
    required this.title,
    required this.originalText,
    required this.refinedText,
    required this.tags,
    required this.aiStatus,
    required this.colorIndex,
    required this.isChecklist,
    required this.isPinned,
    required this.manualOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final String originalText;
  final String? refinedText;
  final String? tags;
  final String aiStatus;
  final int? colorIndex;
  final bool isChecklist;
  final bool isPinned;
  final int manualOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisibleNoteRow &&
          other.id == id &&
          other.title == title &&
          other.originalText == originalText &&
          other.refinedText == refinedText &&
          other.tags == tags &&
          other.aiStatus == aiStatus &&
          other.colorIndex == colorIndex &&
          other.isChecklist == isChecklist &&
          other.isPinned == isPinned &&
          other.manualOrder == manualOrder &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        originalText,
        refinedText,
        tags,
        aiStatus,
        colorIndex,
        isChecklist,
        isPinned,
        manualOrder,
        createdAt,
        updatedAt,
      );
}

@immutable
class NoteListPageCursor {
  const NoteListPageCursor({
    required this.sortMode,
    required this.isPinned,
    required this.noteId,
    this.updatedAt,
    this.createdAt,
    this.manualOrder,
  });

  final NotesSortMode sortMode;
  final bool isPinned;
  final int noteId;
  final DateTime? updatedAt;
  final DateTime? createdAt;
  final int? manualOrder;
}

@immutable
class NoteIdPage {
  const NoteIdPage({
    required this.rows,
    required this.hasMore,
    this.nextCursor,
  });

  final List<VisibleNoteRow> rows;
  final bool hasMore;
  final NoteListPageCursor? nextCursor;
}
