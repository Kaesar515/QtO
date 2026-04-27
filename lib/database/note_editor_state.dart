import 'dart:convert';

enum NoteBodySize {
  small('small', 0.9),
  normal('normal', 1.0),
  medium('medium', 1.1),
  large('large', 1.25);

  const NoteBodySize(this.value, this.scaleFactor);

  final String value;
  final double scaleFactor;

  static NoteBodySize fromValue(String? raw) {
    return NoteBodySize.values.firstWhere(
      (item) => item.value == raw,
      orElse: () => NoteBodySize.normal,
    );
  }
}

class NoteInlineStyle {
  const NoteInlineStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
  });

  final bool bold;
  final bool italic;
  final bool underline;

  bool get hasFormatting => bold || italic || underline;

  NoteInlineStyle copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
  }) {
    return NoteInlineStyle(
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'bold': bold,
      'italic': italic,
      'underline': underline,
    };
  }

  static NoteInlineStyle fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const NoteInlineStyle();
    }
    return NoteInlineStyle(
      bold: json['bold'] == true,
      italic: json['italic'] == true,
      underline: json['underline'] == true,
    );
  }

  static String? encode(NoteInlineStyle style) {
    if (!style.hasFormatting) {
      return null;
    }
    return jsonEncode(style.toJson());
  }

  static NoteInlineStyle decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const NoteInlineStyle();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return fromJson(decoded);
      }
    } catch (_) {
      return const NoteInlineStyle();
    }
    return const NoteInlineStyle();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoteInlineStyle &&
          bold == other.bold &&
          italic == other.italic &&
          underline == other.underline;

  @override
  int get hashCode => Object.hash(bold, italic, underline);
}

class NoteInlineStyleRange {
  const NoteInlineStyleRange({
    required this.start,
    required this.end,
    required this.style,
  });

  final int start;
  final int end;
  final NoteInlineStyle style;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'start': start,
      'end': end,
      'style': style.toJson(),
    };
  }

  static NoteInlineStyleRange? fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return null;
    }
    final start = json['start'];
    final end = json['end'];
    if (start is! int || end is! int || end <= start) {
      return null;
    }
    final styleRaw = json['style'];
    final style = styleRaw is Map<String, dynamic>
        ? NoteInlineStyle.fromJson(styleRaw)
        : const NoteInlineStyle();
    if (!style.hasFormatting) {
      return null;
    }
    return NoteInlineStyleRange(
      start: start,
      end: end,
      style: style,
    );
  }

  static String? encodeAll(List<NoteInlineStyleRange> ranges) {
    if (ranges.isEmpty) {
      return null;
    }
    return jsonEncode(
      ranges.map((item) => item.toJson()).toList(growable: false),
    );
  }

  static List<NoteInlineStyleRange> decodeAll(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const <NoteInlineStyleRange>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <NoteInlineStyleRange>[];
      }
      final ranges = <NoteInlineStyleRange>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) {
          continue;
        }
        final parsed = fromJson(item);
        if (parsed != null) {
          ranges.add(parsed);
        }
      }
      ranges.sort((a, b) => a.start.compareTo(b.start));
      return ranges;
    } catch (_) {
      return const <NoteInlineStyleRange>[];
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoteInlineStyleRange &&
          start == other.start &&
          end == other.end &&
          style == other.style;

  @override
  int get hashCode => Object.hash(start, end, style);
}

class NoteEditorTextState {
  const NoteEditorTextState({
    this.bodySize = NoteBodySize.normal,
    this.styleRanges = const <NoteInlineStyleRange>[],
    this.typingStyle = const NoteInlineStyle(),
  });

  final NoteBodySize bodySize;
  final List<NoteInlineStyleRange> styleRanges;
  final NoteInlineStyle typingStyle;

  bool get isDefault =>
      bodySize == NoteBodySize.normal &&
      styleRanges.isEmpty &&
      !typingStyle.hasFormatting;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoteEditorTextState &&
          bodySize == other.bodySize &&
          _listEquals(styleRanges, other.styleRanges) &&
          typingStyle == other.typingStyle;

  @override
  int get hashCode => Object.hash(
        bodySize,
        Object.hashAll(styleRanges),
        typingStyle,
      );
}

class NoteEditorStateRecord {
  const NoteEditorStateRecord({
    required this.original,
    required this.refined,
  });

  final NoteEditorTextState original;
  final NoteEditorTextState refined;

  static const empty = NoteEditorStateRecord(
    original: NoteEditorTextState(),
    refined: NoteEditorTextState(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoteEditorStateRecord &&
          original == other.original &&
          refined == other.refined;

  @override
  int get hashCode => Object.hash(original, refined);
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}
