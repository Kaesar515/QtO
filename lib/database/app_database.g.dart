// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $NotesTable extends Notes with TableInfo<$NotesTable, Note> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 255),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _originalTextMeta =
      const VerificationMeta('originalText');
  @override
  late final GeneratedColumn<String> originalText = GeneratedColumn<String>(
      'original_text', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _refinedTextMeta =
      const VerificationMeta('refinedText');
  @override
  late final GeneratedColumn<String> refinedText = GeneratedColumn<String>(
      'refined_text', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiStatusMeta =
      const VerificationMeta('aiStatus');
  @override
  late final GeneratedColumn<String> aiStatus = GeneratedColumn<String>(
      'ai_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('queued'));
  static const VerificationMeta _aiErrorMeta =
      const VerificationMeta('aiError');
  @override
  late final GeneratedColumn<String> aiError = GeneratedColumn<String>(
      'ai_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
      'tags', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, title, originalText, refinedText, aiStatus, aiError, createdAt, tags];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(Insertable<Note> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('original_text')) {
      context.handle(
          _originalTextMeta,
          originalText.isAcceptableOrUnknown(
              data['original_text']!, _originalTextMeta));
    } else if (isInserting) {
      context.missing(_originalTextMeta);
    }
    if (data.containsKey('refined_text')) {
      context.handle(
          _refinedTextMeta,
          refinedText.isAcceptableOrUnknown(
              data['refined_text']!, _refinedTextMeta));
    }
    if (data.containsKey('ai_status')) {
      context.handle(_aiStatusMeta,
          aiStatus.isAcceptableOrUnknown(data['ai_status']!, _aiStatusMeta));
    }
    if (data.containsKey('ai_error')) {
      context.handle(_aiErrorMeta,
          aiError.isAcceptableOrUnknown(data['ai_error']!, _aiErrorMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('tags')) {
      context.handle(
          _tagsMeta, tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Note map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Note(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      originalText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}original_text'])!,
      refinedText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}refined_text']),
      aiStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_status'])!,
      aiError: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_error']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      tags: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tags']),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class Note extends DataClass implements Insertable<Note> {
  final int id;
  final String title;
  final String originalText;
  final String? refinedText;
  final String aiStatus;
  final String? aiError;
  final DateTime createdAt;
  final String? tags;
  const Note(
      {required this.id,
      required this.title,
      required this.originalText,
      this.refinedText,
      required this.aiStatus,
      this.aiError,
      required this.createdAt,
      this.tags});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['original_text'] = Variable<String>(originalText);
    if (!nullToAbsent || refinedText != null) {
      map['refined_text'] = Variable<String>(refinedText);
    }
    map['ai_status'] = Variable<String>(aiStatus);
    if (!nullToAbsent || aiError != null) {
      map['ai_error'] = Variable<String>(aiError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || tags != null) {
      map['tags'] = Variable<String>(tags);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      title: Value(title),
      originalText: Value(originalText),
      refinedText: refinedText == null && nullToAbsent
          ? const Value.absent()
          : Value(refinedText),
      aiStatus: Value(aiStatus),
      aiError:
          aiError == null && nullToAbsent ? const Value.absent() : Value(aiError),
      createdAt: Value(createdAt),
      tags: tags == null && nullToAbsent ? const Value.absent() : Value(tags),
    );
  }

  factory Note.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Note(
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      originalText: serializer.fromJson<String>(json['originalText']),
      refinedText: serializer.fromJson<String?>(json['refinedText']),
      aiStatus: serializer.fromJson<String>(json['aiStatus']),
      aiError: serializer.fromJson<String?>(json['aiError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      tags: serializer.fromJson<String?>(json['tags']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'originalText': serializer.toJson<String>(originalText),
      'refinedText': serializer.toJson<String?>(refinedText),
      'aiStatus': serializer.toJson<String>(aiStatus),
      'aiError': serializer.toJson<String?>(aiError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'tags': serializer.toJson<String?>(tags),
    };
  }

  Note copyWith(
          {int? id,
          String? title,
          String? originalText,
          Value<String?> refinedText = const Value.absent(),
          String? aiStatus,
          Value<String?> aiError = const Value.absent(),
          DateTime? createdAt,
          Value<String?> tags = const Value.absent()}) =>
      Note(
        id: id ?? this.id,
        title: title ?? this.title,
        originalText: originalText ?? this.originalText,
        refinedText: refinedText.present ? refinedText.value : this.refinedText,
        aiStatus: aiStatus ?? this.aiStatus,
        aiError: aiError.present ? aiError.value : this.aiError,
        createdAt: createdAt ?? this.createdAt,
        tags: tags.present ? tags.value : this.tags,
      );
  Note copyWithCompanion(NotesCompanion data) {
    return Note(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      originalText: data.originalText.present
          ? data.originalText.value
          : this.originalText,
      refinedText:
          data.refinedText.present ? data.refinedText.value : this.refinedText,
      aiStatus: data.aiStatus.present ? data.aiStatus.value : this.aiStatus,
      aiError: data.aiError.present ? data.aiError.value : this.aiError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      tags: data.tags.present ? data.tags.value : this.tags,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Note(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('originalText: $originalText, ')
          ..write('refinedText: $refinedText, ')
          ..write('aiStatus: $aiStatus, ')
          ..write('aiError: $aiError, ')
          ..write('createdAt: $createdAt, ')
          ..write('tags: $tags')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(
          id, title, originalText, refinedText, aiStatus, aiError, createdAt, tags);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Note &&
          other.id == this.id &&
          other.title == this.title &&
          other.originalText == this.originalText &&
          other.refinedText == this.refinedText &&
          other.aiStatus == this.aiStatus &&
          other.aiError == this.aiError &&
          other.createdAt == this.createdAt &&
          other.tags == this.tags);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<int> id;
  final Value<String> title;
  final Value<String> originalText;
  final Value<String?> refinedText;
  final Value<String> aiStatus;
  final Value<String?> aiError;
  final Value<DateTime> createdAt;
  final Value<String?> tags;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.originalText = const Value.absent(),
    this.refinedText = const Value.absent(),
    this.aiStatus = const Value.absent(),
    this.aiError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.tags = const Value.absent(),
  });
  NotesCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    required String originalText,
    this.refinedText = const Value.absent(),
    this.aiStatus = const Value.absent(),
    this.aiError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.tags = const Value.absent(),
  })  : title = Value(title),
        originalText = Value(originalText);
  static Insertable<Note> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<String>? originalText,
    Expression<String>? refinedText,
    Expression<String>? aiStatus,
    Expression<String>? aiError,
    Expression<DateTime>? createdAt,
    Expression<String>? tags,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (originalText != null) 'original_text': originalText,
      if (refinedText != null) 'refined_text': refinedText,
      if (aiStatus != null) 'ai_status': aiStatus,
      if (aiError != null) 'ai_error': aiError,
      if (createdAt != null) 'created_at': createdAt,
      if (tags != null) 'tags': tags,
    });
  }

  NotesCompanion copyWith(
      {Value<int>? id,
      Value<String>? title,
      Value<String>? originalText,
      Value<String?>? refinedText,
      Value<String>? aiStatus,
      Value<String?>? aiError,
      Value<DateTime>? createdAt,
      Value<String?>? tags}) {
    return NotesCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      originalText: originalText ?? this.originalText,
      refinedText: refinedText ?? this.refinedText,
      aiStatus: aiStatus ?? this.aiStatus,
      aiError: aiError ?? this.aiError,
      createdAt: createdAt ?? this.createdAt,
      tags: tags ?? this.tags,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (originalText.present) {
      map['original_text'] = Variable<String>(originalText.value);
    }
    if (refinedText.present) {
      map['refined_text'] = Variable<String>(refinedText.value);
    }
    if (aiStatus.present) {
      map['ai_status'] = Variable<String>(aiStatus.value);
    }
    if (aiError.present) {
      map['ai_error'] = Variable<String>(aiError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('originalText: $originalText, ')
          ..write('refinedText: $refinedText, ')
          ..write('aiStatus: $aiStatus, ')
          ..write('aiError: $aiError, ')
          ..write('createdAt: $createdAt, ')
          ..write('tags: $tags')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NotesTable notes = $NotesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [notes];
}

typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  required String title,
  required String originalText,
  Value<String?> refinedText,
  Value<String> aiStatus,
  Value<String?> aiError,
  Value<DateTime> createdAt,
  Value<String?> tags,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<String> originalText,
  Value<String?> refinedText,
  Value<String> aiStatus,
  Value<String?> aiError,
  Value<DateTime> createdAt,
  Value<String?> tags,
});

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get originalText => $composableBuilder(
      column: $table.originalText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get refinedText => $composableBuilder(
      column: $table.refinedText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiStatus => $composableBuilder(
      column: $table.aiStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiError => $composableBuilder(
      column: $table.aiError, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnFilters(column));
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get originalText => $composableBuilder(
      column: $table.originalText,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get refinedText => $composableBuilder(
      column: $table.refinedText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiStatus => $composableBuilder(
      column: $table.aiStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiError => $composableBuilder(
      column: $table.aiError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnOrderings(column));
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get originalText => $composableBuilder(
      column: $table.originalText, builder: (column) => column);

  GeneratedColumn<String> get refinedText => $composableBuilder(
      column: $table.refinedText, builder: (column) => column);

  GeneratedColumn<String> get aiStatus =>
      $composableBuilder(column: $table.aiStatus, builder: (column) => column);

  GeneratedColumn<String> get aiError =>
      $composableBuilder(column: $table.aiError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);
}

class $$NotesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NotesTable,
    Note,
    $$NotesTableFilterComposer,
    $$NotesTableOrderingComposer,
    $$NotesTableAnnotationComposer,
    $$NotesTableCreateCompanionBuilder,
    $$NotesTableUpdateCompanionBuilder,
    (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
    Note,
    PrefetchHooks Function()> {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> originalText = const Value.absent(),
            Value<String?> refinedText = const Value.absent(),
            Value<String> aiStatus = const Value.absent(),
            Value<String?> aiError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String?> tags = const Value.absent(),
          }) =>
              NotesCompanion(
            id: id,
            title: title,
            originalText: originalText,
            refinedText: refinedText,
            aiStatus: aiStatus,
            aiError: aiError,
            createdAt: createdAt,
            tags: tags,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String title,
            required String originalText,
            Value<String?> refinedText = const Value.absent(),
            Value<String> aiStatus = const Value.absent(),
            Value<String?> aiError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String?> tags = const Value.absent(),
          }) =>
              NotesCompanion.insert(
            id: id,
            title: title,
            originalText: originalText,
            refinedText: refinedText,
            aiStatus: aiStatus,
            aiError: aiError,
            createdAt: createdAt,
            tags: tags,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NotesTable,
    Note,
    $$NotesTableFilterComposer,
    $$NotesTableOrderingComposer,
    $$NotesTableAnnotationComposer,
    $$NotesTableCreateCompanionBuilder,
    $$NotesTableUpdateCompanionBuilder,
    (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
    Note,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
}
