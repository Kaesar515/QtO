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
      defaultValue: const Constant(AiNoteStatus.queued));
  static const VerificationMeta _aiErrorMeta =
      const VerificationMeta('aiError');
  @override
  late final GeneratedColumn<String> aiError = GeneratedColumn<String>(
      'ai_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiRevisionMeta =
      const VerificationMeta('aiRevision');
  @override
  late final GeneratedColumn<int> aiRevision = GeneratedColumn<int>(
      'ai_revision', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _aiPrimaryKindMeta =
      const VerificationMeta('aiPrimaryKind');
  @override
  late final GeneratedColumn<String> aiPrimaryKind = GeneratedColumn<String>(
      'ai_primary_kind', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiPrimaryCategoryMeta =
      const VerificationMeta('aiPrimaryCategory');
  @override
  late final GeneratedColumn<String> aiPrimaryCategory =
      GeneratedColumn<String>('ai_primary_category', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiConfidenceMeta =
      const VerificationMeta('aiConfidence');
  @override
  late final GeneratedColumn<double> aiConfidence = GeneratedColumn<double>(
      'ai_confidence', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _aiIntentClassMeta =
      const VerificationMeta('aiIntentClass');
  @override
  late final GeneratedColumn<String> aiIntentClass = GeneratedColumn<String>(
      'ai_intent_class', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiDecisionReasonMeta =
      const VerificationMeta('aiDecisionReason');
  @override
  late final GeneratedColumn<String> aiDecisionReason = GeneratedColumn<String>(
      'ai_decision_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _lastAiProcessedAtMeta =
      const VerificationMeta('lastAiProcessedAt');
  @override
  late final GeneratedColumn<DateTime> lastAiProcessedAt =
      GeneratedColumn<DateTime>('last_ai_processed_at', aliasedName, true,
          type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
      'tags', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _manualOrderMeta =
      const VerificationMeta('manualOrder');
  @override
  late final GeneratedColumn<int> manualOrder = GeneratedColumn<int>(
      'manual_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _isPinnedMeta =
      const VerificationMeta('isPinned');
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
      'is_pinned', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_pinned" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isArchivedMeta =
      const VerificationMeta('isArchived');
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
      'is_archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _trashedAtMeta =
      const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
      'trashed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _colorIndexMeta =
      const VerificationMeta('colorIndex');
  @override
  late final GeneratedColumn<int> colorIndex = GeneratedColumn<int>(
      'color_index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isChecklistMeta =
      const VerificationMeta('isChecklist');
  @override
  late final GeneratedColumn<bool> isChecklist = GeneratedColumn<bool>(
      'is_checklist', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_checklist" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        originalText,
        refinedText,
        aiStatus,
        aiError,
        aiRevision,
        aiPrimaryKind,
        aiPrimaryCategory,
        aiConfidence,
        aiIntentClass,
        aiDecisionReason,
        lastAiProcessedAt,
        createdAt,
        updatedAt,
        tags,
        manualOrder,
        isPinned,
        isArchived,
        trashedAt,
        colorIndex,
        isChecklist
      ];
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
    if (data.containsKey('ai_revision')) {
      context.handle(
          _aiRevisionMeta,
          aiRevision.isAcceptableOrUnknown(
              data['ai_revision']!, _aiRevisionMeta));
    }
    if (data.containsKey('ai_primary_kind')) {
      context.handle(
          _aiPrimaryKindMeta,
          aiPrimaryKind.isAcceptableOrUnknown(
              data['ai_primary_kind']!, _aiPrimaryKindMeta));
    }
    if (data.containsKey('ai_primary_category')) {
      context.handle(
          _aiPrimaryCategoryMeta,
          aiPrimaryCategory.isAcceptableOrUnknown(
              data['ai_primary_category']!, _aiPrimaryCategoryMeta));
    }
    if (data.containsKey('ai_confidence')) {
      context.handle(
          _aiConfidenceMeta,
          aiConfidence.isAcceptableOrUnknown(
              data['ai_confidence']!, _aiConfidenceMeta));
    }
    if (data.containsKey('ai_intent_class')) {
      context.handle(
          _aiIntentClassMeta,
          aiIntentClass.isAcceptableOrUnknown(
              data['ai_intent_class']!, _aiIntentClassMeta));
    }
    if (data.containsKey('ai_decision_reason')) {
      context.handle(
          _aiDecisionReasonMeta,
          aiDecisionReason.isAcceptableOrUnknown(
              data['ai_decision_reason']!, _aiDecisionReasonMeta));
    }
    if (data.containsKey('last_ai_processed_at')) {
      context.handle(
          _lastAiProcessedAtMeta,
          lastAiProcessedAt.isAcceptableOrUnknown(
              data['last_ai_processed_at']!, _lastAiProcessedAtMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('tags')) {
      context.handle(
          _tagsMeta, tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta));
    }
    if (data.containsKey('manual_order')) {
      context.handle(
          _manualOrderMeta,
          manualOrder.isAcceptableOrUnknown(
              data['manual_order']!, _manualOrderMeta));
    }
    if (data.containsKey('is_pinned')) {
      context.handle(_isPinnedMeta,
          isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta));
    }
    if (data.containsKey('is_archived')) {
      context.handle(
          _isArchivedMeta,
          isArchived.isAcceptableOrUnknown(
              data['is_archived']!, _isArchivedMeta));
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta,
          trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    if (data.containsKey('color_index')) {
      context.handle(
          _colorIndexMeta,
          colorIndex.isAcceptableOrUnknown(
              data['color_index']!, _colorIndexMeta));
    }
    if (data.containsKey('is_checklist')) {
      context.handle(
          _isChecklistMeta,
          isChecklist.isAcceptableOrUnknown(
              data['is_checklist']!, _isChecklistMeta));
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
      aiRevision: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}ai_revision'])!,
      aiPrimaryKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_primary_kind']),
      aiPrimaryCategory: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}ai_primary_category']),
      aiConfidence: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}ai_confidence']),
      aiIntentClass: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_intent_class']),
      aiDecisionReason: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}ai_decision_reason']),
      lastAiProcessedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}last_ai_processed_at']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      tags: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tags']),
      manualOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}manual_order'])!,
      isPinned: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_pinned'])!,
      isArchived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_archived'])!,
      trashedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
      colorIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}color_index']),
      isChecklist: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_checklist'])!,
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
  final int aiRevision;
  final String? aiPrimaryKind;
  final String? aiPrimaryCategory;
  final double? aiConfidence;
  final String? aiIntentClass;
  final String? aiDecisionReason;
  final DateTime? lastAiProcessedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? tags;
  final int manualOrder;
  final bool isPinned;
  final bool isArchived;
  final DateTime? trashedAt;
  final int? colorIndex;
  final bool isChecklist;
  const Note(
      {required this.id,
      required this.title,
      required this.originalText,
      this.refinedText,
      required this.aiStatus,
      this.aiError,
      required this.aiRevision,
      this.aiPrimaryKind,
      this.aiPrimaryCategory,
      this.aiConfidence,
      this.aiIntentClass,
      this.aiDecisionReason,
      this.lastAiProcessedAt,
      required this.createdAt,
      required this.updatedAt,
      this.tags,
      required this.manualOrder,
      required this.isPinned,
      required this.isArchived,
      this.trashedAt,
      this.colorIndex,
      required this.isChecklist});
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
    map['ai_revision'] = Variable<int>(aiRevision);
    if (!nullToAbsent || aiPrimaryKind != null) {
      map['ai_primary_kind'] = Variable<String>(aiPrimaryKind);
    }
    if (!nullToAbsent || aiPrimaryCategory != null) {
      map['ai_primary_category'] = Variable<String>(aiPrimaryCategory);
    }
    if (!nullToAbsent || aiConfidence != null) {
      map['ai_confidence'] = Variable<double>(aiConfidence);
    }
    if (!nullToAbsent || aiIntentClass != null) {
      map['ai_intent_class'] = Variable<String>(aiIntentClass);
    }
    if (!nullToAbsent || aiDecisionReason != null) {
      map['ai_decision_reason'] = Variable<String>(aiDecisionReason);
    }
    if (!nullToAbsent || lastAiProcessedAt != null) {
      map['last_ai_processed_at'] = Variable<DateTime>(lastAiProcessedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || tags != null) {
      map['tags'] = Variable<String>(tags);
    }
    map['manual_order'] = Variable<int>(manualOrder);
    map['is_pinned'] = Variable<bool>(isPinned);
    map['is_archived'] = Variable<bool>(isArchived);
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    if (!nullToAbsent || colorIndex != null) {
      map['color_index'] = Variable<int>(colorIndex);
    }
    map['is_checklist'] = Variable<bool>(isChecklist);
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
      aiError: aiError == null && nullToAbsent
          ? const Value.absent()
          : Value(aiError),
      aiRevision: Value(aiRevision),
      aiPrimaryKind: aiPrimaryKind == null && nullToAbsent
          ? const Value.absent()
          : Value(aiPrimaryKind),
      aiPrimaryCategory: aiPrimaryCategory == null && nullToAbsent
          ? const Value.absent()
          : Value(aiPrimaryCategory),
      aiConfidence: aiConfidence == null && nullToAbsent
          ? const Value.absent()
          : Value(aiConfidence),
      aiIntentClass: aiIntentClass == null && nullToAbsent
          ? const Value.absent()
          : Value(aiIntentClass),
      aiDecisionReason: aiDecisionReason == null && nullToAbsent
          ? const Value.absent()
          : Value(aiDecisionReason),
      lastAiProcessedAt: lastAiProcessedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAiProcessedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      tags: tags == null && nullToAbsent ? const Value.absent() : Value(tags),
      manualOrder: Value(manualOrder),
      isPinned: Value(isPinned),
      isArchived: Value(isArchived),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      colorIndex: colorIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(colorIndex),
      isChecklist: Value(isChecklist),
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
      aiRevision: serializer.fromJson<int>(json['aiRevision']),
      aiPrimaryKind: serializer.fromJson<String?>(json['aiPrimaryKind']),
      aiPrimaryCategory:
          serializer.fromJson<String?>(json['aiPrimaryCategory']),
      aiConfidence: serializer.fromJson<double?>(json['aiConfidence']),
      aiIntentClass: serializer.fromJson<String?>(json['aiIntentClass']),
      aiDecisionReason: serializer.fromJson<String?>(json['aiDecisionReason']),
      lastAiProcessedAt:
          serializer.fromJson<DateTime?>(json['lastAiProcessedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      tags: serializer.fromJson<String?>(json['tags']),
      manualOrder: serializer.fromJson<int>(json['manualOrder']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      colorIndex: serializer.fromJson<int?>(json['colorIndex']),
      isChecklist: serializer.fromJson<bool>(json['isChecklist']),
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
      'aiRevision': serializer.toJson<int>(aiRevision),
      'aiPrimaryKind': serializer.toJson<String?>(aiPrimaryKind),
      'aiPrimaryCategory': serializer.toJson<String?>(aiPrimaryCategory),
      'aiConfidence': serializer.toJson<double?>(aiConfidence),
      'aiIntentClass': serializer.toJson<String?>(aiIntentClass),
      'aiDecisionReason': serializer.toJson<String?>(aiDecisionReason),
      'lastAiProcessedAt': serializer.toJson<DateTime?>(lastAiProcessedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'tags': serializer.toJson<String?>(tags),
      'manualOrder': serializer.toJson<int>(manualOrder),
      'isPinned': serializer.toJson<bool>(isPinned),
      'isArchived': serializer.toJson<bool>(isArchived),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'colorIndex': serializer.toJson<int?>(colorIndex),
      'isChecklist': serializer.toJson<bool>(isChecklist),
    };
  }

  Note copyWith(
          {int? id,
          String? title,
          String? originalText,
          Value<String?> refinedText = const Value.absent(),
          String? aiStatus,
          Value<String?> aiError = const Value.absent(),
          int? aiRevision,
          Value<String?> aiPrimaryKind = const Value.absent(),
          Value<String?> aiPrimaryCategory = const Value.absent(),
          Value<double?> aiConfidence = const Value.absent(),
          Value<String?> aiIntentClass = const Value.absent(),
          Value<String?> aiDecisionReason = const Value.absent(),
          Value<DateTime?> lastAiProcessedAt = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt,
          Value<String?> tags = const Value.absent(),
          int? manualOrder,
          bool? isPinned,
          bool? isArchived,
          Value<DateTime?> trashedAt = const Value.absent(),
          Value<int?> colorIndex = const Value.absent(),
          bool? isChecklist}) =>
      Note(
        id: id ?? this.id,
        title: title ?? this.title,
        originalText: originalText ?? this.originalText,
        refinedText: refinedText.present ? refinedText.value : this.refinedText,
        aiStatus: aiStatus ?? this.aiStatus,
        aiError: aiError.present ? aiError.value : this.aiError,
        aiRevision: aiRevision ?? this.aiRevision,
        aiPrimaryKind:
            aiPrimaryKind.present ? aiPrimaryKind.value : this.aiPrimaryKind,
        aiPrimaryCategory: aiPrimaryCategory.present
            ? aiPrimaryCategory.value
            : this.aiPrimaryCategory,
        aiConfidence:
            aiConfidence.present ? aiConfidence.value : this.aiConfidence,
        aiIntentClass:
            aiIntentClass.present ? aiIntentClass.value : this.aiIntentClass,
        aiDecisionReason: aiDecisionReason.present
            ? aiDecisionReason.value
            : this.aiDecisionReason,
        lastAiProcessedAt: lastAiProcessedAt.present
            ? lastAiProcessedAt.value
            : this.lastAiProcessedAt,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        tags: tags.present ? tags.value : this.tags,
        manualOrder: manualOrder ?? this.manualOrder,
        isPinned: isPinned ?? this.isPinned,
        isArchived: isArchived ?? this.isArchived,
        trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
        colorIndex: colorIndex.present ? colorIndex.value : this.colorIndex,
        isChecklist: isChecklist ?? this.isChecklist,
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
      aiRevision:
          data.aiRevision.present ? data.aiRevision.value : this.aiRevision,
      aiPrimaryKind: data.aiPrimaryKind.present
          ? data.aiPrimaryKind.value
          : this.aiPrimaryKind,
      aiPrimaryCategory: data.aiPrimaryCategory.present
          ? data.aiPrimaryCategory.value
          : this.aiPrimaryCategory,
      aiConfidence: data.aiConfidence.present
          ? data.aiConfidence.value
          : this.aiConfidence,
      aiIntentClass: data.aiIntentClass.present
          ? data.aiIntentClass.value
          : this.aiIntentClass,
      aiDecisionReason: data.aiDecisionReason.present
          ? data.aiDecisionReason.value
          : this.aiDecisionReason,
      lastAiProcessedAt: data.lastAiProcessedAt.present
          ? data.lastAiProcessedAt.value
          : this.lastAiProcessedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      tags: data.tags.present ? data.tags.value : this.tags,
      manualOrder:
          data.manualOrder.present ? data.manualOrder.value : this.manualOrder,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      isArchived:
          data.isArchived.present ? data.isArchived.value : this.isArchived,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      colorIndex:
          data.colorIndex.present ? data.colorIndex.value : this.colorIndex,
      isChecklist:
          data.isChecklist.present ? data.isChecklist.value : this.isChecklist,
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
          ..write('aiRevision: $aiRevision, ')
          ..write('aiPrimaryKind: $aiPrimaryKind, ')
          ..write('aiPrimaryCategory: $aiPrimaryCategory, ')
          ..write('aiConfidence: $aiConfidence, ')
          ..write('aiIntentClass: $aiIntentClass, ')
          ..write('aiDecisionReason: $aiDecisionReason, ')
          ..write('lastAiProcessedAt: $lastAiProcessedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('tags: $tags, ')
          ..write('manualOrder: $manualOrder, ')
          ..write('isPinned: $isPinned, ')
          ..write('isArchived: $isArchived, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('colorIndex: $colorIndex, ')
          ..write('isChecklist: $isChecklist')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        title,
        originalText,
        refinedText,
        aiStatus,
        aiError,
        aiRevision,
        aiPrimaryKind,
        aiPrimaryCategory,
        aiConfidence,
        aiIntentClass,
        aiDecisionReason,
        lastAiProcessedAt,
        createdAt,
        updatedAt,
        tags,
        manualOrder,
        isPinned,
        isArchived,
        trashedAt,
        colorIndex,
        isChecklist
      ]);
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
          other.aiRevision == this.aiRevision &&
          other.aiPrimaryKind == this.aiPrimaryKind &&
          other.aiPrimaryCategory == this.aiPrimaryCategory &&
          other.aiConfidence == this.aiConfidence &&
          other.aiIntentClass == this.aiIntentClass &&
          other.aiDecisionReason == this.aiDecisionReason &&
          other.lastAiProcessedAt == this.lastAiProcessedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.tags == this.tags &&
          other.manualOrder == this.manualOrder &&
          other.isPinned == this.isPinned &&
          other.isArchived == this.isArchived &&
          other.trashedAt == this.trashedAt &&
          other.colorIndex == this.colorIndex &&
          other.isChecklist == this.isChecklist);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<int> id;
  final Value<String> title;
  final Value<String> originalText;
  final Value<String?> refinedText;
  final Value<String> aiStatus;
  final Value<String?> aiError;
  final Value<int> aiRevision;
  final Value<String?> aiPrimaryKind;
  final Value<String?> aiPrimaryCategory;
  final Value<double?> aiConfidence;
  final Value<String?> aiIntentClass;
  final Value<String?> aiDecisionReason;
  final Value<DateTime?> lastAiProcessedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String?> tags;
  final Value<int> manualOrder;
  final Value<bool> isPinned;
  final Value<bool> isArchived;
  final Value<DateTime?> trashedAt;
  final Value<int?> colorIndex;
  final Value<bool> isChecklist;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.originalText = const Value.absent(),
    this.refinedText = const Value.absent(),
    this.aiStatus = const Value.absent(),
    this.aiError = const Value.absent(),
    this.aiRevision = const Value.absent(),
    this.aiPrimaryKind = const Value.absent(),
    this.aiPrimaryCategory = const Value.absent(),
    this.aiConfidence = const Value.absent(),
    this.aiIntentClass = const Value.absent(),
    this.aiDecisionReason = const Value.absent(),
    this.lastAiProcessedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.tags = const Value.absent(),
    this.manualOrder = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.colorIndex = const Value.absent(),
    this.isChecklist = const Value.absent(),
  });
  NotesCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    required String originalText,
    this.refinedText = const Value.absent(),
    this.aiStatus = const Value.absent(),
    this.aiError = const Value.absent(),
    this.aiRevision = const Value.absent(),
    this.aiPrimaryKind = const Value.absent(),
    this.aiPrimaryCategory = const Value.absent(),
    this.aiConfidence = const Value.absent(),
    this.aiIntentClass = const Value.absent(),
    this.aiDecisionReason = const Value.absent(),
    this.lastAiProcessedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.tags = const Value.absent(),
    this.manualOrder = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.colorIndex = const Value.absent(),
    this.isChecklist = const Value.absent(),
  })  : title = Value(title),
        originalText = Value(originalText);
  static Insertable<Note> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<String>? originalText,
    Expression<String>? refinedText,
    Expression<String>? aiStatus,
    Expression<String>? aiError,
    Expression<int>? aiRevision,
    Expression<String>? aiPrimaryKind,
    Expression<String>? aiPrimaryCategory,
    Expression<double>? aiConfidence,
    Expression<String>? aiIntentClass,
    Expression<String>? aiDecisionReason,
    Expression<DateTime>? lastAiProcessedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? tags,
    Expression<int>? manualOrder,
    Expression<bool>? isPinned,
    Expression<bool>? isArchived,
    Expression<DateTime>? trashedAt,
    Expression<int>? colorIndex,
    Expression<bool>? isChecklist,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (originalText != null) 'original_text': originalText,
      if (refinedText != null) 'refined_text': refinedText,
      if (aiStatus != null) 'ai_status': aiStatus,
      if (aiError != null) 'ai_error': aiError,
      if (aiRevision != null) 'ai_revision': aiRevision,
      if (aiPrimaryKind != null) 'ai_primary_kind': aiPrimaryKind,
      if (aiPrimaryCategory != null) 'ai_primary_category': aiPrimaryCategory,
      if (aiConfidence != null) 'ai_confidence': aiConfidence,
      if (aiIntentClass != null) 'ai_intent_class': aiIntentClass,
      if (aiDecisionReason != null) 'ai_decision_reason': aiDecisionReason,
      if (lastAiProcessedAt != null) 'last_ai_processed_at': lastAiProcessedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (tags != null) 'tags': tags,
      if (manualOrder != null) 'manual_order': manualOrder,
      if (isPinned != null) 'is_pinned': isPinned,
      if (isArchived != null) 'is_archived': isArchived,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (colorIndex != null) 'color_index': colorIndex,
      if (isChecklist != null) 'is_checklist': isChecklist,
    });
  }

  NotesCompanion copyWith(
      {Value<int>? id,
      Value<String>? title,
      Value<String>? originalText,
      Value<String?>? refinedText,
      Value<String>? aiStatus,
      Value<String?>? aiError,
      Value<int>? aiRevision,
      Value<String?>? aiPrimaryKind,
      Value<String?>? aiPrimaryCategory,
      Value<double?>? aiConfidence,
      Value<String?>? aiIntentClass,
      Value<String?>? aiDecisionReason,
      Value<DateTime?>? lastAiProcessedAt,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<String?>? tags,
      Value<int>? manualOrder,
      Value<bool>? isPinned,
      Value<bool>? isArchived,
      Value<DateTime?>? trashedAt,
      Value<int?>? colorIndex,
      Value<bool>? isChecklist}) {
    return NotesCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      originalText: originalText ?? this.originalText,
      refinedText: refinedText ?? this.refinedText,
      aiStatus: aiStatus ?? this.aiStatus,
      aiError: aiError ?? this.aiError,
      aiRevision: aiRevision ?? this.aiRevision,
      aiPrimaryKind: aiPrimaryKind ?? this.aiPrimaryKind,
      aiPrimaryCategory: aiPrimaryCategory ?? this.aiPrimaryCategory,
      aiConfidence: aiConfidence ?? this.aiConfidence,
      aiIntentClass: aiIntentClass ?? this.aiIntentClass,
      aiDecisionReason: aiDecisionReason ?? this.aiDecisionReason,
      lastAiProcessedAt: lastAiProcessedAt ?? this.lastAiProcessedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      tags: tags ?? this.tags,
      manualOrder: manualOrder ?? this.manualOrder,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      trashedAt: trashedAt ?? this.trashedAt,
      colorIndex: colorIndex ?? this.colorIndex,
      isChecklist: isChecklist ?? this.isChecklist,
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
    if (aiRevision.present) {
      map['ai_revision'] = Variable<int>(aiRevision.value);
    }
    if (aiPrimaryKind.present) {
      map['ai_primary_kind'] = Variable<String>(aiPrimaryKind.value);
    }
    if (aiPrimaryCategory.present) {
      map['ai_primary_category'] = Variable<String>(aiPrimaryCategory.value);
    }
    if (aiConfidence.present) {
      map['ai_confidence'] = Variable<double>(aiConfidence.value);
    }
    if (aiIntentClass.present) {
      map['ai_intent_class'] = Variable<String>(aiIntentClass.value);
    }
    if (aiDecisionReason.present) {
      map['ai_decision_reason'] = Variable<String>(aiDecisionReason.value);
    }
    if (lastAiProcessedAt.present) {
      map['last_ai_processed_at'] = Variable<DateTime>(lastAiProcessedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (manualOrder.present) {
      map['manual_order'] = Variable<int>(manualOrder.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (colorIndex.present) {
      map['color_index'] = Variable<int>(colorIndex.value);
    }
    if (isChecklist.present) {
      map['is_checklist'] = Variable<bool>(isChecklist.value);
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
          ..write('aiRevision: $aiRevision, ')
          ..write('aiPrimaryKind: $aiPrimaryKind, ')
          ..write('aiPrimaryCategory: $aiPrimaryCategory, ')
          ..write('aiConfidence: $aiConfidence, ')
          ..write('aiIntentClass: $aiIntentClass, ')
          ..write('aiDecisionReason: $aiDecisionReason, ')
          ..write('lastAiProcessedAt: $lastAiProcessedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('tags: $tags, ')
          ..write('manualOrder: $manualOrder, ')
          ..write('isPinned: $isPinned, ')
          ..write('isArchived: $isArchived, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('colorIndex: $colorIndex, ')
          ..write('isChecklist: $isChecklist')
          ..write(')'))
        .toString();
  }
}

class $NoteAttachmentsTable extends NoteAttachments
    with TableInfo<$NoteAttachmentsTable, NoteAttachment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteAttachmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<int> noteId = GeneratedColumn<int>(
      'note_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES notes (id) ON DELETE CASCADE'));
  static const VerificationMeta _filePathMeta =
      const VerificationMeta('filePath');
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
      'file_path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [id, noteId, filePath, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_attachments';
  @override
  VerificationContext validateIntegrity(Insertable<NoteAttachment> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('note_id')) {
      context.handle(_noteIdMeta,
          noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta));
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(_filePathMeta,
          filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta));
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteAttachment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteAttachment(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      noteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}note_id'])!,
      filePath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}file_path'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $NoteAttachmentsTable createAlias(String alias) {
    return $NoteAttachmentsTable(attachedDatabase, alias);
  }
}

class NoteAttachment extends DataClass implements Insertable<NoteAttachment> {
  final int id;
  final int noteId;
  final String filePath;
  final DateTime createdAt;
  const NoteAttachment(
      {required this.id,
      required this.noteId,
      required this.filePath,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['note_id'] = Variable<int>(noteId);
    map['file_path'] = Variable<String>(filePath);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  NoteAttachmentsCompanion toCompanion(bool nullToAbsent) {
    return NoteAttachmentsCompanion(
      id: Value(id),
      noteId: Value(noteId),
      filePath: Value(filePath),
      createdAt: Value(createdAt),
    );
  }

  factory NoteAttachment.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteAttachment(
      id: serializer.fromJson<int>(json['id']),
      noteId: serializer.fromJson<int>(json['noteId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'noteId': serializer.toJson<int>(noteId),
      'filePath': serializer.toJson<String>(filePath),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  NoteAttachment copyWith(
          {int? id, int? noteId, String? filePath, DateTime? createdAt}) =>
      NoteAttachment(
        id: id ?? this.id,
        noteId: noteId ?? this.noteId,
        filePath: filePath ?? this.filePath,
        createdAt: createdAt ?? this.createdAt,
      );
  NoteAttachment copyWithCompanion(NoteAttachmentsCompanion data) {
    return NoteAttachment(
      id: data.id.present ? data.id.value : this.id,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteAttachment(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, noteId, filePath, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteAttachment &&
          other.id == this.id &&
          other.noteId == this.noteId &&
          other.filePath == this.filePath &&
          other.createdAt == this.createdAt);
}

class NoteAttachmentsCompanion extends UpdateCompanion<NoteAttachment> {
  final Value<int> id;
  final Value<int> noteId;
  final Value<String> filePath;
  final Value<DateTime> createdAt;
  const NoteAttachmentsCompanion({
    this.id = const Value.absent(),
    this.noteId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  NoteAttachmentsCompanion.insert({
    this.id = const Value.absent(),
    required int noteId,
    required String filePath,
    this.createdAt = const Value.absent(),
  })  : noteId = Value(noteId),
        filePath = Value(filePath);
  static Insertable<NoteAttachment> custom({
    Expression<int>? id,
    Expression<int>? noteId,
    Expression<String>? filePath,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (noteId != null) 'note_id': noteId,
      if (filePath != null) 'file_path': filePath,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  NoteAttachmentsCompanion copyWith(
      {Value<int>? id,
      Value<int>? noteId,
      Value<String>? filePath,
      Value<DateTime>? createdAt}) {
    return NoteAttachmentsCompanion(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      filePath: filePath ?? this.filePath,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<int>(noteId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoteAttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, Task> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceNoteIdMeta =
      const VerificationMeta('sourceNoteId');
  @override
  late final GeneratedColumn<int> sourceNoteId = GeneratedColumn<int>(
      'source_note_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _detailsMeta =
      const VerificationMeta('details');
  @override
  late final GeneratedColumn<String> details = GeneratedColumn<String>(
      'details', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<DateTime> dueAt = GeneratedColumn<DateTime>(
      'due_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _reminderAtMeta =
      const VerificationMeta('reminderAt');
  @override
  late final GeneratedColumn<DateTime> reminderAt = GeneratedColumn<DateTime>(
      'reminder_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _placementMeta =
      const VerificationMeta('placement');
  @override
  late final GeneratedColumn<String> placement = GeneratedColumn<String>(
      'placement', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('backlog'));
  static const VerificationMeta _priorityMeta =
      const VerificationMeta('priority');
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
      'priority', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('important'));
  static const VerificationMeta _archivedAtMeta =
      const VerificationMeta('archivedAt');
  @override
  late final GeneratedColumn<DateTime> archivedAt = GeneratedColumn<DateTime>(
      'archived_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _trashedAtMeta =
      const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
      'trashed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _manualOrderMeta =
      const VerificationMeta('manualOrder');
  @override
  late final GeneratedColumn<int> manualOrder = GeneratedColumn<int>(
      'manual_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourceNoteId,
        title,
        details,
        dueAt,
        reminderAt,
        status,
        category,
        placement,
        priority,
        archivedAt,
        trashedAt,
        manualOrder
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(Insertable<Task> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_note_id')) {
      context.handle(
          _sourceNoteIdMeta,
          sourceNoteId.isAcceptableOrUnknown(
              data['source_note_id']!, _sourceNoteIdMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('details')) {
      context.handle(_detailsMeta,
          details.isAcceptableOrUnknown(data['details']!, _detailsMeta));
    }
    if (data.containsKey('due_at')) {
      context.handle(
          _dueAtMeta, dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta));
    }
    if (data.containsKey('reminder_at')) {
      context.handle(
          _reminderAtMeta,
          reminderAt.isAcceptableOrUnknown(
              data['reminder_at']!, _reminderAtMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    }
    if (data.containsKey('placement')) {
      context.handle(_placementMeta,
          placement.isAcceptableOrUnknown(data['placement']!, _placementMeta));
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta,
          priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    }
    if (data.containsKey('archived_at')) {
      context.handle(
          _archivedAtMeta,
          archivedAt.isAcceptableOrUnknown(
              data['archived_at']!, _archivedAtMeta));
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta,
          trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    if (data.containsKey('manual_order')) {
      context.handle(
          _manualOrderMeta,
          manualOrder.isAcceptableOrUnknown(
              data['manual_order']!, _manualOrderMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Task map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Task(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceNoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}source_note_id']),
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      details: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}details']),
      dueAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}due_at']),
      reminderAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}reminder_at']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category']),
      placement: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}placement'])!,
      priority: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priority'])!,
      archivedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}archived_at']),
      trashedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
      manualOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}manual_order'])!,
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class Task extends DataClass implements Insertable<Task> {
  final int id;
  final int? sourceNoteId;
  final String title;
  final String? details;
  final DateTime? dueAt;
  final DateTime? reminderAt;
  final String status;
  final String? category;
  final String placement;
  final String priority;
  final DateTime? archivedAt;
  final DateTime? trashedAt;
  final int manualOrder;
  const Task(
      {required this.id,
      this.sourceNoteId,
      required this.title,
      this.details,
      this.dueAt,
      this.reminderAt,
      required this.status,
      this.category,
      required this.placement,
      required this.priority,
      this.archivedAt,
      this.trashedAt,
      required this.manualOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || sourceNoteId != null) {
      map['source_note_id'] = Variable<int>(sourceNoteId);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || details != null) {
      map['details'] = Variable<String>(details);
    }
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<DateTime>(dueAt);
    }
    if (!nullToAbsent || reminderAt != null) {
      map['reminder_at'] = Variable<DateTime>(reminderAt);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    map['placement'] = Variable<String>(placement);
    map['priority'] = Variable<String>(priority);
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<DateTime>(archivedAt);
    }
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    map['manual_order'] = Variable<int>(manualOrder);
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      sourceNoteId: sourceNoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceNoteId),
      title: Value(title),
      details: details == null && nullToAbsent
          ? const Value.absent()
          : Value(details),
      dueAt:
          dueAt == null && nullToAbsent ? const Value.absent() : Value(dueAt),
      reminderAt: reminderAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderAt),
      status: Value(status),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      placement: Value(placement),
      priority: Value(priority),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      manualOrder: Value(manualOrder),
    );
  }

  factory Task.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Task(
      id: serializer.fromJson<int>(json['id']),
      sourceNoteId: serializer.fromJson<int?>(json['sourceNoteId']),
      title: serializer.fromJson<String>(json['title']),
      details: serializer.fromJson<String?>(json['details']),
      dueAt: serializer.fromJson<DateTime?>(json['dueAt']),
      reminderAt: serializer.fromJson<DateTime?>(json['reminderAt']),
      status: serializer.fromJson<String>(json['status']),
      category: serializer.fromJson<String?>(json['category']),
      placement: serializer.fromJson<String>(json['placement']),
      priority: serializer.fromJson<String>(json['priority']),
      archivedAt: serializer.fromJson<DateTime?>(json['archivedAt']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      manualOrder: serializer.fromJson<int>(json['manualOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceNoteId': serializer.toJson<int?>(sourceNoteId),
      'title': serializer.toJson<String>(title),
      'details': serializer.toJson<String?>(details),
      'dueAt': serializer.toJson<DateTime?>(dueAt),
      'reminderAt': serializer.toJson<DateTime?>(reminderAt),
      'status': serializer.toJson<String>(status),
      'category': serializer.toJson<String?>(category),
      'placement': serializer.toJson<String>(placement),
      'priority': serializer.toJson<String>(priority),
      'archivedAt': serializer.toJson<DateTime?>(archivedAt),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'manualOrder': serializer.toJson<int>(manualOrder),
    };
  }

  Task copyWith(
          {int? id,
          Value<int?> sourceNoteId = const Value.absent(),
          String? title,
          Value<String?> details = const Value.absent(),
          Value<DateTime?> dueAt = const Value.absent(),
          Value<DateTime?> reminderAt = const Value.absent(),
          String? status,
          Value<String?> category = const Value.absent(),
          String? placement,
          String? priority,
          Value<DateTime?> archivedAt = const Value.absent(),
          Value<DateTime?> trashedAt = const Value.absent(),
          int? manualOrder}) =>
      Task(
        id: id ?? this.id,
        sourceNoteId:
            sourceNoteId.present ? sourceNoteId.value : this.sourceNoteId,
        title: title ?? this.title,
        details: details.present ? details.value : this.details,
        dueAt: dueAt.present ? dueAt.value : this.dueAt,
        reminderAt: reminderAt.present ? reminderAt.value : this.reminderAt,
        status: status ?? this.status,
        category: category.present ? category.value : this.category,
        placement: placement ?? this.placement,
        priority: priority ?? this.priority,
        archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
        trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
        manualOrder: manualOrder ?? this.manualOrder,
      );
  Task copyWithCompanion(TasksCompanion data) {
    return Task(
      id: data.id.present ? data.id.value : this.id,
      sourceNoteId: data.sourceNoteId.present
          ? data.sourceNoteId.value
          : this.sourceNoteId,
      title: data.title.present ? data.title.value : this.title,
      details: data.details.present ? data.details.value : this.details,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      reminderAt:
          data.reminderAt.present ? data.reminderAt.value : this.reminderAt,
      status: data.status.present ? data.status.value : this.status,
      category: data.category.present ? data.category.value : this.category,
      placement: data.placement.present ? data.placement.value : this.placement,
      priority: data.priority.present ? data.priority.value : this.priority,
      archivedAt:
          data.archivedAt.present ? data.archivedAt.value : this.archivedAt,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      manualOrder:
          data.manualOrder.present ? data.manualOrder.value : this.manualOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Task(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('dueAt: $dueAt, ')
          ..write('reminderAt: $reminderAt, ')
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('placement: $placement, ')
          ..write('priority: $priority, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('manualOrder: $manualOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sourceNoteId,
      title,
      details,
      dueAt,
      reminderAt,
      status,
      category,
      placement,
      priority,
      archivedAt,
      trashedAt,
      manualOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.title == this.title &&
          other.details == this.details &&
          other.dueAt == this.dueAt &&
          other.reminderAt == this.reminderAt &&
          other.status == this.status &&
          other.category == this.category &&
          other.placement == this.placement &&
          other.priority == this.priority &&
          other.archivedAt == this.archivedAt &&
          other.trashedAt == this.trashedAt &&
          other.manualOrder == this.manualOrder);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<int> id;
  final Value<int?> sourceNoteId;
  final Value<String> title;
  final Value<String?> details;
  final Value<DateTime?> dueAt;
  final Value<DateTime?> reminderAt;
  final Value<String> status;
  final Value<String?> category;
  final Value<String> placement;
  final Value<String> priority;
  final Value<DateTime?> archivedAt;
  final Value<DateTime?> trashedAt;
  final Value<int> manualOrder;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.reminderAt = const Value.absent(),
    this.status = const Value.absent(),
    this.category = const Value.absent(),
    this.placement = const Value.absent(),
    this.priority = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.manualOrder = const Value.absent(),
  });
  TasksCompanion.insert({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    required String title,
    this.details = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.reminderAt = const Value.absent(),
    this.status = const Value.absent(),
    this.category = const Value.absent(),
    this.placement = const Value.absent(),
    this.priority = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.manualOrder = const Value.absent(),
  }) : title = Value(title);
  static Insertable<Task> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<String>? title,
    Expression<String>? details,
    Expression<DateTime>? dueAt,
    Expression<DateTime>? reminderAt,
    Expression<String>? status,
    Expression<String>? category,
    Expression<String>? placement,
    Expression<String>? priority,
    Expression<DateTime>? archivedAt,
    Expression<DateTime>? trashedAt,
    Expression<int>? manualOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (dueAt != null) 'due_at': dueAt,
      if (reminderAt != null) 'reminder_at': reminderAt,
      if (status != null) 'status': status,
      if (category != null) 'category': category,
      if (placement != null) 'placement': placement,
      if (priority != null) 'priority': priority,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (manualOrder != null) 'manual_order': manualOrder,
    });
  }

  TasksCompanion copyWith(
      {Value<int>? id,
      Value<int?>? sourceNoteId,
      Value<String>? title,
      Value<String?>? details,
      Value<DateTime?>? dueAt,
      Value<DateTime?>? reminderAt,
      Value<String>? status,
      Value<String?>? category,
      Value<String>? placement,
      Value<String>? priority,
      Value<DateTime?>? archivedAt,
      Value<DateTime?>? trashedAt,
      Value<int>? manualOrder}) {
    return TasksCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      title: title ?? this.title,
      details: details ?? this.details,
      dueAt: dueAt ?? this.dueAt,
      reminderAt: reminderAt ?? this.reminderAt,
      status: status ?? this.status,
      category: category ?? this.category,
      placement: placement ?? this.placement,
      priority: priority ?? this.priority,
      archivedAt: archivedAt ?? this.archivedAt,
      trashedAt: trashedAt ?? this.trashedAt,
      manualOrder: manualOrder ?? this.manualOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceNoteId.present) {
      map['source_note_id'] = Variable<int>(sourceNoteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (details.present) {
      map['details'] = Variable<String>(details.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<DateTime>(dueAt.value);
    }
    if (reminderAt.present) {
      map['reminder_at'] = Variable<DateTime>(reminderAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (placement.present) {
      map['placement'] = Variable<String>(placement.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<DateTime>(archivedAt.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (manualOrder.present) {
      map['manual_order'] = Variable<int>(manualOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('dueAt: $dueAt, ')
          ..write('reminderAt: $reminderAt, ')
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('placement: $placement, ')
          ..write('priority: $priority, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('manualOrder: $manualOrder')
          ..write(')'))
        .toString();
  }
}

class $RoutineItemsTable extends RoutineItems
    with TableInfo<$RoutineItemsTable, RoutineItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceNoteIdMeta =
      const VerificationMeta('sourceNoteId');
  @override
  late final GeneratedColumn<int> sourceNoteId = GeneratedColumn<int>(
      'source_note_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _detailsMeta =
      const VerificationMeta('details');
  @override
  late final GeneratedColumn<String> details = GeneratedColumn<String>(
      'details', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _repeatPatternMeta =
      const VerificationMeta('repeatPattern');
  @override
  late final GeneratedColumn<String> repeatPattern = GeneratedColumn<String>(
      'repeat_pattern', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('daily'));
  static const VerificationMeta _repeatDaysCsvMeta =
      const VerificationMeta('repeatDaysCsv');
  @override
  late final GeneratedColumn<String> repeatDaysCsv = GeneratedColumn<String>(
      'repeat_days_csv', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _scheduledMinutesMeta =
      const VerificationMeta('scheduledMinutes');
  @override
  late final GeneratedColumn<int> scheduledMinutes = GeneratedColumn<int>(
      'scheduled_minutes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _reminderMinutesMeta =
      const VerificationMeta('reminderMinutes');
  @override
  late final GeneratedColumn<int> reminderMinutes = GeneratedColumn<int>(
      'reminder_minutes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _manualOrderMeta =
      const VerificationMeta('manualOrder');
  @override
  late final GeneratedColumn<int> manualOrder = GeneratedColumn<int>(
      'manual_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _archivedMeta =
      const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
      'archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _trashedAtMeta =
      const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
      'trashed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourceNoteId,
        title,
        details,
        repeatPattern,
        repeatDaysCsv,
        scheduledMinutes,
        reminderMinutes,
        createdAt,
        manualOrder,
        archived,
        trashedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_items';
  @override
  VerificationContext validateIntegrity(Insertable<RoutineItem> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_note_id')) {
      context.handle(
          _sourceNoteIdMeta,
          sourceNoteId.isAcceptableOrUnknown(
              data['source_note_id']!, _sourceNoteIdMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('details')) {
      context.handle(_detailsMeta,
          details.isAcceptableOrUnknown(data['details']!, _detailsMeta));
    }
    if (data.containsKey('repeat_pattern')) {
      context.handle(
          _repeatPatternMeta,
          repeatPattern.isAcceptableOrUnknown(
              data['repeat_pattern']!, _repeatPatternMeta));
    }
    if (data.containsKey('repeat_days_csv')) {
      context.handle(
          _repeatDaysCsvMeta,
          repeatDaysCsv.isAcceptableOrUnknown(
              data['repeat_days_csv']!, _repeatDaysCsvMeta));
    }
    if (data.containsKey('scheduled_minutes')) {
      context.handle(
          _scheduledMinutesMeta,
          scheduledMinutes.isAcceptableOrUnknown(
              data['scheduled_minutes']!, _scheduledMinutesMeta));
    }
    if (data.containsKey('reminder_minutes')) {
      context.handle(
          _reminderMinutesMeta,
          reminderMinutes.isAcceptableOrUnknown(
              data['reminder_minutes']!, _reminderMinutesMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('manual_order')) {
      context.handle(
          _manualOrderMeta,
          manualOrder.isAcceptableOrUnknown(
              data['manual_order']!, _manualOrderMeta));
    }
    if (data.containsKey('archived')) {
      context.handle(_archivedMeta,
          archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta));
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta,
          trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineItem(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceNoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}source_note_id']),
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      details: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}details']),
      repeatPattern: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}repeat_pattern'])!,
      repeatDaysCsv: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}repeat_days_csv']),
      scheduledMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}scheduled_minutes']),
      reminderMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}reminder_minutes']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      manualOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}manual_order'])!,
      archived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}archived'])!,
      trashedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
    );
  }

  @override
  $RoutineItemsTable createAlias(String alias) {
    return $RoutineItemsTable(attachedDatabase, alias);
  }
}

class RoutineItem extends DataClass implements Insertable<RoutineItem> {
  final int id;
  final int? sourceNoteId;
  final String title;
  final String? details;
  final String repeatPattern;
  final String? repeatDaysCsv;
  final int? scheduledMinutes;
  final int? reminderMinutes;
  final DateTime createdAt;
  final int manualOrder;
  final bool archived;
  final DateTime? trashedAt;
  const RoutineItem(
      {required this.id,
      this.sourceNoteId,
      required this.title,
      this.details,
      required this.repeatPattern,
      this.repeatDaysCsv,
      this.scheduledMinutes,
      this.reminderMinutes,
      required this.createdAt,
      required this.manualOrder,
      required this.archived,
      this.trashedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || sourceNoteId != null) {
      map['source_note_id'] = Variable<int>(sourceNoteId);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || details != null) {
      map['details'] = Variable<String>(details);
    }
    map['repeat_pattern'] = Variable<String>(repeatPattern);
    if (!nullToAbsent || repeatDaysCsv != null) {
      map['repeat_days_csv'] = Variable<String>(repeatDaysCsv);
    }
    if (!nullToAbsent || scheduledMinutes != null) {
      map['scheduled_minutes'] = Variable<int>(scheduledMinutes);
    }
    if (!nullToAbsent || reminderMinutes != null) {
      map['reminder_minutes'] = Variable<int>(reminderMinutes);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['manual_order'] = Variable<int>(manualOrder);
    map['archived'] = Variable<bool>(archived);
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    return map;
  }

  RoutineItemsCompanion toCompanion(bool nullToAbsent) {
    return RoutineItemsCompanion(
      id: Value(id),
      sourceNoteId: sourceNoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceNoteId),
      title: Value(title),
      details: details == null && nullToAbsent
          ? const Value.absent()
          : Value(details),
      repeatPattern: Value(repeatPattern),
      repeatDaysCsv: repeatDaysCsv == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatDaysCsv),
      scheduledMinutes: scheduledMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledMinutes),
      reminderMinutes: reminderMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderMinutes),
      createdAt: Value(createdAt),
      manualOrder: Value(manualOrder),
      archived: Value(archived),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
    );
  }

  factory RoutineItem.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineItem(
      id: serializer.fromJson<int>(json['id']),
      sourceNoteId: serializer.fromJson<int?>(json['sourceNoteId']),
      title: serializer.fromJson<String>(json['title']),
      details: serializer.fromJson<String?>(json['details']),
      repeatPattern: serializer.fromJson<String>(json['repeatPattern']),
      repeatDaysCsv: serializer.fromJson<String?>(json['repeatDaysCsv']),
      scheduledMinutes: serializer.fromJson<int?>(json['scheduledMinutes']),
      reminderMinutes: serializer.fromJson<int?>(json['reminderMinutes']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      manualOrder: serializer.fromJson<int>(json['manualOrder']),
      archived: serializer.fromJson<bool>(json['archived']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceNoteId': serializer.toJson<int?>(sourceNoteId),
      'title': serializer.toJson<String>(title),
      'details': serializer.toJson<String?>(details),
      'repeatPattern': serializer.toJson<String>(repeatPattern),
      'repeatDaysCsv': serializer.toJson<String?>(repeatDaysCsv),
      'scheduledMinutes': serializer.toJson<int?>(scheduledMinutes),
      'reminderMinutes': serializer.toJson<int?>(reminderMinutes),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'manualOrder': serializer.toJson<int>(manualOrder),
      'archived': serializer.toJson<bool>(archived),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
    };
  }

  RoutineItem copyWith(
          {int? id,
          Value<int?> sourceNoteId = const Value.absent(),
          String? title,
          Value<String?> details = const Value.absent(),
          String? repeatPattern,
          Value<String?> repeatDaysCsv = const Value.absent(),
          Value<int?> scheduledMinutes = const Value.absent(),
          Value<int?> reminderMinutes = const Value.absent(),
          DateTime? createdAt,
          int? manualOrder,
          bool? archived,
          Value<DateTime?> trashedAt = const Value.absent()}) =>
      RoutineItem(
        id: id ?? this.id,
        sourceNoteId:
            sourceNoteId.present ? sourceNoteId.value : this.sourceNoteId,
        title: title ?? this.title,
        details: details.present ? details.value : this.details,
        repeatPattern: repeatPattern ?? this.repeatPattern,
        repeatDaysCsv:
            repeatDaysCsv.present ? repeatDaysCsv.value : this.repeatDaysCsv,
        scheduledMinutes: scheduledMinutes.present
            ? scheduledMinutes.value
            : this.scheduledMinutes,
        reminderMinutes: reminderMinutes.present
            ? reminderMinutes.value
            : this.reminderMinutes,
        createdAt: createdAt ?? this.createdAt,
        manualOrder: manualOrder ?? this.manualOrder,
        archived: archived ?? this.archived,
        trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
      );
  RoutineItem copyWithCompanion(RoutineItemsCompanion data) {
    return RoutineItem(
      id: data.id.present ? data.id.value : this.id,
      sourceNoteId: data.sourceNoteId.present
          ? data.sourceNoteId.value
          : this.sourceNoteId,
      title: data.title.present ? data.title.value : this.title,
      details: data.details.present ? data.details.value : this.details,
      repeatPattern: data.repeatPattern.present
          ? data.repeatPattern.value
          : this.repeatPattern,
      repeatDaysCsv: data.repeatDaysCsv.present
          ? data.repeatDaysCsv.value
          : this.repeatDaysCsv,
      scheduledMinutes: data.scheduledMinutes.present
          ? data.scheduledMinutes.value
          : this.scheduledMinutes,
      reminderMinutes: data.reminderMinutes.present
          ? data.reminderMinutes.value
          : this.reminderMinutes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      manualOrder:
          data.manualOrder.present ? data.manualOrder.value : this.manualOrder,
      archived: data.archived.present ? data.archived.value : this.archived,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineItem(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('repeatPattern: $repeatPattern, ')
          ..write('repeatDaysCsv: $repeatDaysCsv, ')
          ..write('scheduledMinutes: $scheduledMinutes, ')
          ..write('reminderMinutes: $reminderMinutes, ')
          ..write('createdAt: $createdAt, ')
          ..write('manualOrder: $manualOrder, ')
          ..write('archived: $archived, ')
          ..write('trashedAt: $trashedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sourceNoteId,
      title,
      details,
      repeatPattern,
      repeatDaysCsv,
      scheduledMinutes,
      reminderMinutes,
      createdAt,
      manualOrder,
      archived,
      trashedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineItem &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.title == this.title &&
          other.details == this.details &&
          other.repeatPattern == this.repeatPattern &&
          other.repeatDaysCsv == this.repeatDaysCsv &&
          other.scheduledMinutes == this.scheduledMinutes &&
          other.reminderMinutes == this.reminderMinutes &&
          other.createdAt == this.createdAt &&
          other.manualOrder == this.manualOrder &&
          other.archived == this.archived &&
          other.trashedAt == this.trashedAt);
}

class RoutineItemsCompanion extends UpdateCompanion<RoutineItem> {
  final Value<int> id;
  final Value<int?> sourceNoteId;
  final Value<String> title;
  final Value<String?> details;
  final Value<String> repeatPattern;
  final Value<String?> repeatDaysCsv;
  final Value<int?> scheduledMinutes;
  final Value<int?> reminderMinutes;
  final Value<DateTime> createdAt;
  final Value<int> manualOrder;
  final Value<bool> archived;
  final Value<DateTime?> trashedAt;
  const RoutineItemsCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.repeatDaysCsv = const Value.absent(),
    this.scheduledMinutes = const Value.absent(),
    this.reminderMinutes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.manualOrder = const Value.absent(),
    this.archived = const Value.absent(),
    this.trashedAt = const Value.absent(),
  });
  RoutineItemsCompanion.insert({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    required String title,
    this.details = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.repeatDaysCsv = const Value.absent(),
    this.scheduledMinutes = const Value.absent(),
    this.reminderMinutes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.manualOrder = const Value.absent(),
    this.archived = const Value.absent(),
    this.trashedAt = const Value.absent(),
  }) : title = Value(title);
  static Insertable<RoutineItem> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<String>? title,
    Expression<String>? details,
    Expression<String>? repeatPattern,
    Expression<String>? repeatDaysCsv,
    Expression<int>? scheduledMinutes,
    Expression<int>? reminderMinutes,
    Expression<DateTime>? createdAt,
    Expression<int>? manualOrder,
    Expression<bool>? archived,
    Expression<DateTime>? trashedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (repeatPattern != null) 'repeat_pattern': repeatPattern,
      if (repeatDaysCsv != null) 'repeat_days_csv': repeatDaysCsv,
      if (scheduledMinutes != null) 'scheduled_minutes': scheduledMinutes,
      if (reminderMinutes != null) 'reminder_minutes': reminderMinutes,
      if (createdAt != null) 'created_at': createdAt,
      if (manualOrder != null) 'manual_order': manualOrder,
      if (archived != null) 'archived': archived,
      if (trashedAt != null) 'trashed_at': trashedAt,
    });
  }

  RoutineItemsCompanion copyWith(
      {Value<int>? id,
      Value<int?>? sourceNoteId,
      Value<String>? title,
      Value<String?>? details,
      Value<String>? repeatPattern,
      Value<String?>? repeatDaysCsv,
      Value<int?>? scheduledMinutes,
      Value<int?>? reminderMinutes,
      Value<DateTime>? createdAt,
      Value<int>? manualOrder,
      Value<bool>? archived,
      Value<DateTime?>? trashedAt}) {
    return RoutineItemsCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      title: title ?? this.title,
      details: details ?? this.details,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      repeatDaysCsv: repeatDaysCsv ?? this.repeatDaysCsv,
      scheduledMinutes: scheduledMinutes ?? this.scheduledMinutes,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      createdAt: createdAt ?? this.createdAt,
      manualOrder: manualOrder ?? this.manualOrder,
      archived: archived ?? this.archived,
      trashedAt: trashedAt ?? this.trashedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceNoteId.present) {
      map['source_note_id'] = Variable<int>(sourceNoteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (details.present) {
      map['details'] = Variable<String>(details.value);
    }
    if (repeatPattern.present) {
      map['repeat_pattern'] = Variable<String>(repeatPattern.value);
    }
    if (repeatDaysCsv.present) {
      map['repeat_days_csv'] = Variable<String>(repeatDaysCsv.value);
    }
    if (scheduledMinutes.present) {
      map['scheduled_minutes'] = Variable<int>(scheduledMinutes.value);
    }
    if (reminderMinutes.present) {
      map['reminder_minutes'] = Variable<int>(reminderMinutes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (manualOrder.present) {
      map['manual_order'] = Variable<int>(manualOrder.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineItemsCompanion(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('repeatPattern: $repeatPattern, ')
          ..write('repeatDaysCsv: $repeatDaysCsv, ')
          ..write('scheduledMinutes: $scheduledMinutes, ')
          ..write('reminderMinutes: $reminderMinutes, ')
          ..write('createdAt: $createdAt, ')
          ..write('manualOrder: $manualOrder, ')
          ..write('archived: $archived, ')
          ..write('trashedAt: $trashedAt')
          ..write(')'))
        .toString();
  }
}

class $RoutineLogsTable extends RoutineLogs
    with TableInfo<$RoutineLogsTable, RoutineLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _routineItemIdMeta =
      const VerificationMeta('routineItemId');
  @override
  late final GeneratedColumn<int> routineItemId = GeneratedColumn<int>(
      'routine_item_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES routine_items(id)');
  static const VerificationMeta _dayKeyMeta = const VerificationMeta('dayKey');
  @override
  late final GeneratedColumn<String> dayKey = GeneratedColumn<String>(
      'day_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _completedMeta =
      const VerificationMeta('completed');
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
      'completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _completedAtMeta =
      const VerificationMeta('completedAt');
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
      'completed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, routineItemId, dayKey, completed, completedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_logs';
  @override
  VerificationContext validateIntegrity(Insertable<RoutineLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('routine_item_id')) {
      context.handle(
          _routineItemIdMeta,
          routineItemId.isAcceptableOrUnknown(
              data['routine_item_id']!, _routineItemIdMeta));
    } else if (isInserting) {
      context.missing(_routineItemIdMeta);
    }
    if (data.containsKey('day_key')) {
      context.handle(_dayKeyMeta,
          dayKey.isAcceptableOrUnknown(data['day_key']!, _dayKeyMeta));
    } else if (isInserting) {
      context.missing(_dayKeyMeta);
    }
    if (data.containsKey('completed')) {
      context.handle(_completedMeta,
          completed.isAcceptableOrUnknown(data['completed']!, _completedMeta));
    }
    if (data.containsKey('completed_at')) {
      context.handle(
          _completedAtMeta,
          completedAt.isAcceptableOrUnknown(
              data['completed_at']!, _completedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineLog(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      routineItemId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}routine_item_id'])!,
      dayKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}day_key'])!,
      completed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}completed'])!,
      completedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}completed_at']),
    );
  }

  @override
  $RoutineLogsTable createAlias(String alias) {
    return $RoutineLogsTable(attachedDatabase, alias);
  }
}

class RoutineLog extends DataClass implements Insertable<RoutineLog> {
  final int id;
  final int routineItemId;
  final String dayKey;
  final bool completed;
  final DateTime? completedAt;
  const RoutineLog(
      {required this.id,
      required this.routineItemId,
      required this.dayKey,
      required this.completed,
      this.completedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['routine_item_id'] = Variable<int>(routineItemId);
    map['day_key'] = Variable<String>(dayKey);
    map['completed'] = Variable<bool>(completed);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  RoutineLogsCompanion toCompanion(bool nullToAbsent) {
    return RoutineLogsCompanion(
      id: Value(id),
      routineItemId: Value(routineItemId),
      dayKey: Value(dayKey),
      completed: Value(completed),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory RoutineLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineLog(
      id: serializer.fromJson<int>(json['id']),
      routineItemId: serializer.fromJson<int>(json['routineItemId']),
      dayKey: serializer.fromJson<String>(json['dayKey']),
      completed: serializer.fromJson<bool>(json['completed']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'routineItemId': serializer.toJson<int>(routineItemId),
      'dayKey': serializer.toJson<String>(dayKey),
      'completed': serializer.toJson<bool>(completed),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  RoutineLog copyWith(
          {int? id,
          int? routineItemId,
          String? dayKey,
          bool? completed,
          Value<DateTime?> completedAt = const Value.absent()}) =>
      RoutineLog(
        id: id ?? this.id,
        routineItemId: routineItemId ?? this.routineItemId,
        dayKey: dayKey ?? this.dayKey,
        completed: completed ?? this.completed,
        completedAt: completedAt.present ? completedAt.value : this.completedAt,
      );
  RoutineLog copyWithCompanion(RoutineLogsCompanion data) {
    return RoutineLog(
      id: data.id.present ? data.id.value : this.id,
      routineItemId: data.routineItemId.present
          ? data.routineItemId.value
          : this.routineItemId,
      dayKey: data.dayKey.present ? data.dayKey.value : this.dayKey,
      completed: data.completed.present ? data.completed.value : this.completed,
      completedAt:
          data.completedAt.present ? data.completedAt.value : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineLog(')
          ..write('id: $id, ')
          ..write('routineItemId: $routineItemId, ')
          ..write('dayKey: $dayKey, ')
          ..write('completed: $completed, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, routineItemId, dayKey, completed, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineLog &&
          other.id == this.id &&
          other.routineItemId == this.routineItemId &&
          other.dayKey == this.dayKey &&
          other.completed == this.completed &&
          other.completedAt == this.completedAt);
}

class RoutineLogsCompanion extends UpdateCompanion<RoutineLog> {
  final Value<int> id;
  final Value<int> routineItemId;
  final Value<String> dayKey;
  final Value<bool> completed;
  final Value<DateTime?> completedAt;
  const RoutineLogsCompanion({
    this.id = const Value.absent(),
    this.routineItemId = const Value.absent(),
    this.dayKey = const Value.absent(),
    this.completed = const Value.absent(),
    this.completedAt = const Value.absent(),
  });
  RoutineLogsCompanion.insert({
    this.id = const Value.absent(),
    required int routineItemId,
    required String dayKey,
    this.completed = const Value.absent(),
    this.completedAt = const Value.absent(),
  })  : routineItemId = Value(routineItemId),
        dayKey = Value(dayKey);
  static Insertable<RoutineLog> custom({
    Expression<int>? id,
    Expression<int>? routineItemId,
    Expression<String>? dayKey,
    Expression<bool>? completed,
    Expression<DateTime>? completedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineItemId != null) 'routine_item_id': routineItemId,
      if (dayKey != null) 'day_key': dayKey,
      if (completed != null) 'completed': completed,
      if (completedAt != null) 'completed_at': completedAt,
    });
  }

  RoutineLogsCompanion copyWith(
      {Value<int>? id,
      Value<int>? routineItemId,
      Value<String>? dayKey,
      Value<bool>? completed,
      Value<DateTime?>? completedAt}) {
    return RoutineLogsCompanion(
      id: id ?? this.id,
      routineItemId: routineItemId ?? this.routineItemId,
      dayKey: dayKey ?? this.dayKey,
      completed: completed ?? this.completed,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (routineItemId.present) {
      map['routine_item_id'] = Variable<int>(routineItemId.value);
    }
    if (dayKey.present) {
      map['day_key'] = Variable<String>(dayKey.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineLogsCompanion(')
          ..write('id: $id, ')
          ..write('routineItemId: $routineItemId, ')
          ..write('dayKey: $dayKey, ')
          ..write('completed: $completed, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }
}

class $EventSuggestionsTable extends EventSuggestions
    with TableInfo<$EventSuggestionsTable, EventSuggestion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventSuggestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceNoteIdMeta =
      const VerificationMeta('sourceNoteId');
  @override
  late final GeneratedColumn<int> sourceNoteId = GeneratedColumn<int>(
      'source_note_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES notes(id)');
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startAtMeta =
      const VerificationMeta('startAt');
  @override
  late final GeneratedColumn<DateTime> startAt = GeneratedColumn<DateTime>(
      'start_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _endAtMeta = const VerificationMeta('endAt');
  @override
  late final GeneratedColumn<DateTime> endAt = GeneratedColumn<DateTime>(
      'end_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _confirmedToCalendarMeta =
      const VerificationMeta('confirmedToCalendar');
  @override
  late final GeneratedColumn<bool> confirmedToCalendar = GeneratedColumn<bool>(
      'confirmed_to_calendar', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("confirmed_to_calendar" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns =>
      [id, sourceNoteId, title, startAt, endAt, confirmedToCalendar];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'event_suggestions';
  @override
  VerificationContext validateIntegrity(Insertable<EventSuggestion> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_note_id')) {
      context.handle(
          _sourceNoteIdMeta,
          sourceNoteId.isAcceptableOrUnknown(
              data['source_note_id']!, _sourceNoteIdMeta));
    } else if (isInserting) {
      context.missing(_sourceNoteIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('start_at')) {
      context.handle(_startAtMeta,
          startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta));
    }
    if (data.containsKey('end_at')) {
      context.handle(
          _endAtMeta, endAt.isAcceptableOrUnknown(data['end_at']!, _endAtMeta));
    }
    if (data.containsKey('confirmed_to_calendar')) {
      context.handle(
          _confirmedToCalendarMeta,
          confirmedToCalendar.isAcceptableOrUnknown(
              data['confirmed_to_calendar']!, _confirmedToCalendarMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventSuggestion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventSuggestion(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceNoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}source_note_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      startAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_at']),
      endAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_at']),
      confirmedToCalendar: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}confirmed_to_calendar'])!,
    );
  }

  @override
  $EventSuggestionsTable createAlias(String alias) {
    return $EventSuggestionsTable(attachedDatabase, alias);
  }
}

class EventSuggestion extends DataClass implements Insertable<EventSuggestion> {
  final int id;
  final int sourceNoteId;
  final String title;
  final DateTime? startAt;
  final DateTime? endAt;
  final bool confirmedToCalendar;
  const EventSuggestion(
      {required this.id,
      required this.sourceNoteId,
      required this.title,
      this.startAt,
      this.endAt,
      required this.confirmedToCalendar});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_note_id'] = Variable<int>(sourceNoteId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || startAt != null) {
      map['start_at'] = Variable<DateTime>(startAt);
    }
    if (!nullToAbsent || endAt != null) {
      map['end_at'] = Variable<DateTime>(endAt);
    }
    map['confirmed_to_calendar'] = Variable<bool>(confirmedToCalendar);
    return map;
  }

  EventSuggestionsCompanion toCompanion(bool nullToAbsent) {
    return EventSuggestionsCompanion(
      id: Value(id),
      sourceNoteId: Value(sourceNoteId),
      title: Value(title),
      startAt: startAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startAt),
      endAt:
          endAt == null && nullToAbsent ? const Value.absent() : Value(endAt),
      confirmedToCalendar: Value(confirmedToCalendar),
    );
  }

  factory EventSuggestion.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventSuggestion(
      id: serializer.fromJson<int>(json['id']),
      sourceNoteId: serializer.fromJson<int>(json['sourceNoteId']),
      title: serializer.fromJson<String>(json['title']),
      startAt: serializer.fromJson<DateTime?>(json['startAt']),
      endAt: serializer.fromJson<DateTime?>(json['endAt']),
      confirmedToCalendar:
          serializer.fromJson<bool>(json['confirmedToCalendar']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceNoteId': serializer.toJson<int>(sourceNoteId),
      'title': serializer.toJson<String>(title),
      'startAt': serializer.toJson<DateTime?>(startAt),
      'endAt': serializer.toJson<DateTime?>(endAt),
      'confirmedToCalendar': serializer.toJson<bool>(confirmedToCalendar),
    };
  }

  EventSuggestion copyWith(
          {int? id,
          int? sourceNoteId,
          String? title,
          Value<DateTime?> startAt = const Value.absent(),
          Value<DateTime?> endAt = const Value.absent(),
          bool? confirmedToCalendar}) =>
      EventSuggestion(
        id: id ?? this.id,
        sourceNoteId: sourceNoteId ?? this.sourceNoteId,
        title: title ?? this.title,
        startAt: startAt.present ? startAt.value : this.startAt,
        endAt: endAt.present ? endAt.value : this.endAt,
        confirmedToCalendar: confirmedToCalendar ?? this.confirmedToCalendar,
      );
  EventSuggestion copyWithCompanion(EventSuggestionsCompanion data) {
    return EventSuggestion(
      id: data.id.present ? data.id.value : this.id,
      sourceNoteId: data.sourceNoteId.present
          ? data.sourceNoteId.value
          : this.sourceNoteId,
      title: data.title.present ? data.title.value : this.title,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
      endAt: data.endAt.present ? data.endAt.value : this.endAt,
      confirmedToCalendar: data.confirmedToCalendar.present
          ? data.confirmedToCalendar.value
          : this.confirmedToCalendar,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventSuggestion(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('confirmedToCalendar: $confirmedToCalendar')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sourceNoteId, title, startAt, endAt, confirmedToCalendar);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventSuggestion &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.title == this.title &&
          other.startAt == this.startAt &&
          other.endAt == this.endAt &&
          other.confirmedToCalendar == this.confirmedToCalendar);
}

class EventSuggestionsCompanion extends UpdateCompanion<EventSuggestion> {
  final Value<int> id;
  final Value<int> sourceNoteId;
  final Value<String> title;
  final Value<DateTime?> startAt;
  final Value<DateTime?> endAt;
  final Value<bool> confirmedToCalendar;
  const EventSuggestionsCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.confirmedToCalendar = const Value.absent(),
  });
  EventSuggestionsCompanion.insert({
    this.id = const Value.absent(),
    required int sourceNoteId,
    required String title,
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.confirmedToCalendar = const Value.absent(),
  })  : sourceNoteId = Value(sourceNoteId),
        title = Value(title);
  static Insertable<EventSuggestion> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<String>? title,
    Expression<DateTime>? startAt,
    Expression<DateTime>? endAt,
    Expression<bool>? confirmedToCalendar,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (title != null) 'title': title,
      if (startAt != null) 'start_at': startAt,
      if (endAt != null) 'end_at': endAt,
      if (confirmedToCalendar != null)
        'confirmed_to_calendar': confirmedToCalendar,
    });
  }

  EventSuggestionsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sourceNoteId,
      Value<String>? title,
      Value<DateTime?>? startAt,
      Value<DateTime?>? endAt,
      Value<bool>? confirmedToCalendar}) {
    return EventSuggestionsCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      title: title ?? this.title,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      confirmedToCalendar: confirmedToCalendar ?? this.confirmedToCalendar,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceNoteId.present) {
      map['source_note_id'] = Variable<int>(sourceNoteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<DateTime>(startAt.value);
    }
    if (endAt.present) {
      map['end_at'] = Variable<DateTime>(endAt.value);
    }
    if (confirmedToCalendar.present) {
      map['confirmed_to_calendar'] = Variable<bool>(confirmedToCalendar.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventSuggestionsCompanion(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('title: $title, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('confirmedToCalendar: $confirmedToCalendar')
          ..write(')'))
        .toString();
  }
}

class $AiJobsTable extends AiJobs with TableInfo<$AiJobsTable, AiJob> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiJobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<int> noteId = GeneratedColumn<int>(
      'note_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES notes(id)');
  static const VerificationMeta _noteRevisionMeta =
      const VerificationMeta('noteRevision');
  @override
  late final GeneratedColumn<int> noteRevision = GeneratedColumn<int>(
      'note_revision', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('queued'));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _finishedAtMeta =
      const VerificationMeta('finishedAt');
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
      'finished_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _notifiedAtMeta =
      const VerificationMeta('notifiedAt');
  @override
  late final GeneratedColumn<DateTime> notifiedAt = GeneratedColumn<DateTime>(
      'notified_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _errorStageMeta =
      const VerificationMeta('errorStage');
  @override
  late final GeneratedColumn<String> errorStage = GeneratedColumn<String>(
      'error_stage', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _errorMessageMeta =
      const VerificationMeta('errorMessage');
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
      'error_message', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _modelNameMeta =
      const VerificationMeta('modelName');
  @override
  late final GeneratedColumn<String> modelName = GeneratedColumn<String>(
      'model_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _promptVersionMeta =
      const VerificationMeta('promptVersion');
  @override
  late final GeneratedColumn<String> promptVersion = GeneratedColumn<String>(
      'prompt_version', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        noteId,
        noteRevision,
        status,
        startedAt,
        finishedAt,
        notifiedAt,
        errorStage,
        errorMessage,
        modelName,
        promptVersion
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_jobs';
  @override
  VerificationContext validateIntegrity(Insertable<AiJob> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('note_id')) {
      context.handle(_noteIdMeta,
          noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta));
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('note_revision')) {
      context.handle(
          _noteRevisionMeta,
          noteRevision.isAcceptableOrUnknown(
              data['note_revision']!, _noteRevisionMeta));
    } else if (isInserting) {
      context.missing(_noteRevisionMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    }
    if (data.containsKey('finished_at')) {
      context.handle(
          _finishedAtMeta,
          finishedAt.isAcceptableOrUnknown(
              data['finished_at']!, _finishedAtMeta));
    }
    if (data.containsKey('notified_at')) {
      context.handle(
          _notifiedAtMeta,
          notifiedAt.isAcceptableOrUnknown(
              data['notified_at']!, _notifiedAtMeta));
    }
    if (data.containsKey('error_stage')) {
      context.handle(
          _errorStageMeta,
          errorStage.isAcceptableOrUnknown(
              data['error_stage']!, _errorStageMeta));
    }
    if (data.containsKey('error_message')) {
      context.handle(
          _errorMessageMeta,
          errorMessage.isAcceptableOrUnknown(
              data['error_message']!, _errorMessageMeta));
    }
    if (data.containsKey('model_name')) {
      context.handle(_modelNameMeta,
          modelName.isAcceptableOrUnknown(data['model_name']!, _modelNameMeta));
    }
    if (data.containsKey('prompt_version')) {
      context.handle(
          _promptVersionMeta,
          promptVersion.isAcceptableOrUnknown(
              data['prompt_version']!, _promptVersionMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiJob map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiJob(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      noteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}note_id'])!,
      noteRevision: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}note_revision'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      finishedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}finished_at']),
      notifiedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}notified_at']),
      errorStage: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error_stage']),
      errorMessage: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error_message']),
      modelName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model_name']),
      promptVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}prompt_version']),
    );
  }

  @override
  $AiJobsTable createAlias(String alias) {
    return $AiJobsTable(attachedDatabase, alias);
  }
}

class AiJob extends DataClass implements Insertable<AiJob> {
  final int id;
  final int noteId;
  final int noteRevision;
  final String status;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final DateTime? notifiedAt;
  final String? errorStage;
  final String? errorMessage;
  final String? modelName;
  final String? promptVersion;
  const AiJob(
      {required this.id,
      required this.noteId,
      required this.noteRevision,
      required this.status,
      required this.startedAt,
      this.finishedAt,
      this.notifiedAt,
      this.errorStage,
      this.errorMessage,
      this.modelName,
      this.promptVersion});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['note_id'] = Variable<int>(noteId);
    map['note_revision'] = Variable<int>(noteRevision);
    map['status'] = Variable<String>(status);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<DateTime>(finishedAt);
    }
    if (!nullToAbsent || notifiedAt != null) {
      map['notified_at'] = Variable<DateTime>(notifiedAt);
    }
    if (!nullToAbsent || errorStage != null) {
      map['error_stage'] = Variable<String>(errorStage);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    if (!nullToAbsent || modelName != null) {
      map['model_name'] = Variable<String>(modelName);
    }
    if (!nullToAbsent || promptVersion != null) {
      map['prompt_version'] = Variable<String>(promptVersion);
    }
    return map;
  }

  AiJobsCompanion toCompanion(bool nullToAbsent) {
    return AiJobsCompanion(
      id: Value(id),
      noteId: Value(noteId),
      noteRevision: Value(noteRevision),
      status: Value(status),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      notifiedAt: notifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(notifiedAt),
      errorStage: errorStage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorStage),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      modelName: modelName == null && nullToAbsent
          ? const Value.absent()
          : Value(modelName),
      promptVersion: promptVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(promptVersion),
    );
  }

  factory AiJob.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiJob(
      id: serializer.fromJson<int>(json['id']),
      noteId: serializer.fromJson<int>(json['noteId']),
      noteRevision: serializer.fromJson<int>(json['noteRevision']),
      status: serializer.fromJson<String>(json['status']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      finishedAt: serializer.fromJson<DateTime?>(json['finishedAt']),
      notifiedAt: serializer.fromJson<DateTime?>(json['notifiedAt']),
      errorStage: serializer.fromJson<String?>(json['errorStage']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      modelName: serializer.fromJson<String?>(json['modelName']),
      promptVersion: serializer.fromJson<String?>(json['promptVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'noteId': serializer.toJson<int>(noteId),
      'noteRevision': serializer.toJson<int>(noteRevision),
      'status': serializer.toJson<String>(status),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'finishedAt': serializer.toJson<DateTime?>(finishedAt),
      'notifiedAt': serializer.toJson<DateTime?>(notifiedAt),
      'errorStage': serializer.toJson<String?>(errorStage),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'modelName': serializer.toJson<String?>(modelName),
      'promptVersion': serializer.toJson<String?>(promptVersion),
    };
  }

  AiJob copyWith(
          {int? id,
          int? noteId,
          int? noteRevision,
          String? status,
          DateTime? startedAt,
          Value<DateTime?> finishedAt = const Value.absent(),
          Value<DateTime?> notifiedAt = const Value.absent(),
          Value<String?> errorStage = const Value.absent(),
          Value<String?> errorMessage = const Value.absent(),
          Value<String?> modelName = const Value.absent(),
          Value<String?> promptVersion = const Value.absent()}) =>
      AiJob(
        id: id ?? this.id,
        noteId: noteId ?? this.noteId,
        noteRevision: noteRevision ?? this.noteRevision,
        status: status ?? this.status,
        startedAt: startedAt ?? this.startedAt,
        finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
        notifiedAt: notifiedAt.present ? notifiedAt.value : this.notifiedAt,
        errorStage: errorStage.present ? errorStage.value : this.errorStage,
        errorMessage:
            errorMessage.present ? errorMessage.value : this.errorMessage,
        modelName: modelName.present ? modelName.value : this.modelName,
        promptVersion:
            promptVersion.present ? promptVersion.value : this.promptVersion,
      );
  AiJob copyWithCompanion(AiJobsCompanion data) {
    return AiJob(
      id: data.id.present ? data.id.value : this.id,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      noteRevision: data.noteRevision.present
          ? data.noteRevision.value
          : this.noteRevision,
      status: data.status.present ? data.status.value : this.status,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt:
          data.finishedAt.present ? data.finishedAt.value : this.finishedAt,
      notifiedAt:
          data.notifiedAt.present ? data.notifiedAt.value : this.notifiedAt,
      errorStage:
          data.errorStage.present ? data.errorStage.value : this.errorStage,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      modelName: data.modelName.present ? data.modelName.value : this.modelName,
      promptVersion: data.promptVersion.present
          ? data.promptVersion.value
          : this.promptVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiJob(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('noteRevision: $noteRevision, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('notifiedAt: $notifiedAt, ')
          ..write('errorStage: $errorStage, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('modelName: $modelName, ')
          ..write('promptVersion: $promptVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      noteId,
      noteRevision,
      status,
      startedAt,
      finishedAt,
      notifiedAt,
      errorStage,
      errorMessage,
      modelName,
      promptVersion);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiJob &&
          other.id == this.id &&
          other.noteId == this.noteId &&
          other.noteRevision == this.noteRevision &&
          other.status == this.status &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.notifiedAt == this.notifiedAt &&
          other.errorStage == this.errorStage &&
          other.errorMessage == this.errorMessage &&
          other.modelName == this.modelName &&
          other.promptVersion == this.promptVersion);
}

class AiJobsCompanion extends UpdateCompanion<AiJob> {
  final Value<int> id;
  final Value<int> noteId;
  final Value<int> noteRevision;
  final Value<String> status;
  final Value<DateTime> startedAt;
  final Value<DateTime?> finishedAt;
  final Value<DateTime?> notifiedAt;
  final Value<String?> errorStage;
  final Value<String?> errorMessage;
  final Value<String?> modelName;
  final Value<String?> promptVersion;
  const AiJobsCompanion({
    this.id = const Value.absent(),
    this.noteId = const Value.absent(),
    this.noteRevision = const Value.absent(),
    this.status = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.notifiedAt = const Value.absent(),
    this.errorStage = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.modelName = const Value.absent(),
    this.promptVersion = const Value.absent(),
  });
  AiJobsCompanion.insert({
    this.id = const Value.absent(),
    required int noteId,
    required int noteRevision,
    this.status = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.notifiedAt = const Value.absent(),
    this.errorStage = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.modelName = const Value.absent(),
    this.promptVersion = const Value.absent(),
  })  : noteId = Value(noteId),
        noteRevision = Value(noteRevision);
  static Insertable<AiJob> custom({
    Expression<int>? id,
    Expression<int>? noteId,
    Expression<int>? noteRevision,
    Expression<String>? status,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? finishedAt,
    Expression<DateTime>? notifiedAt,
    Expression<String>? errorStage,
    Expression<String>? errorMessage,
    Expression<String>? modelName,
    Expression<String>? promptVersion,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (noteId != null) 'note_id': noteId,
      if (noteRevision != null) 'note_revision': noteRevision,
      if (status != null) 'status': status,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (notifiedAt != null) 'notified_at': notifiedAt,
      if (errorStage != null) 'error_stage': errorStage,
      if (errorMessage != null) 'error_message': errorMessage,
      if (modelName != null) 'model_name': modelName,
      if (promptVersion != null) 'prompt_version': promptVersion,
    });
  }

  AiJobsCompanion copyWith(
      {Value<int>? id,
      Value<int>? noteId,
      Value<int>? noteRevision,
      Value<String>? status,
      Value<DateTime>? startedAt,
      Value<DateTime?>? finishedAt,
      Value<DateTime?>? notifiedAt,
      Value<String?>? errorStage,
      Value<String?>? errorMessage,
      Value<String?>? modelName,
      Value<String?>? promptVersion}) {
    return AiJobsCompanion(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      noteRevision: noteRevision ?? this.noteRevision,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      notifiedAt: notifiedAt ?? this.notifiedAt,
      errorStage: errorStage ?? this.errorStage,
      errorMessage: errorMessage ?? this.errorMessage,
      modelName: modelName ?? this.modelName,
      promptVersion: promptVersion ?? this.promptVersion,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<int>(noteId.value);
    }
    if (noteRevision.present) {
      map['note_revision'] = Variable<int>(noteRevision.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (notifiedAt.present) {
      map['notified_at'] = Variable<DateTime>(notifiedAt.value);
    }
    if (errorStage.present) {
      map['error_stage'] = Variable<String>(errorStage.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (modelName.present) {
      map['model_name'] = Variable<String>(modelName.value);
    }
    if (promptVersion.present) {
      map['prompt_version'] = Variable<String>(promptVersion.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiJobsCompanion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('noteRevision: $noteRevision, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('notifiedAt: $notifiedAt, ')
          ..write('errorStage: $errorStage, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('modelName: $modelName, ')
          ..write('promptVersion: $promptVersion')
          ..write(')'))
        .toString();
  }
}

class $AiSuggestionsTable extends AiSuggestions
    with TableInfo<$AiSuggestionsTable, AiSuggestionEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiSuggestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceNoteIdMeta =
      const VerificationMeta('sourceNoteId');
  @override
  late final GeneratedColumn<int> sourceNoteId = GeneratedColumn<int>(
      'source_note_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES notes(id)');
  static const VerificationMeta _noteRevisionMeta =
      const VerificationMeta('noteRevision');
  @override
  late final GeneratedColumn<int> noteRevision = GeneratedColumn<int>(
      'note_revision', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _detailsMeta =
      const VerificationMeta('details');
  @override
  late final GeneratedColumn<String> details = GeneratedColumn<String>(
      'details', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _commandIntentMeta =
      const VerificationMeta('commandIntent');
  @override
  late final GeneratedColumn<String> commandIntent = GeneratedColumn<String>(
      'command_intent', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _suggestedDestinationMeta =
      const VerificationMeta('suggestedDestination');
  @override
  late final GeneratedColumn<String> suggestedDestination =
      GeneratedColumn<String>('suggested_destination', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<DateTime> dueAt = GeneratedColumn<DateTime>(
      'due_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _startAtMeta =
      const VerificationMeta('startAt');
  @override
  late final GeneratedColumn<DateTime> startAt = GeneratedColumn<DateTime>(
      'start_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _endAtMeta = const VerificationMeta('endAt');
  @override
  late final GeneratedColumn<DateTime> endAt = GeneratedColumn<DateTime>(
      'end_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _repeatPatternMeta =
      const VerificationMeta('repeatPattern');
  @override
  late final GeneratedColumn<String> repeatPattern = GeneratedColumn<String>(
      'repeat_pattern', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _confidenceMeta =
      const VerificationMeta('confidence');
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
      'confidence', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _extractedTextMeta =
      const VerificationMeta('extractedText');
  @override
  late final GeneratedColumn<String> extractedText = GeneratedColumn<String>(
      'extracted_text', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _appliedEntityTypeMeta =
      const VerificationMeta('appliedEntityType');
  @override
  late final GeneratedColumn<String> appliedEntityType =
      GeneratedColumn<String>('applied_entity_type', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _appliedEntityIdMeta =
      const VerificationMeta('appliedEntityId');
  @override
  late final GeneratedColumn<int> appliedEntityId = GeneratedColumn<int>(
      'applied_entity_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _externalRefMeta =
      const VerificationMeta('externalRef');
  @override
  late final GeneratedColumn<String> externalRef = GeneratedColumn<String>(
      'external_ref', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _metadataJsonMeta =
      const VerificationMeta('metadataJson');
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
      'metadata_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _strengthMeta =
      const VerificationMeta('strength');
  @override
  late final GeneratedColumn<String> strength = GeneratedColumn<String>(
      'strength', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('explicit'));
  static const VerificationMeta _surfaceStateMeta =
      const VerificationMeta('surfaceState');
  @override
  late final GeneratedColumn<String> surfaceState = GeneratedColumn<String>(
      'surface_state', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('inbox'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _trashedAtMeta =
      const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
      'trashed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _trashedWithSourceNoteMeta =
      const VerificationMeta('trashedWithSourceNote');
  @override
  late final GeneratedColumn<bool> trashedWithSourceNote =
      GeneratedColumn<bool>('trashed_with_source_note', aliasedName, false,
          type: DriftSqlType.bool,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'CHECK ("trashed_with_source_note" IN (0, 1))'),
          defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourceNoteId,
        noteRevision,
        kind,
        status,
        title,
        details,
        category,
        commandIntent,
        suggestedDestination,
        dueAt,
        startAt,
        endAt,
        repeatPattern,
        confidence,
        extractedText,
        appliedEntityType,
        appliedEntityId,
        externalRef,
        metadataJson,
        strength,
        surfaceState,
        createdAt,
        updatedAt,
        trashedAt,
        trashedWithSourceNote
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_suggestions';
  @override
  VerificationContext validateIntegrity(Insertable<AiSuggestionEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_note_id')) {
      context.handle(
          _sourceNoteIdMeta,
          sourceNoteId.isAcceptableOrUnknown(
              data['source_note_id']!, _sourceNoteIdMeta));
    } else if (isInserting) {
      context.missing(_sourceNoteIdMeta);
    }
    if (data.containsKey('note_revision')) {
      context.handle(
          _noteRevisionMeta,
          noteRevision.isAcceptableOrUnknown(
              data['note_revision']!, _noteRevisionMeta));
    } else if (isInserting) {
      context.missing(_noteRevisionMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('details')) {
      context.handle(_detailsMeta,
          details.isAcceptableOrUnknown(data['details']!, _detailsMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    }
    if (data.containsKey('command_intent')) {
      context.handle(
          _commandIntentMeta,
          commandIntent.isAcceptableOrUnknown(
              data['command_intent']!, _commandIntentMeta));
    }
    if (data.containsKey('suggested_destination')) {
      context.handle(
          _suggestedDestinationMeta,
          suggestedDestination.isAcceptableOrUnknown(
              data['suggested_destination']!, _suggestedDestinationMeta));
    }
    if (data.containsKey('due_at')) {
      context.handle(
          _dueAtMeta, dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta));
    }
    if (data.containsKey('start_at')) {
      context.handle(_startAtMeta,
          startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta));
    }
    if (data.containsKey('end_at')) {
      context.handle(
          _endAtMeta, endAt.isAcceptableOrUnknown(data['end_at']!, _endAtMeta));
    }
    if (data.containsKey('repeat_pattern')) {
      context.handle(
          _repeatPatternMeta,
          repeatPattern.isAcceptableOrUnknown(
              data['repeat_pattern']!, _repeatPatternMeta));
    }
    if (data.containsKey('confidence')) {
      context.handle(
          _confidenceMeta,
          confidence.isAcceptableOrUnknown(
              data['confidence']!, _confidenceMeta));
    }
    if (data.containsKey('extracted_text')) {
      context.handle(
          _extractedTextMeta,
          extractedText.isAcceptableOrUnknown(
              data['extracted_text']!, _extractedTextMeta));
    }
    if (data.containsKey('applied_entity_type')) {
      context.handle(
          _appliedEntityTypeMeta,
          appliedEntityType.isAcceptableOrUnknown(
              data['applied_entity_type']!, _appliedEntityTypeMeta));
    }
    if (data.containsKey('applied_entity_id')) {
      context.handle(
          _appliedEntityIdMeta,
          appliedEntityId.isAcceptableOrUnknown(
              data['applied_entity_id']!, _appliedEntityIdMeta));
    }
    if (data.containsKey('external_ref')) {
      context.handle(
          _externalRefMeta,
          externalRef.isAcceptableOrUnknown(
              data['external_ref']!, _externalRefMeta));
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
          _metadataJsonMeta,
          metadataJson.isAcceptableOrUnknown(
              data['metadata_json']!, _metadataJsonMeta));
    }
    if (data.containsKey('strength')) {
      context.handle(_strengthMeta,
          strength.isAcceptableOrUnknown(data['strength']!, _strengthMeta));
    }
    if (data.containsKey('surface_state')) {
      context.handle(
          _surfaceStateMeta,
          surfaceState.isAcceptableOrUnknown(
              data['surface_state']!, _surfaceStateMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta,
          trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    if (data.containsKey('trashed_with_source_note')) {
      context.handle(
          _trashedWithSourceNoteMeta,
          trashedWithSourceNote.isAcceptableOrUnknown(
              data['trashed_with_source_note']!, _trashedWithSourceNoteMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiSuggestionEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiSuggestionEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceNoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}source_note_id'])!,
      noteRevision: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}note_revision'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      details: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}details']),
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category']),
      commandIntent: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}command_intent']),
      suggestedDestination: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}suggested_destination']),
      dueAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}due_at']),
      startAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_at']),
      endAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_at']),
      repeatPattern: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}repeat_pattern']),
      confidence: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}confidence']),
      extractedText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}extracted_text']),
      appliedEntityType: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}applied_entity_type']),
      appliedEntityId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}applied_entity_id']),
      externalRef: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}external_ref']),
      metadataJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}metadata_json']),
      strength: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}strength'])!,
      surfaceState: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}surface_state'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      trashedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
      trashedWithSourceNote: attachedDatabase.typeMapping.read(
          DriftSqlType.bool,
          data['${effectivePrefix}trashed_with_source_note'])!,
    );
  }

  @override
  $AiSuggestionsTable createAlias(String alias) {
    return $AiSuggestionsTable(attachedDatabase, alias);
  }
}

class AiSuggestionEntry extends DataClass
    implements Insertable<AiSuggestionEntry> {
  final int id;
  final int sourceNoteId;
  final int noteRevision;
  final String kind;
  final String status;
  final String title;
  final String? details;
  final String? category;
  final String? commandIntent;
  final String? suggestedDestination;
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? repeatPattern;
  final double? confidence;
  final String? extractedText;
  final String? appliedEntityType;
  final int? appliedEntityId;
  final String? externalRef;
  final String? metadataJson;
  final String strength;
  final String surfaceState;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? trashedAt;
  final bool trashedWithSourceNote;
  const AiSuggestionEntry(
      {required this.id,
      required this.sourceNoteId,
      required this.noteRevision,
      required this.kind,
      required this.status,
      required this.title,
      this.details,
      this.category,
      this.commandIntent,
      this.suggestedDestination,
      this.dueAt,
      this.startAt,
      this.endAt,
      this.repeatPattern,
      this.confidence,
      this.extractedText,
      this.appliedEntityType,
      this.appliedEntityId,
      this.externalRef,
      this.metadataJson,
      required this.strength,
      required this.surfaceState,
      required this.createdAt,
      required this.updatedAt,
      this.trashedAt,
      required this.trashedWithSourceNote});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_note_id'] = Variable<int>(sourceNoteId);
    map['note_revision'] = Variable<int>(noteRevision);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || details != null) {
      map['details'] = Variable<String>(details);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || commandIntent != null) {
      map['command_intent'] = Variable<String>(commandIntent);
    }
    if (!nullToAbsent || suggestedDestination != null) {
      map['suggested_destination'] = Variable<String>(suggestedDestination);
    }
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<DateTime>(dueAt);
    }
    if (!nullToAbsent || startAt != null) {
      map['start_at'] = Variable<DateTime>(startAt);
    }
    if (!nullToAbsent || endAt != null) {
      map['end_at'] = Variable<DateTime>(endAt);
    }
    if (!nullToAbsent || repeatPattern != null) {
      map['repeat_pattern'] = Variable<String>(repeatPattern);
    }
    if (!nullToAbsent || confidence != null) {
      map['confidence'] = Variable<double>(confidence);
    }
    if (!nullToAbsent || extractedText != null) {
      map['extracted_text'] = Variable<String>(extractedText);
    }
    if (!nullToAbsent || appliedEntityType != null) {
      map['applied_entity_type'] = Variable<String>(appliedEntityType);
    }
    if (!nullToAbsent || appliedEntityId != null) {
      map['applied_entity_id'] = Variable<int>(appliedEntityId);
    }
    if (!nullToAbsent || externalRef != null) {
      map['external_ref'] = Variable<String>(externalRef);
    }
    if (!nullToAbsent || metadataJson != null) {
      map['metadata_json'] = Variable<String>(metadataJson);
    }
    map['strength'] = Variable<String>(strength);
    map['surface_state'] = Variable<String>(surfaceState);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    map['trashed_with_source_note'] = Variable<bool>(trashedWithSourceNote);
    return map;
  }

  AiSuggestionsCompanion toCompanion(bool nullToAbsent) {
    return AiSuggestionsCompanion(
      id: Value(id),
      sourceNoteId: Value(sourceNoteId),
      noteRevision: Value(noteRevision),
      kind: Value(kind),
      status: Value(status),
      title: Value(title),
      details: details == null && nullToAbsent
          ? const Value.absent()
          : Value(details),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      commandIntent: commandIntent == null && nullToAbsent
          ? const Value.absent()
          : Value(commandIntent),
      suggestedDestination: suggestedDestination == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedDestination),
      dueAt:
          dueAt == null && nullToAbsent ? const Value.absent() : Value(dueAt),
      startAt: startAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startAt),
      endAt:
          endAt == null && nullToAbsent ? const Value.absent() : Value(endAt),
      repeatPattern: repeatPattern == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatPattern),
      confidence: confidence == null && nullToAbsent
          ? const Value.absent()
          : Value(confidence),
      extractedText: extractedText == null && nullToAbsent
          ? const Value.absent()
          : Value(extractedText),
      appliedEntityType: appliedEntityType == null && nullToAbsent
          ? const Value.absent()
          : Value(appliedEntityType),
      appliedEntityId: appliedEntityId == null && nullToAbsent
          ? const Value.absent()
          : Value(appliedEntityId),
      externalRef: externalRef == null && nullToAbsent
          ? const Value.absent()
          : Value(externalRef),
      metadataJson: metadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metadataJson),
      strength: Value(strength),
      surfaceState: Value(surfaceState),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      trashedWithSourceNote: Value(trashedWithSourceNote),
    );
  }

  factory AiSuggestionEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiSuggestionEntry(
      id: serializer.fromJson<int>(json['id']),
      sourceNoteId: serializer.fromJson<int>(json['sourceNoteId']),
      noteRevision: serializer.fromJson<int>(json['noteRevision']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      title: serializer.fromJson<String>(json['title']),
      details: serializer.fromJson<String?>(json['details']),
      category: serializer.fromJson<String?>(json['category']),
      commandIntent: serializer.fromJson<String?>(json['commandIntent']),
      suggestedDestination:
          serializer.fromJson<String?>(json['suggestedDestination']),
      dueAt: serializer.fromJson<DateTime?>(json['dueAt']),
      startAt: serializer.fromJson<DateTime?>(json['startAt']),
      endAt: serializer.fromJson<DateTime?>(json['endAt']),
      repeatPattern: serializer.fromJson<String?>(json['repeatPattern']),
      confidence: serializer.fromJson<double?>(json['confidence']),
      extractedText: serializer.fromJson<String?>(json['extractedText']),
      appliedEntityType:
          serializer.fromJson<String?>(json['appliedEntityType']),
      appliedEntityId: serializer.fromJson<int?>(json['appliedEntityId']),
      externalRef: serializer.fromJson<String?>(json['externalRef']),
      metadataJson: serializer.fromJson<String?>(json['metadataJson']),
      strength: serializer.fromJson<String>(json['strength']),
      surfaceState: serializer.fromJson<String>(json['surfaceState']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      trashedWithSourceNote:
          serializer.fromJson<bool>(json['trashedWithSourceNote']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceNoteId': serializer.toJson<int>(sourceNoteId),
      'noteRevision': serializer.toJson<int>(noteRevision),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'title': serializer.toJson<String>(title),
      'details': serializer.toJson<String?>(details),
      'category': serializer.toJson<String?>(category),
      'commandIntent': serializer.toJson<String?>(commandIntent),
      'suggestedDestination': serializer.toJson<String?>(suggestedDestination),
      'dueAt': serializer.toJson<DateTime?>(dueAt),
      'startAt': serializer.toJson<DateTime?>(startAt),
      'endAt': serializer.toJson<DateTime?>(endAt),
      'repeatPattern': serializer.toJson<String?>(repeatPattern),
      'confidence': serializer.toJson<double?>(confidence),
      'extractedText': serializer.toJson<String?>(extractedText),
      'appliedEntityType': serializer.toJson<String?>(appliedEntityType),
      'appliedEntityId': serializer.toJson<int?>(appliedEntityId),
      'externalRef': serializer.toJson<String?>(externalRef),
      'metadataJson': serializer.toJson<String?>(metadataJson),
      'strength': serializer.toJson<String>(strength),
      'surfaceState': serializer.toJson<String>(surfaceState),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'trashedWithSourceNote': serializer.toJson<bool>(trashedWithSourceNote),
    };
  }

  AiSuggestionEntry copyWith(
          {int? id,
          int? sourceNoteId,
          int? noteRevision,
          String? kind,
          String? status,
          String? title,
          Value<String?> details = const Value.absent(),
          Value<String?> category = const Value.absent(),
          Value<String?> commandIntent = const Value.absent(),
          Value<String?> suggestedDestination = const Value.absent(),
          Value<DateTime?> dueAt = const Value.absent(),
          Value<DateTime?> startAt = const Value.absent(),
          Value<DateTime?> endAt = const Value.absent(),
          Value<String?> repeatPattern = const Value.absent(),
          Value<double?> confidence = const Value.absent(),
          Value<String?> extractedText = const Value.absent(),
          Value<String?> appliedEntityType = const Value.absent(),
          Value<int?> appliedEntityId = const Value.absent(),
          Value<String?> externalRef = const Value.absent(),
          Value<String?> metadataJson = const Value.absent(),
          String? strength,
          String? surfaceState,
          DateTime? createdAt,
          DateTime? updatedAt,
          Value<DateTime?> trashedAt = const Value.absent(),
          bool? trashedWithSourceNote}) =>
      AiSuggestionEntry(
        id: id ?? this.id,
        sourceNoteId: sourceNoteId ?? this.sourceNoteId,
        noteRevision: noteRevision ?? this.noteRevision,
        kind: kind ?? this.kind,
        status: status ?? this.status,
        title: title ?? this.title,
        details: details.present ? details.value : this.details,
        category: category.present ? category.value : this.category,
        commandIntent:
            commandIntent.present ? commandIntent.value : this.commandIntent,
        suggestedDestination: suggestedDestination.present
            ? suggestedDestination.value
            : this.suggestedDestination,
        dueAt: dueAt.present ? dueAt.value : this.dueAt,
        startAt: startAt.present ? startAt.value : this.startAt,
        endAt: endAt.present ? endAt.value : this.endAt,
        repeatPattern:
            repeatPattern.present ? repeatPattern.value : this.repeatPattern,
        confidence: confidence.present ? confidence.value : this.confidence,
        extractedText:
            extractedText.present ? extractedText.value : this.extractedText,
        appliedEntityType: appliedEntityType.present
            ? appliedEntityType.value
            : this.appliedEntityType,
        appliedEntityId: appliedEntityId.present
            ? appliedEntityId.value
            : this.appliedEntityId,
        externalRef: externalRef.present ? externalRef.value : this.externalRef,
        metadataJson:
            metadataJson.present ? metadataJson.value : this.metadataJson,
        strength: strength ?? this.strength,
        surfaceState: surfaceState ?? this.surfaceState,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
        trashedWithSourceNote:
            trashedWithSourceNote ?? this.trashedWithSourceNote,
      );
  AiSuggestionEntry copyWithCompanion(AiSuggestionsCompanion data) {
    return AiSuggestionEntry(
      id: data.id.present ? data.id.value : this.id,
      sourceNoteId: data.sourceNoteId.present
          ? data.sourceNoteId.value
          : this.sourceNoteId,
      noteRevision: data.noteRevision.present
          ? data.noteRevision.value
          : this.noteRevision,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      title: data.title.present ? data.title.value : this.title,
      details: data.details.present ? data.details.value : this.details,
      category: data.category.present ? data.category.value : this.category,
      commandIntent: data.commandIntent.present
          ? data.commandIntent.value
          : this.commandIntent,
      suggestedDestination: data.suggestedDestination.present
          ? data.suggestedDestination.value
          : this.suggestedDestination,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
      endAt: data.endAt.present ? data.endAt.value : this.endAt,
      repeatPattern: data.repeatPattern.present
          ? data.repeatPattern.value
          : this.repeatPattern,
      confidence:
          data.confidence.present ? data.confidence.value : this.confidence,
      extractedText: data.extractedText.present
          ? data.extractedText.value
          : this.extractedText,
      appliedEntityType: data.appliedEntityType.present
          ? data.appliedEntityType.value
          : this.appliedEntityType,
      appliedEntityId: data.appliedEntityId.present
          ? data.appliedEntityId.value
          : this.appliedEntityId,
      externalRef:
          data.externalRef.present ? data.externalRef.value : this.externalRef,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      strength: data.strength.present ? data.strength.value : this.strength,
      surfaceState: data.surfaceState.present
          ? data.surfaceState.value
          : this.surfaceState,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      trashedWithSourceNote: data.trashedWithSourceNote.present
          ? data.trashedWithSourceNote.value
          : this.trashedWithSourceNote,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiSuggestionEntry(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('noteRevision: $noteRevision, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('category: $category, ')
          ..write('commandIntent: $commandIntent, ')
          ..write('suggestedDestination: $suggestedDestination, ')
          ..write('dueAt: $dueAt, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('repeatPattern: $repeatPattern, ')
          ..write('confidence: $confidence, ')
          ..write('extractedText: $extractedText, ')
          ..write('appliedEntityType: $appliedEntityType, ')
          ..write('appliedEntityId: $appliedEntityId, ')
          ..write('externalRef: $externalRef, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('strength: $strength, ')
          ..write('surfaceState: $surfaceState, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('trashedWithSourceNote: $trashedWithSourceNote')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        sourceNoteId,
        noteRevision,
        kind,
        status,
        title,
        details,
        category,
        commandIntent,
        suggestedDestination,
        dueAt,
        startAt,
        endAt,
        repeatPattern,
        confidence,
        extractedText,
        appliedEntityType,
        appliedEntityId,
        externalRef,
        metadataJson,
        strength,
        surfaceState,
        createdAt,
        updatedAt,
        trashedAt,
        trashedWithSourceNote
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiSuggestionEntry &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.noteRevision == this.noteRevision &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.title == this.title &&
          other.details == this.details &&
          other.category == this.category &&
          other.commandIntent == this.commandIntent &&
          other.suggestedDestination == this.suggestedDestination &&
          other.dueAt == this.dueAt &&
          other.startAt == this.startAt &&
          other.endAt == this.endAt &&
          other.repeatPattern == this.repeatPattern &&
          other.confidence == this.confidence &&
          other.extractedText == this.extractedText &&
          other.appliedEntityType == this.appliedEntityType &&
          other.appliedEntityId == this.appliedEntityId &&
          other.externalRef == this.externalRef &&
          other.metadataJson == this.metadataJson &&
          other.strength == this.strength &&
          other.surfaceState == this.surfaceState &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.trashedAt == this.trashedAt &&
          other.trashedWithSourceNote == this.trashedWithSourceNote);
}

class AiSuggestionsCompanion extends UpdateCompanion<AiSuggestionEntry> {
  final Value<int> id;
  final Value<int> sourceNoteId;
  final Value<int> noteRevision;
  final Value<String> kind;
  final Value<String> status;
  final Value<String> title;
  final Value<String?> details;
  final Value<String?> category;
  final Value<String?> commandIntent;
  final Value<String?> suggestedDestination;
  final Value<DateTime?> dueAt;
  final Value<DateTime?> startAt;
  final Value<DateTime?> endAt;
  final Value<String?> repeatPattern;
  final Value<double?> confidence;
  final Value<String?> extractedText;
  final Value<String?> appliedEntityType;
  final Value<int?> appliedEntityId;
  final Value<String?> externalRef;
  final Value<String?> metadataJson;
  final Value<String> strength;
  final Value<String> surfaceState;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> trashedAt;
  final Value<bool> trashedWithSourceNote;
  const AiSuggestionsCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.noteRevision = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.category = const Value.absent(),
    this.commandIntent = const Value.absent(),
    this.suggestedDestination = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.confidence = const Value.absent(),
    this.extractedText = const Value.absent(),
    this.appliedEntityType = const Value.absent(),
    this.appliedEntityId = const Value.absent(),
    this.externalRef = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.strength = const Value.absent(),
    this.surfaceState = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.trashedWithSourceNote = const Value.absent(),
  });
  AiSuggestionsCompanion.insert({
    this.id = const Value.absent(),
    required int sourceNoteId,
    required int noteRevision,
    required String kind,
    this.status = const Value.absent(),
    required String title,
    this.details = const Value.absent(),
    this.category = const Value.absent(),
    this.commandIntent = const Value.absent(),
    this.suggestedDestination = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.startAt = const Value.absent(),
    this.endAt = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.confidence = const Value.absent(),
    this.extractedText = const Value.absent(),
    this.appliedEntityType = const Value.absent(),
    this.appliedEntityId = const Value.absent(),
    this.externalRef = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.strength = const Value.absent(),
    this.surfaceState = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.trashedWithSourceNote = const Value.absent(),
  })  : sourceNoteId = Value(sourceNoteId),
        noteRevision = Value(noteRevision),
        kind = Value(kind),
        title = Value(title);
  static Insertable<AiSuggestionEntry> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<int>? noteRevision,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? title,
    Expression<String>? details,
    Expression<String>? category,
    Expression<String>? commandIntent,
    Expression<String>? suggestedDestination,
    Expression<DateTime>? dueAt,
    Expression<DateTime>? startAt,
    Expression<DateTime>? endAt,
    Expression<String>? repeatPattern,
    Expression<double>? confidence,
    Expression<String>? extractedText,
    Expression<String>? appliedEntityType,
    Expression<int>? appliedEntityId,
    Expression<String>? externalRef,
    Expression<String>? metadataJson,
    Expression<String>? strength,
    Expression<String>? surfaceState,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? trashedAt,
    Expression<bool>? trashedWithSourceNote,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (noteRevision != null) 'note_revision': noteRevision,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (category != null) 'category': category,
      if (commandIntent != null) 'command_intent': commandIntent,
      if (suggestedDestination != null)
        'suggested_destination': suggestedDestination,
      if (dueAt != null) 'due_at': dueAt,
      if (startAt != null) 'start_at': startAt,
      if (endAt != null) 'end_at': endAt,
      if (repeatPattern != null) 'repeat_pattern': repeatPattern,
      if (confidence != null) 'confidence': confidence,
      if (extractedText != null) 'extracted_text': extractedText,
      if (appliedEntityType != null) 'applied_entity_type': appliedEntityType,
      if (appliedEntityId != null) 'applied_entity_id': appliedEntityId,
      if (externalRef != null) 'external_ref': externalRef,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (strength != null) 'strength': strength,
      if (surfaceState != null) 'surface_state': surfaceState,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (trashedWithSourceNote != null)
        'trashed_with_source_note': trashedWithSourceNote,
    });
  }

  AiSuggestionsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sourceNoteId,
      Value<int>? noteRevision,
      Value<String>? kind,
      Value<String>? status,
      Value<String>? title,
      Value<String?>? details,
      Value<String?>? category,
      Value<String?>? commandIntent,
      Value<String?>? suggestedDestination,
      Value<DateTime?>? dueAt,
      Value<DateTime?>? startAt,
      Value<DateTime?>? endAt,
      Value<String?>? repeatPattern,
      Value<double?>? confidence,
      Value<String?>? extractedText,
      Value<String?>? appliedEntityType,
      Value<int?>? appliedEntityId,
      Value<String?>? externalRef,
      Value<String?>? metadataJson,
      Value<String>? strength,
      Value<String>? surfaceState,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<DateTime?>? trashedAt,
      Value<bool>? trashedWithSourceNote}) {
    return AiSuggestionsCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      noteRevision: noteRevision ?? this.noteRevision,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      title: title ?? this.title,
      details: details ?? this.details,
      category: category ?? this.category,
      commandIntent: commandIntent ?? this.commandIntent,
      suggestedDestination: suggestedDestination ?? this.suggestedDestination,
      dueAt: dueAt ?? this.dueAt,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      confidence: confidence ?? this.confidence,
      extractedText: extractedText ?? this.extractedText,
      appliedEntityType: appliedEntityType ?? this.appliedEntityType,
      appliedEntityId: appliedEntityId ?? this.appliedEntityId,
      externalRef: externalRef ?? this.externalRef,
      metadataJson: metadataJson ?? this.metadataJson,
      strength: strength ?? this.strength,
      surfaceState: surfaceState ?? this.surfaceState,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      trashedAt: trashedAt ?? this.trashedAt,
      trashedWithSourceNote:
          trashedWithSourceNote ?? this.trashedWithSourceNote,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceNoteId.present) {
      map['source_note_id'] = Variable<int>(sourceNoteId.value);
    }
    if (noteRevision.present) {
      map['note_revision'] = Variable<int>(noteRevision.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (details.present) {
      map['details'] = Variable<String>(details.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (commandIntent.present) {
      map['command_intent'] = Variable<String>(commandIntent.value);
    }
    if (suggestedDestination.present) {
      map['suggested_destination'] =
          Variable<String>(suggestedDestination.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<DateTime>(dueAt.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<DateTime>(startAt.value);
    }
    if (endAt.present) {
      map['end_at'] = Variable<DateTime>(endAt.value);
    }
    if (repeatPattern.present) {
      map['repeat_pattern'] = Variable<String>(repeatPattern.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (extractedText.present) {
      map['extracted_text'] = Variable<String>(extractedText.value);
    }
    if (appliedEntityType.present) {
      map['applied_entity_type'] = Variable<String>(appliedEntityType.value);
    }
    if (appliedEntityId.present) {
      map['applied_entity_id'] = Variable<int>(appliedEntityId.value);
    }
    if (externalRef.present) {
      map['external_ref'] = Variable<String>(externalRef.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (strength.present) {
      map['strength'] = Variable<String>(strength.value);
    }
    if (surfaceState.present) {
      map['surface_state'] = Variable<String>(surfaceState.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (trashedWithSourceNote.present) {
      map['trashed_with_source_note'] =
          Variable<bool>(trashedWithSourceNote.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiSuggestionsCompanion(')
          ..write('id: $id, ')
          ..write('sourceNoteId: $sourceNoteId, ')
          ..write('noteRevision: $noteRevision, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('category: $category, ')
          ..write('commandIntent: $commandIntent, ')
          ..write('suggestedDestination: $suggestedDestination, ')
          ..write('dueAt: $dueAt, ')
          ..write('startAt: $startAt, ')
          ..write('endAt: $endAt, ')
          ..write('repeatPattern: $repeatPattern, ')
          ..write('confidence: $confidence, ')
          ..write('extractedText: $extractedText, ')
          ..write('appliedEntityType: $appliedEntityType, ')
          ..write('appliedEntityId: $appliedEntityId, ')
          ..write('externalRef: $externalRef, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('strength: $strength, ')
          ..write('surfaceState: $surfaceState, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('trashedWithSourceNote: $trashedWithSourceNote')
          ..write(')'))
        .toString();
  }
}

class $LabelsTable extends Labels with TableInfo<$LabelsTable, AppLabel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LabelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _defaultColorIndexMeta =
      const VerificationMeta('defaultColorIndex');
  @override
  late final GeneratedColumn<int> defaultColorIndex = GeneratedColumn<int>(
      'default_color_index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [name, defaultColorIndex, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'labels';
  @override
  VerificationContext validateIntegrity(Insertable<AppLabel> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('default_color_index')) {
      context.handle(
          _defaultColorIndexMeta,
          defaultColorIndex.isAcceptableOrUnknown(
              data['default_color_index']!, _defaultColorIndexMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  AppLabel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppLabel(
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      defaultColorIndex: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}default_color_index']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $LabelsTable createAlias(String alias) {
    return $LabelsTable(attachedDatabase, alias);
  }
}

class AppLabel extends DataClass implements Insertable<AppLabel> {
  final String name;
  final int? defaultColorIndex;
  final DateTime createdAt;
  const AppLabel(
      {required this.name, this.defaultColorIndex, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || defaultColorIndex != null) {
      map['default_color_index'] = Variable<int>(defaultColorIndex);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  LabelsCompanion toCompanion(bool nullToAbsent) {
    return LabelsCompanion(
      name: Value(name),
      defaultColorIndex: defaultColorIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(defaultColorIndex),
      createdAt: Value(createdAt),
    );
  }

  factory AppLabel.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppLabel(
      name: serializer.fromJson<String>(json['name']),
      defaultColorIndex: serializer.fromJson<int?>(json['defaultColorIndex']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'defaultColorIndex': serializer.toJson<int?>(defaultColorIndex),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AppLabel copyWith(
          {String? name,
          Value<int?> defaultColorIndex = const Value.absent(),
          DateTime? createdAt}) =>
      AppLabel(
        name: name ?? this.name,
        defaultColorIndex: defaultColorIndex.present
            ? defaultColorIndex.value
            : this.defaultColorIndex,
        createdAt: createdAt ?? this.createdAt,
      );
  AppLabel copyWithCompanion(LabelsCompanion data) {
    return AppLabel(
      name: data.name.present ? data.name.value : this.name,
      defaultColorIndex: data.defaultColorIndex.present
          ? data.defaultColorIndex.value
          : this.defaultColorIndex,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppLabel(')
          ..write('name: $name, ')
          ..write('defaultColorIndex: $defaultColorIndex, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, defaultColorIndex, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppLabel &&
          other.name == this.name &&
          other.defaultColorIndex == this.defaultColorIndex &&
          other.createdAt == this.createdAt);
}

class LabelsCompanion extends UpdateCompanion<AppLabel> {
  final Value<String> name;
  final Value<int?> defaultColorIndex;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const LabelsCompanion({
    this.name = const Value.absent(),
    this.defaultColorIndex = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LabelsCompanion.insert({
    required String name,
    this.defaultColorIndex = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : name = Value(name);
  static Insertable<AppLabel> custom({
    Expression<String>? name,
    Expression<int>? defaultColorIndex,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (defaultColorIndex != null) 'default_color_index': defaultColorIndex,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LabelsCompanion copyWith(
      {Value<String>? name,
      Value<int?>? defaultColorIndex,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return LabelsCompanion(
      name: name ?? this.name,
      defaultColorIndex: defaultColorIndex ?? this.defaultColorIndex,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (defaultColorIndex.present) {
      map['default_color_index'] = Variable<int>(defaultColorIndex.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LabelsCompanion(')
          ..write('name: $name, ')
          ..write('defaultColorIndex: $defaultColorIndex, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PinnedLabelsTable extends PinnedLabels
    with TableInfo<$PinnedLabelsTable, PinnedLabel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PinnedLabelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
      'label', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [label, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pinned_labels';
  @override
  VerificationContext validateIntegrity(Insertable<PinnedLabel> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('label')) {
      context.handle(
          _labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {label};
  @override
  PinnedLabel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PinnedLabel(
      label: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}label'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $PinnedLabelsTable createAlias(String alias) {
    return $PinnedLabelsTable(attachedDatabase, alias);
  }
}

class PinnedLabel extends DataClass implements Insertable<PinnedLabel> {
  final String label;
  final DateTime createdAt;
  const PinnedLabel({required this.label, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['label'] = Variable<String>(label);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PinnedLabelsCompanion toCompanion(bool nullToAbsent) {
    return PinnedLabelsCompanion(
      label: Value(label),
      createdAt: Value(createdAt),
    );
  }

  factory PinnedLabel.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PinnedLabel(
      label: serializer.fromJson<String>(json['label']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'label': serializer.toJson<String>(label),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PinnedLabel copyWith({String? label, DateTime? createdAt}) => PinnedLabel(
        label: label ?? this.label,
        createdAt: createdAt ?? this.createdAt,
      );
  PinnedLabel copyWithCompanion(PinnedLabelsCompanion data) {
    return PinnedLabel(
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PinnedLabel(')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(label, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PinnedLabel &&
          other.label == this.label &&
          other.createdAt == this.createdAt);
}

class PinnedLabelsCompanion extends UpdateCompanion<PinnedLabel> {
  final Value<String> label;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PinnedLabelsCompanion({
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PinnedLabelsCompanion.insert({
    required String label,
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : label = Value(label);
  static Insertable<PinnedLabel> custom({
    Expression<String>? label,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PinnedLabelsCompanion copyWith(
      {Value<String>? label, Value<DateTime>? createdAt, Value<int>? rowid}) {
    return PinnedLabelsCompanion(
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PinnedLabelsCompanion(')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AiChatConversationsTable extends AiChatConversations
    with TableInfo<$AiChatConversationsTable, AiChatConversation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiChatConversationsTable(this.attachedDatabase, [this._alias]);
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
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('New chat'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [id, title, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_chat_conversations';
  @override
  VerificationContext validateIntegrity(Insertable<AiChatConversation> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiChatConversation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiChatConversation(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $AiChatConversationsTable createAlias(String alias) {
    return $AiChatConversationsTable(attachedDatabase, alias);
  }
}

class AiChatConversation extends DataClass
    implements Insertable<AiChatConversation> {
  final int id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  const AiChatConversation(
      {required this.id,
      required this.title,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AiChatConversationsCompanion toCompanion(bool nullToAbsent) {
    return AiChatConversationsCompanion(
      id: Value(id),
      title: Value(title),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory AiChatConversation.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiChatConversation(
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AiChatConversation copyWith(
          {int? id, String? title, DateTime? createdAt, DateTime? updatedAt}) =>
      AiChatConversation(
        id: id ?? this.id,
        title: title ?? this.title,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  AiChatConversation copyWithCompanion(AiChatConversationsCompanion data) {
    return AiChatConversation(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiChatConversation(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiChatConversation &&
          other.id == this.id &&
          other.title == this.title &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class AiChatConversationsCompanion extends UpdateCompanion<AiChatConversation> {
  final Value<int> id;
  final Value<String> title;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  const AiChatConversationsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  AiChatConversationsCompanion.insert({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  static Insertable<AiChatConversation> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  AiChatConversationsCompanion copyWith(
      {Value<int>? id,
      Value<String>? title,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt}) {
    return AiChatConversationsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiChatConversationsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $AiChatMessagesTable extends AiChatMessages
    with TableInfo<$AiChatMessagesTable, AiChatMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiChatMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _conversationIdMeta =
      const VerificationMeta('conversationId');
  @override
  late final GeneratedColumn<int> conversationId = GeneratedColumn<int>(
      'conversation_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      $customConstraints: 'NOT NULL REFERENCES ai_chat_conversations(id)');
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
      'role', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _contentMeta =
      const VerificationMeta('content');
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
      'text', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _attachmentPathMeta =
      const VerificationMeta('attachmentPath');
  @override
  late final GeneratedColumn<String> attachmentPath = GeneratedColumn<String>(
      'attachment_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _thinkingMeta =
      const VerificationMeta('thinking');
  @override
  late final GeneratedColumn<String> thinking = GeneratedColumn<String>(
      'thinking', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('sent'));
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
      'error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        conversationId,
        role,
        content,
        attachmentPath,
        thinking,
        status,
        error,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_chat_messages';
  @override
  VerificationContext validateIntegrity(Insertable<AiChatMessage> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
          _conversationIdMeta,
          conversationId.isAcceptableOrUnknown(
              data['conversation_id']!, _conversationIdMeta));
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
          _roleMeta, role.isAcceptableOrUnknown(data['role']!, _roleMeta));
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('text')) {
      context.handle(_contentMeta,
          content.isAcceptableOrUnknown(data['text']!, _contentMeta));
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('attachment_path')) {
      context.handle(
          _attachmentPathMeta,
          attachmentPath.isAcceptableOrUnknown(
              data['attachment_path']!, _attachmentPathMeta));
    }
    if (data.containsKey('thinking')) {
      context.handle(_thinkingMeta,
          thinking.isAcceptableOrUnknown(data['thinking']!, _thinkingMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('error')) {
      context.handle(
          _errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiChatMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiChatMessage(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      conversationId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}conversation_id'])!,
      role: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}role'])!,
      content: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}text'])!,
      attachmentPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}attachment_path']),
      thinking: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}thinking']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      error: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $AiChatMessagesTable createAlias(String alias) {
    return $AiChatMessagesTable(attachedDatabase, alias);
  }
}

class AiChatMessage extends DataClass implements Insertable<AiChatMessage> {
  final int id;
  final int conversationId;
  final String role;
  final String content;
  final String? attachmentPath;
  final String? thinking;
  final String status;
  final String? error;
  final DateTime createdAt;
  const AiChatMessage(
      {required this.id,
      required this.conversationId,
      required this.role,
      required this.content,
      this.attachmentPath,
      this.thinking,
      required this.status,
      this.error,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['conversation_id'] = Variable<int>(conversationId);
    map['role'] = Variable<String>(role);
    map['text'] = Variable<String>(content);
    if (!nullToAbsent || attachmentPath != null) {
      map['attachment_path'] = Variable<String>(attachmentPath);
    }
    if (!nullToAbsent || thinking != null) {
      map['thinking'] = Variable<String>(thinking);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  AiChatMessagesCompanion toCompanion(bool nullToAbsent) {
    return AiChatMessagesCompanion(
      id: Value(id),
      conversationId: Value(conversationId),
      role: Value(role),
      content: Value(content),
      attachmentPath: attachmentPath == null && nullToAbsent
          ? const Value.absent()
          : Value(attachmentPath),
      thinking: thinking == null && nullToAbsent
          ? const Value.absent()
          : Value(thinking),
      status: Value(status),
      error:
          error == null && nullToAbsent ? const Value.absent() : Value(error),
      createdAt: Value(createdAt),
    );
  }

  factory AiChatMessage.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiChatMessage(
      id: serializer.fromJson<int>(json['id']),
      conversationId: serializer.fromJson<int>(json['conversationId']),
      role: serializer.fromJson<String>(json['role']),
      content: serializer.fromJson<String>(json['content']),
      attachmentPath: serializer.fromJson<String?>(json['attachmentPath']),
      thinking: serializer.fromJson<String?>(json['thinking']),
      status: serializer.fromJson<String>(json['status']),
      error: serializer.fromJson<String?>(json['error']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'conversationId': serializer.toJson<int>(conversationId),
      'role': serializer.toJson<String>(role),
      'content': serializer.toJson<String>(content),
      'attachmentPath': serializer.toJson<String?>(attachmentPath),
      'thinking': serializer.toJson<String?>(thinking),
      'status': serializer.toJson<String>(status),
      'error': serializer.toJson<String?>(error),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AiChatMessage copyWith(
          {int? id,
          int? conversationId,
          String? role,
          String? content,
          Value<String?> attachmentPath = const Value.absent(),
          Value<String?> thinking = const Value.absent(),
          String? status,
          Value<String?> error = const Value.absent(),
          DateTime? createdAt}) =>
      AiChatMessage(
        id: id ?? this.id,
        conversationId: conversationId ?? this.conversationId,
        role: role ?? this.role,
        content: content ?? this.content,
        attachmentPath:
            attachmentPath.present ? attachmentPath.value : this.attachmentPath,
        thinking: thinking.present ? thinking.value : this.thinking,
        status: status ?? this.status,
        error: error.present ? error.value : this.error,
        createdAt: createdAt ?? this.createdAt,
      );
  AiChatMessage copyWithCompanion(AiChatMessagesCompanion data) {
    return AiChatMessage(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      role: data.role.present ? data.role.value : this.role,
      content: data.content.present ? data.content.value : this.content,
      attachmentPath: data.attachmentPath.present
          ? data.attachmentPath.value
          : this.attachmentPath,
      thinking: data.thinking.present ? data.thinking.value : this.thinking,
      status: data.status.present ? data.status.value : this.status,
      error: data.error.present ? data.error.value : this.error,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiChatMessage(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('role: $role, ')
          ..write('content: $content, ')
          ..write('attachmentPath: $attachmentPath, ')
          ..write('thinking: $thinking, ')
          ..write('status: $status, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, conversationId, role, content,
      attachmentPath, thinking, status, error, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiChatMessage &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.role == this.role &&
          other.content == this.content &&
          other.attachmentPath == this.attachmentPath &&
          other.thinking == this.thinking &&
          other.status == this.status &&
          other.error == this.error &&
          other.createdAt == this.createdAt);
}

class AiChatMessagesCompanion extends UpdateCompanion<AiChatMessage> {
  final Value<int> id;
  final Value<int> conversationId;
  final Value<String> role;
  final Value<String> content;
  final Value<String?> attachmentPath;
  final Value<String?> thinking;
  final Value<String> status;
  final Value<String?> error;
  final Value<DateTime> createdAt;
  const AiChatMessagesCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.role = const Value.absent(),
    this.content = const Value.absent(),
    this.attachmentPath = const Value.absent(),
    this.thinking = const Value.absent(),
    this.status = const Value.absent(),
    this.error = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  AiChatMessagesCompanion.insert({
    this.id = const Value.absent(),
    required int conversationId,
    required String role,
    required String content,
    this.attachmentPath = const Value.absent(),
    this.thinking = const Value.absent(),
    this.status = const Value.absent(),
    this.error = const Value.absent(),
    this.createdAt = const Value.absent(),
  })  : conversationId = Value(conversationId),
        role = Value(role),
        content = Value(content);
  static Insertable<AiChatMessage> custom({
    Expression<int>? id,
    Expression<int>? conversationId,
    Expression<String>? role,
    Expression<String>? content,
    Expression<String>? attachmentPath,
    Expression<String>? thinking,
    Expression<String>? status,
    Expression<String>? error,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (role != null) 'role': role,
      if (content != null) 'text': content,
      if (attachmentPath != null) 'attachment_path': attachmentPath,
      if (thinking != null) 'thinking': thinking,
      if (status != null) 'status': status,
      if (error != null) 'error': error,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  AiChatMessagesCompanion copyWith(
      {Value<int>? id,
      Value<int>? conversationId,
      Value<String>? role,
      Value<String>? content,
      Value<String?>? attachmentPath,
      Value<String?>? thinking,
      Value<String>? status,
      Value<String?>? error,
      Value<DateTime>? createdAt}) {
    return AiChatMessagesCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      role: role ?? this.role,
      content: content ?? this.content,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      thinking: thinking ?? this.thinking,
      status: status ?? this.status,
      error: error ?? this.error,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<int>(conversationId.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (attachmentPath.present) {
      map['attachment_path'] = Variable<String>(attachmentPath.value);
    }
    if (thinking.present) {
      map['thinking'] = Variable<String>(thinking.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiChatMessagesCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('role: $role, ')
          ..write('content: $content, ')
          ..write('attachmentPath: $attachmentPath, ')
          ..write('thinking: $thinking, ')
          ..write('status: $status, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $AiModelLibraryTable extends AiModelLibrary
    with TableInfo<$AiModelLibraryTable, AiManagedModel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiModelLibraryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _modelIdMeta =
      const VerificationMeta('modelId');
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
      'model_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _displayNameMeta =
      const VerificationMeta('displayName');
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
      'display_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelFileNameMeta =
      const VerificationMeta('modelFileName');
  @override
  late final GeneratedColumn<String> modelFileName = GeneratedColumn<String>(
      'model_file_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _quantizationMeta =
      const VerificationMeta('quantization');
  @override
  late final GeneratedColumn<String> quantization = GeneratedColumn<String>(
      'quantization', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _runtimeCompatibilityVersionMeta =
      const VerificationMeta('runtimeCompatibilityVersion');
  @override
  late final GeneratedColumn<String> runtimeCompatibilityVersion =
      GeneratedColumn<String>(
          'runtime_compatibility_version', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _installSourceMeta =
      const VerificationMeta('installSource');
  @override
  late final GeneratedColumn<String> installSource = GeneratedColumn<String>(
      'install_source', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bundledAssetPathMeta =
      const VerificationMeta('bundledAssetPath');
  @override
  late final GeneratedColumn<String> bundledAssetPath = GeneratedColumn<String>(
      'bundled_asset_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _artifactManifestJsonMeta =
      const VerificationMeta('artifactManifestJson');
  @override
  late final GeneratedColumn<String> artifactManifestJson =
      GeneratedColumn<String>('artifact_manifest_json', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _checksumMeta =
      const VerificationMeta('checksum');
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
      'checksum', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _expectedSizeBytesMeta =
      const VerificationMeta('expectedSizeBytes');
  @override
  late final GeneratedColumn<int> expectedSizeBytes = GeneratedColumn<int>(
      'expected_size_bytes', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _installStateMeta =
      const VerificationMeta('installState');
  @override
  late final GeneratedColumn<String> installState = GeneratedColumn<String>(
      'install_state', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('not_installed'));
  static const VerificationMeta _isActiveMeta =
      const VerificationMeta('isActive');
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
      'is_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_active" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isUserPreferredMeta =
      const VerificationMeta('isUserPreferred');
  @override
  late final GeneratedColumn<bool> isUserPreferred = GeneratedColumn<bool>(
      'is_user_preferred', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_user_preferred" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isPreinstalledMeta =
      const VerificationMeta('isPreinstalled');
  @override
  late final GeneratedColumn<bool> isPreinstalled = GeneratedColumn<bool>(
      'is_preinstalled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_preinstalled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _installedPathMeta =
      const VerificationMeta('installedPath');
  @override
  late final GeneratedColumn<String> installedPath = GeneratedColumn<String>(
      'installed_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _downloadedBytesMeta =
      const VerificationMeta('downloadedBytes');
  @override
  late final GeneratedColumn<int> downloadedBytes = GeneratedColumn<int>(
      'downloaded_bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _downloadTotalBytesMeta =
      const VerificationMeta('downloadTotalBytes');
  @override
  late final GeneratedColumn<int> downloadTotalBytes = GeneratedColumn<int>(
      'download_total_bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _downloadTaskIdMeta =
      const VerificationMeta('downloadTaskId');
  @override
  late final GeneratedColumn<int> downloadTaskId = GeneratedColumn<int>(
      'download_task_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _downloadStagingPathMeta =
      const VerificationMeta('downloadStagingPath');
  @override
  late final GeneratedColumn<String> downloadStagingPath =
      GeneratedColumn<String>('download_staging_path', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _downloadStatusDetailMeta =
      const VerificationMeta('downloadStatusDetail');
  @override
  late final GeneratedColumn<String> downloadStatusDetail =
      GeneratedColumn<String>('download_status_detail', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _downloadRetryCountMeta =
      const VerificationMeta('downloadRetryCount');
  @override
  late final GeneratedColumn<int> downloadRetryCount = GeneratedColumn<int>(
      'download_retry_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _installedAtMeta =
      const VerificationMeta('installedAt');
  @override
  late final GeneratedColumn<DateTime> installedAt = GeneratedColumn<DateTime>(
      'installed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        modelId,
        displayName,
        modelFileName,
        quantization,
        runtimeCompatibilityVersion,
        installSource,
        bundledAssetPath,
        artifactManifestJson,
        checksum,
        expectedSizeBytes,
        installState,
        isActive,
        isUserPreferred,
        isPreinstalled,
        installedPath,
        downloadedBytes,
        downloadTotalBytes,
        downloadTaskId,
        downloadStagingPath,
        downloadStatusDetail,
        downloadRetryCount,
        installedAt,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_model_library';
  @override
  VerificationContext validateIntegrity(Insertable<AiManagedModel> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('model_id')) {
      context.handle(_modelIdMeta,
          modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta));
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
          _displayNameMeta,
          displayName.isAcceptableOrUnknown(
              data['display_name']!, _displayNameMeta));
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('model_file_name')) {
      context.handle(
          _modelFileNameMeta,
          modelFileName.isAcceptableOrUnknown(
              data['model_file_name']!, _modelFileNameMeta));
    } else if (isInserting) {
      context.missing(_modelFileNameMeta);
    }
    if (data.containsKey('quantization')) {
      context.handle(
          _quantizationMeta,
          quantization.isAcceptableOrUnknown(
              data['quantization']!, _quantizationMeta));
    } else if (isInserting) {
      context.missing(_quantizationMeta);
    }
    if (data.containsKey('runtime_compatibility_version')) {
      context.handle(
          _runtimeCompatibilityVersionMeta,
          runtimeCompatibilityVersion.isAcceptableOrUnknown(
              data['runtime_compatibility_version']!,
              _runtimeCompatibilityVersionMeta));
    } else if (isInserting) {
      context.missing(_runtimeCompatibilityVersionMeta);
    }
    if (data.containsKey('install_source')) {
      context.handle(
          _installSourceMeta,
          installSource.isAcceptableOrUnknown(
              data['install_source']!, _installSourceMeta));
    } else if (isInserting) {
      context.missing(_installSourceMeta);
    }
    if (data.containsKey('bundled_asset_path')) {
      context.handle(
          _bundledAssetPathMeta,
          bundledAssetPath.isAcceptableOrUnknown(
              data['bundled_asset_path']!, _bundledAssetPathMeta));
    }
    if (data.containsKey('artifact_manifest_json')) {
      context.handle(
          _artifactManifestJsonMeta,
          artifactManifestJson.isAcceptableOrUnknown(
              data['artifact_manifest_json']!, _artifactManifestJsonMeta));
    } else if (isInserting) {
      context.missing(_artifactManifestJsonMeta);
    }
    if (data.containsKey('checksum')) {
      context.handle(_checksumMeta,
          checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta));
    }
    if (data.containsKey('expected_size_bytes')) {
      context.handle(
          _expectedSizeBytesMeta,
          expectedSizeBytes.isAcceptableOrUnknown(
              data['expected_size_bytes']!, _expectedSizeBytesMeta));
    } else if (isInserting) {
      context.missing(_expectedSizeBytesMeta);
    }
    if (data.containsKey('install_state')) {
      context.handle(
          _installStateMeta,
          installState.isAcceptableOrUnknown(
              data['install_state']!, _installStateMeta));
    }
    if (data.containsKey('is_active')) {
      context.handle(_isActiveMeta,
          isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta));
    }
    if (data.containsKey('is_user_preferred')) {
      context.handle(
          _isUserPreferredMeta,
          isUserPreferred.isAcceptableOrUnknown(
              data['is_user_preferred']!, _isUserPreferredMeta));
    }
    if (data.containsKey('is_preinstalled')) {
      context.handle(
          _isPreinstalledMeta,
          isPreinstalled.isAcceptableOrUnknown(
              data['is_preinstalled']!, _isPreinstalledMeta));
    }
    if (data.containsKey('installed_path')) {
      context.handle(
          _installedPathMeta,
          installedPath.isAcceptableOrUnknown(
              data['installed_path']!, _installedPathMeta));
    }
    if (data.containsKey('downloaded_bytes')) {
      context.handle(
          _downloadedBytesMeta,
          downloadedBytes.isAcceptableOrUnknown(
              data['downloaded_bytes']!, _downloadedBytesMeta));
    }
    if (data.containsKey('download_total_bytes')) {
      context.handle(
          _downloadTotalBytesMeta,
          downloadTotalBytes.isAcceptableOrUnknown(
              data['download_total_bytes']!, _downloadTotalBytesMeta));
    }
    if (data.containsKey('download_task_id')) {
      context.handle(
          _downloadTaskIdMeta,
          downloadTaskId.isAcceptableOrUnknown(
              data['download_task_id']!, _downloadTaskIdMeta));
    }
    if (data.containsKey('download_staging_path')) {
      context.handle(
          _downloadStagingPathMeta,
          downloadStagingPath.isAcceptableOrUnknown(
              data['download_staging_path']!, _downloadStagingPathMeta));
    }
    if (data.containsKey('download_status_detail')) {
      context.handle(
          _downloadStatusDetailMeta,
          downloadStatusDetail.isAcceptableOrUnknown(
              data['download_status_detail']!, _downloadStatusDetailMeta));
    }
    if (data.containsKey('download_retry_count')) {
      context.handle(
          _downloadRetryCountMeta,
          downloadRetryCount.isAcceptableOrUnknown(
              data['download_retry_count']!, _downloadRetryCountMeta));
    }
    if (data.containsKey('installed_at')) {
      context.handle(
          _installedAtMeta,
          installedAt.isAcceptableOrUnknown(
              data['installed_at']!, _installedAtMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {modelId};
  @override
  AiManagedModel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiManagedModel(
      modelId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model_id'])!,
      displayName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}display_name'])!,
      modelFileName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}model_file_name'])!,
      quantization: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}quantization'])!,
      runtimeCompatibilityVersion: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}runtime_compatibility_version'])!,
      installSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_source'])!,
      bundledAssetPath: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}bundled_asset_path']),
      artifactManifestJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}artifact_manifest_json'])!,
      checksum: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}checksum']),
      expectedSizeBytes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}expected_size_bytes'])!,
      installState: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_state'])!,
      isActive: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_active'])!,
      isUserPreferred: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}is_user_preferred'])!,
      isPreinstalled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_preinstalled'])!,
      installedPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}installed_path']),
      downloadedBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}downloaded_bytes']),
      downloadTotalBytes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}download_total_bytes']),
      downloadTaskId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}download_task_id']),
      downloadStagingPath: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}download_staging_path']),
      downloadStatusDetail: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}download_status_detail']),
      downloadRetryCount: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}download_retry_count'])!,
      installedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}installed_at']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $AiModelLibraryTable createAlias(String alias) {
    return $AiModelLibraryTable(attachedDatabase, alias);
  }
}

class AiManagedModel extends DataClass implements Insertable<AiManagedModel> {
  final String modelId;
  final String displayName;
  final String modelFileName;
  final String quantization;
  final String runtimeCompatibilityVersion;
  final String installSource;
  final String? bundledAssetPath;
  final String artifactManifestJson;
  final String? checksum;
  final int expectedSizeBytes;
  final String installState;
  final bool isActive;
  final bool isUserPreferred;
  final bool isPreinstalled;
  final String? installedPath;
  final int? downloadedBytes;
  final int? downloadTotalBytes;
  final int? downloadTaskId;
  final String? downloadStagingPath;
  final String? downloadStatusDetail;
  final int downloadRetryCount;
  final DateTime? installedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const AiManagedModel(
      {required this.modelId,
      required this.displayName,
      required this.modelFileName,
      required this.quantization,
      required this.runtimeCompatibilityVersion,
      required this.installSource,
      this.bundledAssetPath,
      required this.artifactManifestJson,
      this.checksum,
      required this.expectedSizeBytes,
      required this.installState,
      required this.isActive,
      required this.isUserPreferred,
      required this.isPreinstalled,
      this.installedPath,
      this.downloadedBytes,
      this.downloadTotalBytes,
      this.downloadTaskId,
      this.downloadStagingPath,
      this.downloadStatusDetail,
      required this.downloadRetryCount,
      this.installedAt,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['model_id'] = Variable<String>(modelId);
    map['display_name'] = Variable<String>(displayName);
    map['model_file_name'] = Variable<String>(modelFileName);
    map['quantization'] = Variable<String>(quantization);
    map['runtime_compatibility_version'] =
        Variable<String>(runtimeCompatibilityVersion);
    map['install_source'] = Variable<String>(installSource);
    if (!nullToAbsent || bundledAssetPath != null) {
      map['bundled_asset_path'] = Variable<String>(bundledAssetPath);
    }
    map['artifact_manifest_json'] = Variable<String>(artifactManifestJson);
    if (!nullToAbsent || checksum != null) {
      map['checksum'] = Variable<String>(checksum);
    }
    map['expected_size_bytes'] = Variable<int>(expectedSizeBytes);
    map['install_state'] = Variable<String>(installState);
    map['is_active'] = Variable<bool>(isActive);
    map['is_user_preferred'] = Variable<bool>(isUserPreferred);
    map['is_preinstalled'] = Variable<bool>(isPreinstalled);
    if (!nullToAbsent || installedPath != null) {
      map['installed_path'] = Variable<String>(installedPath);
    }
    if (!nullToAbsent || downloadedBytes != null) {
      map['downloaded_bytes'] = Variable<int>(downloadedBytes);
    }
    if (!nullToAbsent || downloadTotalBytes != null) {
      map['download_total_bytes'] = Variable<int>(downloadTotalBytes);
    }
    if (!nullToAbsent || downloadTaskId != null) {
      map['download_task_id'] = Variable<int>(downloadTaskId);
    }
    if (!nullToAbsent || downloadStagingPath != null) {
      map['download_staging_path'] = Variable<String>(downloadStagingPath);
    }
    if (!nullToAbsent || downloadStatusDetail != null) {
      map['download_status_detail'] = Variable<String>(downloadStatusDetail);
    }
    map['download_retry_count'] = Variable<int>(downloadRetryCount);
    if (!nullToAbsent || installedAt != null) {
      map['installed_at'] = Variable<DateTime>(installedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AiModelLibraryCompanion toCompanion(bool nullToAbsent) {
    return AiModelLibraryCompanion(
      modelId: Value(modelId),
      displayName: Value(displayName),
      modelFileName: Value(modelFileName),
      quantization: Value(quantization),
      runtimeCompatibilityVersion: Value(runtimeCompatibilityVersion),
      installSource: Value(installSource),
      bundledAssetPath: bundledAssetPath == null && nullToAbsent
          ? const Value.absent()
          : Value(bundledAssetPath),
      artifactManifestJson: Value(artifactManifestJson),
      checksum: checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(checksum),
      expectedSizeBytes: Value(expectedSizeBytes),
      installState: Value(installState),
      isActive: Value(isActive),
      isUserPreferred: Value(isUserPreferred),
      isPreinstalled: Value(isPreinstalled),
      installedPath: installedPath == null && nullToAbsent
          ? const Value.absent()
          : Value(installedPath),
      downloadedBytes: downloadedBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadedBytes),
      downloadTotalBytes: downloadTotalBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadTotalBytes),
      downloadTaskId: downloadTaskId == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadTaskId),
      downloadStagingPath: downloadStagingPath == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadStagingPath),
      downloadStatusDetail: downloadStatusDetail == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadStatusDetail),
      downloadRetryCount: Value(downloadRetryCount),
      installedAt: installedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(installedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory AiManagedModel.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiManagedModel(
      modelId: serializer.fromJson<String>(json['modelId']),
      displayName: serializer.fromJson<String>(json['displayName']),
      modelFileName: serializer.fromJson<String>(json['modelFileName']),
      quantization: serializer.fromJson<String>(json['quantization']),
      runtimeCompatibilityVersion:
          serializer.fromJson<String>(json['runtimeCompatibilityVersion']),
      installSource: serializer.fromJson<String>(json['installSource']),
      bundledAssetPath: serializer.fromJson<String?>(json['bundledAssetPath']),
      artifactManifestJson:
          serializer.fromJson<String>(json['artifactManifestJson']),
      checksum: serializer.fromJson<String?>(json['checksum']),
      expectedSizeBytes: serializer.fromJson<int>(json['expectedSizeBytes']),
      installState: serializer.fromJson<String>(json['installState']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      isUserPreferred: serializer.fromJson<bool>(json['isUserPreferred']),
      isPreinstalled: serializer.fromJson<bool>(json['isPreinstalled']),
      installedPath: serializer.fromJson<String?>(json['installedPath']),
      downloadedBytes: serializer.fromJson<int?>(json['downloadedBytes']),
      downloadTotalBytes: serializer.fromJson<int?>(json['downloadTotalBytes']),
      downloadTaskId: serializer.fromJson<int?>(json['downloadTaskId']),
      downloadStagingPath:
          serializer.fromJson<String?>(json['downloadStagingPath']),
      downloadStatusDetail:
          serializer.fromJson<String?>(json['downloadStatusDetail']),
      downloadRetryCount: serializer.fromJson<int>(json['downloadRetryCount']),
      installedAt: serializer.fromJson<DateTime?>(json['installedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'modelId': serializer.toJson<String>(modelId),
      'displayName': serializer.toJson<String>(displayName),
      'modelFileName': serializer.toJson<String>(modelFileName),
      'quantization': serializer.toJson<String>(quantization),
      'runtimeCompatibilityVersion':
          serializer.toJson<String>(runtimeCompatibilityVersion),
      'installSource': serializer.toJson<String>(installSource),
      'bundledAssetPath': serializer.toJson<String?>(bundledAssetPath),
      'artifactManifestJson': serializer.toJson<String>(artifactManifestJson),
      'checksum': serializer.toJson<String?>(checksum),
      'expectedSizeBytes': serializer.toJson<int>(expectedSizeBytes),
      'installState': serializer.toJson<String>(installState),
      'isActive': serializer.toJson<bool>(isActive),
      'isUserPreferred': serializer.toJson<bool>(isUserPreferred),
      'isPreinstalled': serializer.toJson<bool>(isPreinstalled),
      'installedPath': serializer.toJson<String?>(installedPath),
      'downloadedBytes': serializer.toJson<int?>(downloadedBytes),
      'downloadTotalBytes': serializer.toJson<int?>(downloadTotalBytes),
      'downloadTaskId': serializer.toJson<int?>(downloadTaskId),
      'downloadStagingPath': serializer.toJson<String?>(downloadStagingPath),
      'downloadStatusDetail': serializer.toJson<String?>(downloadStatusDetail),
      'downloadRetryCount': serializer.toJson<int>(downloadRetryCount),
      'installedAt': serializer.toJson<DateTime?>(installedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AiManagedModel copyWith(
          {String? modelId,
          String? displayName,
          String? modelFileName,
          String? quantization,
          String? runtimeCompatibilityVersion,
          String? installSource,
          Value<String?> bundledAssetPath = const Value.absent(),
          String? artifactManifestJson,
          Value<String?> checksum = const Value.absent(),
          int? expectedSizeBytes,
          String? installState,
          bool? isActive,
          bool? isUserPreferred,
          bool? isPreinstalled,
          Value<String?> installedPath = const Value.absent(),
          Value<int?> downloadedBytes = const Value.absent(),
          Value<int?> downloadTotalBytes = const Value.absent(),
          Value<int?> downloadTaskId = const Value.absent(),
          Value<String?> downloadStagingPath = const Value.absent(),
          Value<String?> downloadStatusDetail = const Value.absent(),
          int? downloadRetryCount,
          Value<DateTime?> installedAt = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      AiManagedModel(
        modelId: modelId ?? this.modelId,
        displayName: displayName ?? this.displayName,
        modelFileName: modelFileName ?? this.modelFileName,
        quantization: quantization ?? this.quantization,
        runtimeCompatibilityVersion:
            runtimeCompatibilityVersion ?? this.runtimeCompatibilityVersion,
        installSource: installSource ?? this.installSource,
        bundledAssetPath: bundledAssetPath.present
            ? bundledAssetPath.value
            : this.bundledAssetPath,
        artifactManifestJson: artifactManifestJson ?? this.artifactManifestJson,
        checksum: checksum.present ? checksum.value : this.checksum,
        expectedSizeBytes: expectedSizeBytes ?? this.expectedSizeBytes,
        installState: installState ?? this.installState,
        isActive: isActive ?? this.isActive,
        isUserPreferred: isUserPreferred ?? this.isUserPreferred,
        isPreinstalled: isPreinstalled ?? this.isPreinstalled,
        installedPath:
            installedPath.present ? installedPath.value : this.installedPath,
        downloadedBytes: downloadedBytes.present
            ? downloadedBytes.value
            : this.downloadedBytes,
        downloadTotalBytes: downloadTotalBytes.present
            ? downloadTotalBytes.value
            : this.downloadTotalBytes,
        downloadTaskId:
            downloadTaskId.present ? downloadTaskId.value : this.downloadTaskId,
        downloadStagingPath: downloadStagingPath.present
            ? downloadStagingPath.value
            : this.downloadStagingPath,
        downloadStatusDetail: downloadStatusDetail.present
            ? downloadStatusDetail.value
            : this.downloadStatusDetail,
        downloadRetryCount: downloadRetryCount ?? this.downloadRetryCount,
        installedAt: installedAt.present ? installedAt.value : this.installedAt,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  AiManagedModel copyWithCompanion(AiModelLibraryCompanion data) {
    return AiManagedModel(
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      displayName:
          data.displayName.present ? data.displayName.value : this.displayName,
      modelFileName: data.modelFileName.present
          ? data.modelFileName.value
          : this.modelFileName,
      quantization: data.quantization.present
          ? data.quantization.value
          : this.quantization,
      runtimeCompatibilityVersion: data.runtimeCompatibilityVersion.present
          ? data.runtimeCompatibilityVersion.value
          : this.runtimeCompatibilityVersion,
      installSource: data.installSource.present
          ? data.installSource.value
          : this.installSource,
      bundledAssetPath: data.bundledAssetPath.present
          ? data.bundledAssetPath.value
          : this.bundledAssetPath,
      artifactManifestJson: data.artifactManifestJson.present
          ? data.artifactManifestJson.value
          : this.artifactManifestJson,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      expectedSizeBytes: data.expectedSizeBytes.present
          ? data.expectedSizeBytes.value
          : this.expectedSizeBytes,
      installState: data.installState.present
          ? data.installState.value
          : this.installState,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      isUserPreferred: data.isUserPreferred.present
          ? data.isUserPreferred.value
          : this.isUserPreferred,
      isPreinstalled: data.isPreinstalled.present
          ? data.isPreinstalled.value
          : this.isPreinstalled,
      installedPath: data.installedPath.present
          ? data.installedPath.value
          : this.installedPath,
      downloadedBytes: data.downloadedBytes.present
          ? data.downloadedBytes.value
          : this.downloadedBytes,
      downloadTotalBytes: data.downloadTotalBytes.present
          ? data.downloadTotalBytes.value
          : this.downloadTotalBytes,
      downloadTaskId: data.downloadTaskId.present
          ? data.downloadTaskId.value
          : this.downloadTaskId,
      downloadStagingPath: data.downloadStagingPath.present
          ? data.downloadStagingPath.value
          : this.downloadStagingPath,
      downloadStatusDetail: data.downloadStatusDetail.present
          ? data.downloadStatusDetail.value
          : this.downloadStatusDetail,
      downloadRetryCount: data.downloadRetryCount.present
          ? data.downloadRetryCount.value
          : this.downloadRetryCount,
      installedAt:
          data.installedAt.present ? data.installedAt.value : this.installedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiManagedModel(')
          ..write('modelId: $modelId, ')
          ..write('displayName: $displayName, ')
          ..write('modelFileName: $modelFileName, ')
          ..write('quantization: $quantization, ')
          ..write('runtimeCompatibilityVersion: $runtimeCompatibilityVersion, ')
          ..write('installSource: $installSource, ')
          ..write('bundledAssetPath: $bundledAssetPath, ')
          ..write('artifactManifestJson: $artifactManifestJson, ')
          ..write('checksum: $checksum, ')
          ..write('expectedSizeBytes: $expectedSizeBytes, ')
          ..write('installState: $installState, ')
          ..write('isActive: $isActive, ')
          ..write('isUserPreferred: $isUserPreferred, ')
          ..write('isPreinstalled: $isPreinstalled, ')
          ..write('installedPath: $installedPath, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('downloadTotalBytes: $downloadTotalBytes, ')
          ..write('downloadTaskId: $downloadTaskId, ')
          ..write('downloadStagingPath: $downloadStagingPath, ')
          ..write('downloadStatusDetail: $downloadStatusDetail, ')
          ..write('downloadRetryCount: $downloadRetryCount, ')
          ..write('installedAt: $installedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        modelId,
        displayName,
        modelFileName,
        quantization,
        runtimeCompatibilityVersion,
        installSource,
        bundledAssetPath,
        artifactManifestJson,
        checksum,
        expectedSizeBytes,
        installState,
        isActive,
        isUserPreferred,
        isPreinstalled,
        installedPath,
        downloadedBytes,
        downloadTotalBytes,
        downloadTaskId,
        downloadStagingPath,
        downloadStatusDetail,
        downloadRetryCount,
        installedAt,
        createdAt,
        updatedAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiManagedModel &&
          other.modelId == this.modelId &&
          other.displayName == this.displayName &&
          other.modelFileName == this.modelFileName &&
          other.quantization == this.quantization &&
          other.runtimeCompatibilityVersion ==
              this.runtimeCompatibilityVersion &&
          other.installSource == this.installSource &&
          other.bundledAssetPath == this.bundledAssetPath &&
          other.artifactManifestJson == this.artifactManifestJson &&
          other.checksum == this.checksum &&
          other.expectedSizeBytes == this.expectedSizeBytes &&
          other.installState == this.installState &&
          other.isActive == this.isActive &&
          other.isUserPreferred == this.isUserPreferred &&
          other.isPreinstalled == this.isPreinstalled &&
          other.installedPath == this.installedPath &&
          other.downloadedBytes == this.downloadedBytes &&
          other.downloadTotalBytes == this.downloadTotalBytes &&
          other.downloadTaskId == this.downloadTaskId &&
          other.downloadStagingPath == this.downloadStagingPath &&
          other.downloadStatusDetail == this.downloadStatusDetail &&
          other.downloadRetryCount == this.downloadRetryCount &&
          other.installedAt == this.installedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class AiModelLibraryCompanion extends UpdateCompanion<AiManagedModel> {
  final Value<String> modelId;
  final Value<String> displayName;
  final Value<String> modelFileName;
  final Value<String> quantization;
  final Value<String> runtimeCompatibilityVersion;
  final Value<String> installSource;
  final Value<String?> bundledAssetPath;
  final Value<String> artifactManifestJson;
  final Value<String?> checksum;
  final Value<int> expectedSizeBytes;
  final Value<String> installState;
  final Value<bool> isActive;
  final Value<bool> isUserPreferred;
  final Value<bool> isPreinstalled;
  final Value<String?> installedPath;
  final Value<int?> downloadedBytes;
  final Value<int?> downloadTotalBytes;
  final Value<int?> downloadTaskId;
  final Value<String?> downloadStagingPath;
  final Value<String?> downloadStatusDetail;
  final Value<int> downloadRetryCount;
  final Value<DateTime?> installedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const AiModelLibraryCompanion({
    this.modelId = const Value.absent(),
    this.displayName = const Value.absent(),
    this.modelFileName = const Value.absent(),
    this.quantization = const Value.absent(),
    this.runtimeCompatibilityVersion = const Value.absent(),
    this.installSource = const Value.absent(),
    this.bundledAssetPath = const Value.absent(),
    this.artifactManifestJson = const Value.absent(),
    this.checksum = const Value.absent(),
    this.expectedSizeBytes = const Value.absent(),
    this.installState = const Value.absent(),
    this.isActive = const Value.absent(),
    this.isUserPreferred = const Value.absent(),
    this.isPreinstalled = const Value.absent(),
    this.installedPath = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.downloadTotalBytes = const Value.absent(),
    this.downloadTaskId = const Value.absent(),
    this.downloadStagingPath = const Value.absent(),
    this.downloadStatusDetail = const Value.absent(),
    this.downloadRetryCount = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AiModelLibraryCompanion.insert({
    required String modelId,
    required String displayName,
    required String modelFileName,
    required String quantization,
    required String runtimeCompatibilityVersion,
    required String installSource,
    this.bundledAssetPath = const Value.absent(),
    required String artifactManifestJson,
    this.checksum = const Value.absent(),
    required int expectedSizeBytes,
    this.installState = const Value.absent(),
    this.isActive = const Value.absent(),
    this.isUserPreferred = const Value.absent(),
    this.isPreinstalled = const Value.absent(),
    this.installedPath = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.downloadTotalBytes = const Value.absent(),
    this.downloadTaskId = const Value.absent(),
    this.downloadStagingPath = const Value.absent(),
    this.downloadStatusDetail = const Value.absent(),
    this.downloadRetryCount = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : modelId = Value(modelId),
        displayName = Value(displayName),
        modelFileName = Value(modelFileName),
        quantization = Value(quantization),
        runtimeCompatibilityVersion = Value(runtimeCompatibilityVersion),
        installSource = Value(installSource),
        artifactManifestJson = Value(artifactManifestJson),
        expectedSizeBytes = Value(expectedSizeBytes);
  static Insertable<AiManagedModel> custom({
    Expression<String>? modelId,
    Expression<String>? displayName,
    Expression<String>? modelFileName,
    Expression<String>? quantization,
    Expression<String>? runtimeCompatibilityVersion,
    Expression<String>? installSource,
    Expression<String>? bundledAssetPath,
    Expression<String>? artifactManifestJson,
    Expression<String>? checksum,
    Expression<int>? expectedSizeBytes,
    Expression<String>? installState,
    Expression<bool>? isActive,
    Expression<bool>? isUserPreferred,
    Expression<bool>? isPreinstalled,
    Expression<String>? installedPath,
    Expression<int>? downloadedBytes,
    Expression<int>? downloadTotalBytes,
    Expression<int>? downloadTaskId,
    Expression<String>? downloadStagingPath,
    Expression<String>? downloadStatusDetail,
    Expression<int>? downloadRetryCount,
    Expression<DateTime>? installedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (modelId != null) 'model_id': modelId,
      if (displayName != null) 'display_name': displayName,
      if (modelFileName != null) 'model_file_name': modelFileName,
      if (quantization != null) 'quantization': quantization,
      if (runtimeCompatibilityVersion != null)
        'runtime_compatibility_version': runtimeCompatibilityVersion,
      if (installSource != null) 'install_source': installSource,
      if (bundledAssetPath != null) 'bundled_asset_path': bundledAssetPath,
      if (artifactManifestJson != null)
        'artifact_manifest_json': artifactManifestJson,
      if (checksum != null) 'checksum': checksum,
      if (expectedSizeBytes != null) 'expected_size_bytes': expectedSizeBytes,
      if (installState != null) 'install_state': installState,
      if (isActive != null) 'is_active': isActive,
      if (isUserPreferred != null) 'is_user_preferred': isUserPreferred,
      if (isPreinstalled != null) 'is_preinstalled': isPreinstalled,
      if (installedPath != null) 'installed_path': installedPath,
      if (downloadedBytes != null) 'downloaded_bytes': downloadedBytes,
      if (downloadTotalBytes != null)
        'download_total_bytes': downloadTotalBytes,
      if (downloadTaskId != null) 'download_task_id': downloadTaskId,
      if (downloadStagingPath != null)
        'download_staging_path': downloadStagingPath,
      if (downloadStatusDetail != null)
        'download_status_detail': downloadStatusDetail,
      if (downloadRetryCount != null)
        'download_retry_count': downloadRetryCount,
      if (installedAt != null) 'installed_at': installedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AiModelLibraryCompanion copyWith(
      {Value<String>? modelId,
      Value<String>? displayName,
      Value<String>? modelFileName,
      Value<String>? quantization,
      Value<String>? runtimeCompatibilityVersion,
      Value<String>? installSource,
      Value<String?>? bundledAssetPath,
      Value<String>? artifactManifestJson,
      Value<String?>? checksum,
      Value<int>? expectedSizeBytes,
      Value<String>? installState,
      Value<bool>? isActive,
      Value<bool>? isUserPreferred,
      Value<bool>? isPreinstalled,
      Value<String?>? installedPath,
      Value<int?>? downloadedBytes,
      Value<int?>? downloadTotalBytes,
      Value<int?>? downloadTaskId,
      Value<String?>? downloadStagingPath,
      Value<String?>? downloadStatusDetail,
      Value<int>? downloadRetryCount,
      Value<DateTime?>? installedAt,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return AiModelLibraryCompanion(
      modelId: modelId ?? this.modelId,
      displayName: displayName ?? this.displayName,
      modelFileName: modelFileName ?? this.modelFileName,
      quantization: quantization ?? this.quantization,
      runtimeCompatibilityVersion:
          runtimeCompatibilityVersion ?? this.runtimeCompatibilityVersion,
      installSource: installSource ?? this.installSource,
      bundledAssetPath: bundledAssetPath ?? this.bundledAssetPath,
      artifactManifestJson: artifactManifestJson ?? this.artifactManifestJson,
      checksum: checksum ?? this.checksum,
      expectedSizeBytes: expectedSizeBytes ?? this.expectedSizeBytes,
      installState: installState ?? this.installState,
      isActive: isActive ?? this.isActive,
      isUserPreferred: isUserPreferred ?? this.isUserPreferred,
      isPreinstalled: isPreinstalled ?? this.isPreinstalled,
      installedPath: installedPath ?? this.installedPath,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      downloadTotalBytes: downloadTotalBytes ?? this.downloadTotalBytes,
      downloadTaskId: downloadTaskId ?? this.downloadTaskId,
      downloadStagingPath: downloadStagingPath ?? this.downloadStagingPath,
      downloadStatusDetail: downloadStatusDetail ?? this.downloadStatusDetail,
      downloadRetryCount: downloadRetryCount ?? this.downloadRetryCount,
      installedAt: installedAt ?? this.installedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (modelFileName.present) {
      map['model_file_name'] = Variable<String>(modelFileName.value);
    }
    if (quantization.present) {
      map['quantization'] = Variable<String>(quantization.value);
    }
    if (runtimeCompatibilityVersion.present) {
      map['runtime_compatibility_version'] =
          Variable<String>(runtimeCompatibilityVersion.value);
    }
    if (installSource.present) {
      map['install_source'] = Variable<String>(installSource.value);
    }
    if (bundledAssetPath.present) {
      map['bundled_asset_path'] = Variable<String>(bundledAssetPath.value);
    }
    if (artifactManifestJson.present) {
      map['artifact_manifest_json'] =
          Variable<String>(artifactManifestJson.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (expectedSizeBytes.present) {
      map['expected_size_bytes'] = Variable<int>(expectedSizeBytes.value);
    }
    if (installState.present) {
      map['install_state'] = Variable<String>(installState.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (isUserPreferred.present) {
      map['is_user_preferred'] = Variable<bool>(isUserPreferred.value);
    }
    if (isPreinstalled.present) {
      map['is_preinstalled'] = Variable<bool>(isPreinstalled.value);
    }
    if (installedPath.present) {
      map['installed_path'] = Variable<String>(installedPath.value);
    }
    if (downloadedBytes.present) {
      map['downloaded_bytes'] = Variable<int>(downloadedBytes.value);
    }
    if (downloadTotalBytes.present) {
      map['download_total_bytes'] = Variable<int>(downloadTotalBytes.value);
    }
    if (downloadTaskId.present) {
      map['download_task_id'] = Variable<int>(downloadTaskId.value);
    }
    if (downloadStagingPath.present) {
      map['download_staging_path'] =
          Variable<String>(downloadStagingPath.value);
    }
    if (downloadStatusDetail.present) {
      map['download_status_detail'] =
          Variable<String>(downloadStatusDetail.value);
    }
    if (downloadRetryCount.present) {
      map['download_retry_count'] = Variable<int>(downloadRetryCount.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<DateTime>(installedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiModelLibraryCompanion(')
          ..write('modelId: $modelId, ')
          ..write('displayName: $displayName, ')
          ..write('modelFileName: $modelFileName, ')
          ..write('quantization: $quantization, ')
          ..write('runtimeCompatibilityVersion: $runtimeCompatibilityVersion, ')
          ..write('installSource: $installSource, ')
          ..write('bundledAssetPath: $bundledAssetPath, ')
          ..write('artifactManifestJson: $artifactManifestJson, ')
          ..write('checksum: $checksum, ')
          ..write('expectedSizeBytes: $expectedSizeBytes, ')
          ..write('installState: $installState, ')
          ..write('isActive: $isActive, ')
          ..write('isUserPreferred: $isUserPreferred, ')
          ..write('isPreinstalled: $isPreinstalled, ')
          ..write('installedPath: $installedPath, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('downloadTotalBytes: $downloadTotalBytes, ')
          ..write('downloadTaskId: $downloadTaskId, ')
          ..write('downloadStagingPath: $downloadStagingPath, ')
          ..write('downloadStatusDetail: $downloadStatusDetail, ')
          ..write('downloadRetryCount: $downloadRetryCount, ')
          ..write('installedAt: $installedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AiRuntimeProfilesTable extends AiRuntimeProfiles
    with TableInfo<$AiRuntimeProfilesTable, AiRuntimeProfileRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiRuntimeProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _deviceKeyMeta =
      const VerificationMeta('deviceKey');
  @override
  late final GeneratedColumn<String> deviceKey = GeneratedColumn<String>(
      'device_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelIdMeta =
      const VerificationMeta('modelId');
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
      'model_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _appRuntimeVersionMeta =
      const VerificationMeta('appRuntimeVersion');
  @override
  late final GeneratedColumn<String> appRuntimeVersion =
      GeneratedColumn<String>('app_runtime_version', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _osVersionMeta =
      const VerificationMeta('osVersion');
  @override
  late final GeneratedColumn<String> osVersion = GeneratedColumn<String>(
      'os_version', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _backendTypeMeta =
      const VerificationMeta('backendType');
  @override
  late final GeneratedColumn<String> backendType = GeneratedColumn<String>(
      'backend_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _runtimeExecutorMeta =
      const VerificationMeta('runtimeExecutor');
  @override
  late final GeneratedColumn<String> runtimeExecutor = GeneratedColumn<String>(
      'runtime_executor', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _runtimeProfileMeta =
      const VerificationMeta('runtimeProfile');
  @override
  late final GeneratedColumn<String> runtimeProfile = GeneratedColumn<String>(
      'runtime_profile', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _requestedRuntimeExecutorMeta =
      const VerificationMeta('requestedRuntimeExecutor');
  @override
  late final GeneratedColumn<String> requestedRuntimeExecutor =
      GeneratedColumn<String>('requested_runtime_executor', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _actualRuntimeExecutorMeta =
      const VerificationMeta('actualRuntimeExecutor');
  @override
  late final GeneratedColumn<String> actualRuntimeExecutor =
      GeneratedColumn<String>('actual_runtime_executor', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _availableMeta =
      const VerificationMeta('available');
  @override
  late final GeneratedColumn<bool> available = GeneratedColumn<bool>(
      'available', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("available" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _compatibleMeta =
      const VerificationMeta('compatible');
  @override
  late final GeneratedColumn<bool> compatible = GeneratedColumn<bool>(
      'compatible', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("compatible" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _successfulMeta =
      const VerificationMeta('successful');
  @override
  late final GeneratedColumn<bool> successful = GeneratedColumn<bool>(
      'successful', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("successful" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _loadMsMeta = const VerificationMeta('loadMs');
  @override
  late final GeneratedColumn<int> loadMs = GeneratedColumn<int>(
      'load_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _promptMsMeta =
      const VerificationMeta('promptMs');
  @override
  late final GeneratedColumn<int> promptMs = GeneratedColumn<int>(
      'prompt_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _firstTokenMsMeta =
      const VerificationMeta('firstTokenMs');
  @override
  late final GeneratedColumn<int> firstTokenMs = GeneratedColumn<int>(
      'first_token_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _decodeMsPerTokenMeta =
      const VerificationMeta('decodeMsPerToken');
  @override
  late final GeneratedColumn<double> decodeMsPerToken = GeneratedColumn<double>(
      'decode_ms_per_token', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _realisticCaseMsMeta =
      const VerificationMeta('realisticCaseMs');
  @override
  late final GeneratedColumn<int> realisticCaseMs = GeneratedColumn<int>(
      'realistic_case_ms', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _memoryMbMeta =
      const VerificationMeta('memoryMb');
  @override
  late final GeneratedColumn<double> memoryMb = GeneratedColumn<double>(
      'memory_mb', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _stabilityPenaltyMeta =
      const VerificationMeta('stabilityPenalty');
  @override
  late final GeneratedColumn<double> stabilityPenalty = GeneratedColumn<double>(
      'stability_penalty', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _thermalPenaltyMeta =
      const VerificationMeta('thermalPenalty');
  @override
  late final GeneratedColumn<double> thermalPenalty = GeneratedColumn<double>(
      'thermal_penalty', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<double> score = GeneratedColumn<double>(
      'score', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _failureReasonMeta =
      const VerificationMeta('failureReason');
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
      'failure_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _lastBenchAtMeta =
      const VerificationMeta('lastBenchAt');
  @override
  late final GeneratedColumn<DateTime> lastBenchAt = GeneratedColumn<DateTime>(
      'last_bench_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        deviceKey,
        modelId,
        appRuntimeVersion,
        osVersion,
        backendType,
        runtimeExecutor,
        runtimeProfile,
        requestedRuntimeExecutor,
        actualRuntimeExecutor,
        available,
        compatible,
        successful,
        loadMs,
        promptMs,
        firstTokenMs,
        decodeMsPerToken,
        realisticCaseMs,
        memoryMb,
        stabilityPenalty,
        thermalPenalty,
        score,
        failureReason,
        lastBenchAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_runtime_profiles';
  @override
  VerificationContext validateIntegrity(
      Insertable<AiRuntimeProfileRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('device_key')) {
      context.handle(_deviceKeyMeta,
          deviceKey.isAcceptableOrUnknown(data['device_key']!, _deviceKeyMeta));
    } else if (isInserting) {
      context.missing(_deviceKeyMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(_modelIdMeta,
          modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta));
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('app_runtime_version')) {
      context.handle(
          _appRuntimeVersionMeta,
          appRuntimeVersion.isAcceptableOrUnknown(
              data['app_runtime_version']!, _appRuntimeVersionMeta));
    } else if (isInserting) {
      context.missing(_appRuntimeVersionMeta);
    }
    if (data.containsKey('os_version')) {
      context.handle(_osVersionMeta,
          osVersion.isAcceptableOrUnknown(data['os_version']!, _osVersionMeta));
    } else if (isInserting) {
      context.missing(_osVersionMeta);
    }
    if (data.containsKey('backend_type')) {
      context.handle(
          _backendTypeMeta,
          backendType.isAcceptableOrUnknown(
              data['backend_type']!, _backendTypeMeta));
    } else if (isInserting) {
      context.missing(_backendTypeMeta);
    }
    if (data.containsKey('runtime_executor')) {
      context.handle(
          _runtimeExecutorMeta,
          runtimeExecutor.isAcceptableOrUnknown(
              data['runtime_executor']!, _runtimeExecutorMeta));
    }
    if (data.containsKey('runtime_profile')) {
      context.handle(
          _runtimeProfileMeta,
          runtimeProfile.isAcceptableOrUnknown(
              data['runtime_profile']!, _runtimeProfileMeta));
    }
    if (data.containsKey('requested_runtime_executor')) {
      context.handle(
          _requestedRuntimeExecutorMeta,
          requestedRuntimeExecutor.isAcceptableOrUnknown(
              data['requested_runtime_executor']!,
              _requestedRuntimeExecutorMeta));
    }
    if (data.containsKey('actual_runtime_executor')) {
      context.handle(
          _actualRuntimeExecutorMeta,
          actualRuntimeExecutor.isAcceptableOrUnknown(
              data['actual_runtime_executor']!, _actualRuntimeExecutorMeta));
    }
    if (data.containsKey('available')) {
      context.handle(_availableMeta,
          available.isAcceptableOrUnknown(data['available']!, _availableMeta));
    }
    if (data.containsKey('compatible')) {
      context.handle(
          _compatibleMeta,
          compatible.isAcceptableOrUnknown(
              data['compatible']!, _compatibleMeta));
    }
    if (data.containsKey('successful')) {
      context.handle(
          _successfulMeta,
          successful.isAcceptableOrUnknown(
              data['successful']!, _successfulMeta));
    }
    if (data.containsKey('load_ms')) {
      context.handle(_loadMsMeta,
          loadMs.isAcceptableOrUnknown(data['load_ms']!, _loadMsMeta));
    }
    if (data.containsKey('prompt_ms')) {
      context.handle(_promptMsMeta,
          promptMs.isAcceptableOrUnknown(data['prompt_ms']!, _promptMsMeta));
    }
    if (data.containsKey('first_token_ms')) {
      context.handle(
          _firstTokenMsMeta,
          firstTokenMs.isAcceptableOrUnknown(
              data['first_token_ms']!, _firstTokenMsMeta));
    }
    if (data.containsKey('decode_ms_per_token')) {
      context.handle(
          _decodeMsPerTokenMeta,
          decodeMsPerToken.isAcceptableOrUnknown(
              data['decode_ms_per_token']!, _decodeMsPerTokenMeta));
    }
    if (data.containsKey('realistic_case_ms')) {
      context.handle(
          _realisticCaseMsMeta,
          realisticCaseMs.isAcceptableOrUnknown(
              data['realistic_case_ms']!, _realisticCaseMsMeta));
    }
    if (data.containsKey('memory_mb')) {
      context.handle(_memoryMbMeta,
          memoryMb.isAcceptableOrUnknown(data['memory_mb']!, _memoryMbMeta));
    }
    if (data.containsKey('stability_penalty')) {
      context.handle(
          _stabilityPenaltyMeta,
          stabilityPenalty.isAcceptableOrUnknown(
              data['stability_penalty']!, _stabilityPenaltyMeta));
    }
    if (data.containsKey('thermal_penalty')) {
      context.handle(
          _thermalPenaltyMeta,
          thermalPenalty.isAcceptableOrUnknown(
              data['thermal_penalty']!, _thermalPenaltyMeta));
    }
    if (data.containsKey('score')) {
      context.handle(
          _scoreMeta, score.isAcceptableOrUnknown(data['score']!, _scoreMeta));
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
          _failureReasonMeta,
          failureReason.isAcceptableOrUnknown(
              data['failure_reason']!, _failureReasonMeta));
    }
    if (data.containsKey('last_bench_at')) {
      context.handle(
          _lastBenchAtMeta,
          lastBenchAt.isAcceptableOrUnknown(
              data['last_bench_at']!, _lastBenchAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiRuntimeProfileRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiRuntimeProfileRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      deviceKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_key'])!,
      modelId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model_id'])!,
      appRuntimeVersion: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}app_runtime_version'])!,
      osVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}os_version'])!,
      backendType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}backend_type'])!,
      runtimeExecutor: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}runtime_executor']),
      runtimeProfile: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}runtime_profile']),
      requestedRuntimeExecutor: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}requested_runtime_executor']),
      actualRuntimeExecutor: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}actual_runtime_executor']),
      available: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}available'])!,
      compatible: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}compatible'])!,
      successful: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}successful'])!,
      loadMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}load_ms'])!,
      promptMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}prompt_ms'])!,
      firstTokenMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}first_token_ms'])!,
      decodeMsPerToken: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}decode_ms_per_token'])!,
      realisticCaseMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}realistic_case_ms'])!,
      memoryMb: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}memory_mb'])!,
      stabilityPenalty: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}stability_penalty'])!,
      thermalPenalty: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}thermal_penalty'])!,
      score: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}score'])!,
      failureReason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}failure_reason']),
      lastBenchAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}last_bench_at'])!,
    );
  }

  @override
  $AiRuntimeProfilesTable createAlias(String alias) {
    return $AiRuntimeProfilesTable(attachedDatabase, alias);
  }
}

class AiRuntimeProfileRecord extends DataClass
    implements Insertable<AiRuntimeProfileRecord> {
  final int id;
  final String deviceKey;
  final String modelId;
  final String appRuntimeVersion;
  final String osVersion;
  final String backendType;
  final String? runtimeExecutor;
  final String? runtimeProfile;
  final String? requestedRuntimeExecutor;
  final String? actualRuntimeExecutor;
  final bool available;
  final bool compatible;
  final bool successful;
  final int loadMs;
  final int promptMs;
  final int firstTokenMs;
  final double decodeMsPerToken;
  final int realisticCaseMs;
  final double memoryMb;
  final double stabilityPenalty;
  final double thermalPenalty;
  final double score;
  final String? failureReason;
  final DateTime lastBenchAt;
  const AiRuntimeProfileRecord(
      {required this.id,
      required this.deviceKey,
      required this.modelId,
      required this.appRuntimeVersion,
      required this.osVersion,
      required this.backendType,
      this.runtimeExecutor,
      this.runtimeProfile,
      this.requestedRuntimeExecutor,
      this.actualRuntimeExecutor,
      required this.available,
      required this.compatible,
      required this.successful,
      required this.loadMs,
      required this.promptMs,
      required this.firstTokenMs,
      required this.decodeMsPerToken,
      required this.realisticCaseMs,
      required this.memoryMb,
      required this.stabilityPenalty,
      required this.thermalPenalty,
      required this.score,
      this.failureReason,
      required this.lastBenchAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['device_key'] = Variable<String>(deviceKey);
    map['model_id'] = Variable<String>(modelId);
    map['app_runtime_version'] = Variable<String>(appRuntimeVersion);
    map['os_version'] = Variable<String>(osVersion);
    map['backend_type'] = Variable<String>(backendType);
    if (!nullToAbsent || runtimeExecutor != null) {
      map['runtime_executor'] = Variable<String>(runtimeExecutor);
    }
    if (!nullToAbsent || runtimeProfile != null) {
      map['runtime_profile'] = Variable<String>(runtimeProfile);
    }
    if (!nullToAbsent || requestedRuntimeExecutor != null) {
      map['requested_runtime_executor'] =
          Variable<String>(requestedRuntimeExecutor);
    }
    if (!nullToAbsent || actualRuntimeExecutor != null) {
      map['actual_runtime_executor'] = Variable<String>(actualRuntimeExecutor);
    }
    map['available'] = Variable<bool>(available);
    map['compatible'] = Variable<bool>(compatible);
    map['successful'] = Variable<bool>(successful);
    map['load_ms'] = Variable<int>(loadMs);
    map['prompt_ms'] = Variable<int>(promptMs);
    map['first_token_ms'] = Variable<int>(firstTokenMs);
    map['decode_ms_per_token'] = Variable<double>(decodeMsPerToken);
    map['realistic_case_ms'] = Variable<int>(realisticCaseMs);
    map['memory_mb'] = Variable<double>(memoryMb);
    map['stability_penalty'] = Variable<double>(stabilityPenalty);
    map['thermal_penalty'] = Variable<double>(thermalPenalty);
    map['score'] = Variable<double>(score);
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    map['last_bench_at'] = Variable<DateTime>(lastBenchAt);
    return map;
  }

  AiRuntimeProfilesCompanion toCompanion(bool nullToAbsent) {
    return AiRuntimeProfilesCompanion(
      id: Value(id),
      deviceKey: Value(deviceKey),
      modelId: Value(modelId),
      appRuntimeVersion: Value(appRuntimeVersion),
      osVersion: Value(osVersion),
      backendType: Value(backendType),
      runtimeExecutor: runtimeExecutor == null && nullToAbsent
          ? const Value.absent()
          : Value(runtimeExecutor),
      runtimeProfile: runtimeProfile == null && nullToAbsent
          ? const Value.absent()
          : Value(runtimeProfile),
      requestedRuntimeExecutor: requestedRuntimeExecutor == null && nullToAbsent
          ? const Value.absent()
          : Value(requestedRuntimeExecutor),
      actualRuntimeExecutor: actualRuntimeExecutor == null && nullToAbsent
          ? const Value.absent()
          : Value(actualRuntimeExecutor),
      available: Value(available),
      compatible: Value(compatible),
      successful: Value(successful),
      loadMs: Value(loadMs),
      promptMs: Value(promptMs),
      firstTokenMs: Value(firstTokenMs),
      decodeMsPerToken: Value(decodeMsPerToken),
      realisticCaseMs: Value(realisticCaseMs),
      memoryMb: Value(memoryMb),
      stabilityPenalty: Value(stabilityPenalty),
      thermalPenalty: Value(thermalPenalty),
      score: Value(score),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      lastBenchAt: Value(lastBenchAt),
    );
  }

  factory AiRuntimeProfileRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiRuntimeProfileRecord(
      id: serializer.fromJson<int>(json['id']),
      deviceKey: serializer.fromJson<String>(json['deviceKey']),
      modelId: serializer.fromJson<String>(json['modelId']),
      appRuntimeVersion: serializer.fromJson<String>(json['appRuntimeVersion']),
      osVersion: serializer.fromJson<String>(json['osVersion']),
      backendType: serializer.fromJson<String>(json['backendType']),
      runtimeExecutor: serializer.fromJson<String?>(json['runtimeExecutor']),
      runtimeProfile: serializer.fromJson<String?>(json['runtimeProfile']),
      requestedRuntimeExecutor:
          serializer.fromJson<String?>(json['requestedRuntimeExecutor']),
      actualRuntimeExecutor:
          serializer.fromJson<String?>(json['actualRuntimeExecutor']),
      available: serializer.fromJson<bool>(json['available']),
      compatible: serializer.fromJson<bool>(json['compatible']),
      successful: serializer.fromJson<bool>(json['successful']),
      loadMs: serializer.fromJson<int>(json['loadMs']),
      promptMs: serializer.fromJson<int>(json['promptMs']),
      firstTokenMs: serializer.fromJson<int>(json['firstTokenMs']),
      decodeMsPerToken: serializer.fromJson<double>(json['decodeMsPerToken']),
      realisticCaseMs: serializer.fromJson<int>(json['realisticCaseMs']),
      memoryMb: serializer.fromJson<double>(json['memoryMb']),
      stabilityPenalty: serializer.fromJson<double>(json['stabilityPenalty']),
      thermalPenalty: serializer.fromJson<double>(json['thermalPenalty']),
      score: serializer.fromJson<double>(json['score']),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      lastBenchAt: serializer.fromJson<DateTime>(json['lastBenchAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'deviceKey': serializer.toJson<String>(deviceKey),
      'modelId': serializer.toJson<String>(modelId),
      'appRuntimeVersion': serializer.toJson<String>(appRuntimeVersion),
      'osVersion': serializer.toJson<String>(osVersion),
      'backendType': serializer.toJson<String>(backendType),
      'runtimeExecutor': serializer.toJson<String?>(runtimeExecutor),
      'runtimeProfile': serializer.toJson<String?>(runtimeProfile),
      'requestedRuntimeExecutor':
          serializer.toJson<String?>(requestedRuntimeExecutor),
      'actualRuntimeExecutor':
          serializer.toJson<String?>(actualRuntimeExecutor),
      'available': serializer.toJson<bool>(available),
      'compatible': serializer.toJson<bool>(compatible),
      'successful': serializer.toJson<bool>(successful),
      'loadMs': serializer.toJson<int>(loadMs),
      'promptMs': serializer.toJson<int>(promptMs),
      'firstTokenMs': serializer.toJson<int>(firstTokenMs),
      'decodeMsPerToken': serializer.toJson<double>(decodeMsPerToken),
      'realisticCaseMs': serializer.toJson<int>(realisticCaseMs),
      'memoryMb': serializer.toJson<double>(memoryMb),
      'stabilityPenalty': serializer.toJson<double>(stabilityPenalty),
      'thermalPenalty': serializer.toJson<double>(thermalPenalty),
      'score': serializer.toJson<double>(score),
      'failureReason': serializer.toJson<String?>(failureReason),
      'lastBenchAt': serializer.toJson<DateTime>(lastBenchAt),
    };
  }

  AiRuntimeProfileRecord copyWith(
          {int? id,
          String? deviceKey,
          String? modelId,
          String? appRuntimeVersion,
          String? osVersion,
          String? backendType,
          Value<String?> runtimeExecutor = const Value.absent(),
          Value<String?> runtimeProfile = const Value.absent(),
          Value<String?> requestedRuntimeExecutor = const Value.absent(),
          Value<String?> actualRuntimeExecutor = const Value.absent(),
          bool? available,
          bool? compatible,
          bool? successful,
          int? loadMs,
          int? promptMs,
          int? firstTokenMs,
          double? decodeMsPerToken,
          int? realisticCaseMs,
          double? memoryMb,
          double? stabilityPenalty,
          double? thermalPenalty,
          double? score,
          Value<String?> failureReason = const Value.absent(),
          DateTime? lastBenchAt}) =>
      AiRuntimeProfileRecord(
        id: id ?? this.id,
        deviceKey: deviceKey ?? this.deviceKey,
        modelId: modelId ?? this.modelId,
        appRuntimeVersion: appRuntimeVersion ?? this.appRuntimeVersion,
        osVersion: osVersion ?? this.osVersion,
        backendType: backendType ?? this.backendType,
        runtimeExecutor: runtimeExecutor.present
            ? runtimeExecutor.value
            : this.runtimeExecutor,
        runtimeProfile:
            runtimeProfile.present ? runtimeProfile.value : this.runtimeProfile,
        requestedRuntimeExecutor: requestedRuntimeExecutor.present
            ? requestedRuntimeExecutor.value
            : this.requestedRuntimeExecutor,
        actualRuntimeExecutor: actualRuntimeExecutor.present
            ? actualRuntimeExecutor.value
            : this.actualRuntimeExecutor,
        available: available ?? this.available,
        compatible: compatible ?? this.compatible,
        successful: successful ?? this.successful,
        loadMs: loadMs ?? this.loadMs,
        promptMs: promptMs ?? this.promptMs,
        firstTokenMs: firstTokenMs ?? this.firstTokenMs,
        decodeMsPerToken: decodeMsPerToken ?? this.decodeMsPerToken,
        realisticCaseMs: realisticCaseMs ?? this.realisticCaseMs,
        memoryMb: memoryMb ?? this.memoryMb,
        stabilityPenalty: stabilityPenalty ?? this.stabilityPenalty,
        thermalPenalty: thermalPenalty ?? this.thermalPenalty,
        score: score ?? this.score,
        failureReason:
            failureReason.present ? failureReason.value : this.failureReason,
        lastBenchAt: lastBenchAt ?? this.lastBenchAt,
      );
  AiRuntimeProfileRecord copyWithCompanion(AiRuntimeProfilesCompanion data) {
    return AiRuntimeProfileRecord(
      id: data.id.present ? data.id.value : this.id,
      deviceKey: data.deviceKey.present ? data.deviceKey.value : this.deviceKey,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      appRuntimeVersion: data.appRuntimeVersion.present
          ? data.appRuntimeVersion.value
          : this.appRuntimeVersion,
      osVersion: data.osVersion.present ? data.osVersion.value : this.osVersion,
      backendType:
          data.backendType.present ? data.backendType.value : this.backendType,
      runtimeExecutor: data.runtimeExecutor.present
          ? data.runtimeExecutor.value
          : this.runtimeExecutor,
      runtimeProfile: data.runtimeProfile.present
          ? data.runtimeProfile.value
          : this.runtimeProfile,
      requestedRuntimeExecutor: data.requestedRuntimeExecutor.present
          ? data.requestedRuntimeExecutor.value
          : this.requestedRuntimeExecutor,
      actualRuntimeExecutor: data.actualRuntimeExecutor.present
          ? data.actualRuntimeExecutor.value
          : this.actualRuntimeExecutor,
      available: data.available.present ? data.available.value : this.available,
      compatible:
          data.compatible.present ? data.compatible.value : this.compatible,
      successful:
          data.successful.present ? data.successful.value : this.successful,
      loadMs: data.loadMs.present ? data.loadMs.value : this.loadMs,
      promptMs: data.promptMs.present ? data.promptMs.value : this.promptMs,
      firstTokenMs: data.firstTokenMs.present
          ? data.firstTokenMs.value
          : this.firstTokenMs,
      decodeMsPerToken: data.decodeMsPerToken.present
          ? data.decodeMsPerToken.value
          : this.decodeMsPerToken,
      realisticCaseMs: data.realisticCaseMs.present
          ? data.realisticCaseMs.value
          : this.realisticCaseMs,
      memoryMb: data.memoryMb.present ? data.memoryMb.value : this.memoryMb,
      stabilityPenalty: data.stabilityPenalty.present
          ? data.stabilityPenalty.value
          : this.stabilityPenalty,
      thermalPenalty: data.thermalPenalty.present
          ? data.thermalPenalty.value
          : this.thermalPenalty,
      score: data.score.present ? data.score.value : this.score,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      lastBenchAt:
          data.lastBenchAt.present ? data.lastBenchAt.value : this.lastBenchAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeProfileRecord(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('appRuntimeVersion: $appRuntimeVersion, ')
          ..write('osVersion: $osVersion, ')
          ..write('backendType: $backendType, ')
          ..write('runtimeExecutor: $runtimeExecutor, ')
          ..write('runtimeProfile: $runtimeProfile, ')
          ..write('requestedRuntimeExecutor: $requestedRuntimeExecutor, ')
          ..write('actualRuntimeExecutor: $actualRuntimeExecutor, ')
          ..write('available: $available, ')
          ..write('compatible: $compatible, ')
          ..write('successful: $successful, ')
          ..write('loadMs: $loadMs, ')
          ..write('promptMs: $promptMs, ')
          ..write('firstTokenMs: $firstTokenMs, ')
          ..write('decodeMsPerToken: $decodeMsPerToken, ')
          ..write('realisticCaseMs: $realisticCaseMs, ')
          ..write('memoryMb: $memoryMb, ')
          ..write('stabilityPenalty: $stabilityPenalty, ')
          ..write('thermalPenalty: $thermalPenalty, ')
          ..write('score: $score, ')
          ..write('failureReason: $failureReason, ')
          ..write('lastBenchAt: $lastBenchAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        deviceKey,
        modelId,
        appRuntimeVersion,
        osVersion,
        backendType,
        runtimeExecutor,
        runtimeProfile,
        requestedRuntimeExecutor,
        actualRuntimeExecutor,
        available,
        compatible,
        successful,
        loadMs,
        promptMs,
        firstTokenMs,
        decodeMsPerToken,
        realisticCaseMs,
        memoryMb,
        stabilityPenalty,
        thermalPenalty,
        score,
        failureReason,
        lastBenchAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiRuntimeProfileRecord &&
          other.id == this.id &&
          other.deviceKey == this.deviceKey &&
          other.modelId == this.modelId &&
          other.appRuntimeVersion == this.appRuntimeVersion &&
          other.osVersion == this.osVersion &&
          other.backendType == this.backendType &&
          other.runtimeExecutor == this.runtimeExecutor &&
          other.runtimeProfile == this.runtimeProfile &&
          other.requestedRuntimeExecutor == this.requestedRuntimeExecutor &&
          other.actualRuntimeExecutor == this.actualRuntimeExecutor &&
          other.available == this.available &&
          other.compatible == this.compatible &&
          other.successful == this.successful &&
          other.loadMs == this.loadMs &&
          other.promptMs == this.promptMs &&
          other.firstTokenMs == this.firstTokenMs &&
          other.decodeMsPerToken == this.decodeMsPerToken &&
          other.realisticCaseMs == this.realisticCaseMs &&
          other.memoryMb == this.memoryMb &&
          other.stabilityPenalty == this.stabilityPenalty &&
          other.thermalPenalty == this.thermalPenalty &&
          other.score == this.score &&
          other.failureReason == this.failureReason &&
          other.lastBenchAt == this.lastBenchAt);
}

class AiRuntimeProfilesCompanion
    extends UpdateCompanion<AiRuntimeProfileRecord> {
  final Value<int> id;
  final Value<String> deviceKey;
  final Value<String> modelId;
  final Value<String> appRuntimeVersion;
  final Value<String> osVersion;
  final Value<String> backendType;
  final Value<String?> runtimeExecutor;
  final Value<String?> runtimeProfile;
  final Value<String?> requestedRuntimeExecutor;
  final Value<String?> actualRuntimeExecutor;
  final Value<bool> available;
  final Value<bool> compatible;
  final Value<bool> successful;
  final Value<int> loadMs;
  final Value<int> promptMs;
  final Value<int> firstTokenMs;
  final Value<double> decodeMsPerToken;
  final Value<int> realisticCaseMs;
  final Value<double> memoryMb;
  final Value<double> stabilityPenalty;
  final Value<double> thermalPenalty;
  final Value<double> score;
  final Value<String?> failureReason;
  final Value<DateTime> lastBenchAt;
  const AiRuntimeProfilesCompanion({
    this.id = const Value.absent(),
    this.deviceKey = const Value.absent(),
    this.modelId = const Value.absent(),
    this.appRuntimeVersion = const Value.absent(),
    this.osVersion = const Value.absent(),
    this.backendType = const Value.absent(),
    this.runtimeExecutor = const Value.absent(),
    this.runtimeProfile = const Value.absent(),
    this.requestedRuntimeExecutor = const Value.absent(),
    this.actualRuntimeExecutor = const Value.absent(),
    this.available = const Value.absent(),
    this.compatible = const Value.absent(),
    this.successful = const Value.absent(),
    this.loadMs = const Value.absent(),
    this.promptMs = const Value.absent(),
    this.firstTokenMs = const Value.absent(),
    this.decodeMsPerToken = const Value.absent(),
    this.realisticCaseMs = const Value.absent(),
    this.memoryMb = const Value.absent(),
    this.stabilityPenalty = const Value.absent(),
    this.thermalPenalty = const Value.absent(),
    this.score = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.lastBenchAt = const Value.absent(),
  });
  AiRuntimeProfilesCompanion.insert({
    this.id = const Value.absent(),
    required String deviceKey,
    required String modelId,
    required String appRuntimeVersion,
    required String osVersion,
    required String backendType,
    this.runtimeExecutor = const Value.absent(),
    this.runtimeProfile = const Value.absent(),
    this.requestedRuntimeExecutor = const Value.absent(),
    this.actualRuntimeExecutor = const Value.absent(),
    this.available = const Value.absent(),
    this.compatible = const Value.absent(),
    this.successful = const Value.absent(),
    this.loadMs = const Value.absent(),
    this.promptMs = const Value.absent(),
    this.firstTokenMs = const Value.absent(),
    this.decodeMsPerToken = const Value.absent(),
    this.realisticCaseMs = const Value.absent(),
    this.memoryMb = const Value.absent(),
    this.stabilityPenalty = const Value.absent(),
    this.thermalPenalty = const Value.absent(),
    this.score = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.lastBenchAt = const Value.absent(),
  })  : deviceKey = Value(deviceKey),
        modelId = Value(modelId),
        appRuntimeVersion = Value(appRuntimeVersion),
        osVersion = Value(osVersion),
        backendType = Value(backendType);
  static Insertable<AiRuntimeProfileRecord> custom({
    Expression<int>? id,
    Expression<String>? deviceKey,
    Expression<String>? modelId,
    Expression<String>? appRuntimeVersion,
    Expression<String>? osVersion,
    Expression<String>? backendType,
    Expression<String>? runtimeExecutor,
    Expression<String>? runtimeProfile,
    Expression<String>? requestedRuntimeExecutor,
    Expression<String>? actualRuntimeExecutor,
    Expression<bool>? available,
    Expression<bool>? compatible,
    Expression<bool>? successful,
    Expression<int>? loadMs,
    Expression<int>? promptMs,
    Expression<int>? firstTokenMs,
    Expression<double>? decodeMsPerToken,
    Expression<int>? realisticCaseMs,
    Expression<double>? memoryMb,
    Expression<double>? stabilityPenalty,
    Expression<double>? thermalPenalty,
    Expression<double>? score,
    Expression<String>? failureReason,
    Expression<DateTime>? lastBenchAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceKey != null) 'device_key': deviceKey,
      if (modelId != null) 'model_id': modelId,
      if (appRuntimeVersion != null) 'app_runtime_version': appRuntimeVersion,
      if (osVersion != null) 'os_version': osVersion,
      if (backendType != null) 'backend_type': backendType,
      if (runtimeExecutor != null) 'runtime_executor': runtimeExecutor,
      if (runtimeProfile != null) 'runtime_profile': runtimeProfile,
      if (requestedRuntimeExecutor != null)
        'requested_runtime_executor': requestedRuntimeExecutor,
      if (actualRuntimeExecutor != null)
        'actual_runtime_executor': actualRuntimeExecutor,
      if (available != null) 'available': available,
      if (compatible != null) 'compatible': compatible,
      if (successful != null) 'successful': successful,
      if (loadMs != null) 'load_ms': loadMs,
      if (promptMs != null) 'prompt_ms': promptMs,
      if (firstTokenMs != null) 'first_token_ms': firstTokenMs,
      if (decodeMsPerToken != null) 'decode_ms_per_token': decodeMsPerToken,
      if (realisticCaseMs != null) 'realistic_case_ms': realisticCaseMs,
      if (memoryMb != null) 'memory_mb': memoryMb,
      if (stabilityPenalty != null) 'stability_penalty': stabilityPenalty,
      if (thermalPenalty != null) 'thermal_penalty': thermalPenalty,
      if (score != null) 'score': score,
      if (failureReason != null) 'failure_reason': failureReason,
      if (lastBenchAt != null) 'last_bench_at': lastBenchAt,
    });
  }

  AiRuntimeProfilesCompanion copyWith(
      {Value<int>? id,
      Value<String>? deviceKey,
      Value<String>? modelId,
      Value<String>? appRuntimeVersion,
      Value<String>? osVersion,
      Value<String>? backendType,
      Value<String?>? runtimeExecutor,
      Value<String?>? runtimeProfile,
      Value<String?>? requestedRuntimeExecutor,
      Value<String?>? actualRuntimeExecutor,
      Value<bool>? available,
      Value<bool>? compatible,
      Value<bool>? successful,
      Value<int>? loadMs,
      Value<int>? promptMs,
      Value<int>? firstTokenMs,
      Value<double>? decodeMsPerToken,
      Value<int>? realisticCaseMs,
      Value<double>? memoryMb,
      Value<double>? stabilityPenalty,
      Value<double>? thermalPenalty,
      Value<double>? score,
      Value<String?>? failureReason,
      Value<DateTime>? lastBenchAt}) {
    return AiRuntimeProfilesCompanion(
      id: id ?? this.id,
      deviceKey: deviceKey ?? this.deviceKey,
      modelId: modelId ?? this.modelId,
      appRuntimeVersion: appRuntimeVersion ?? this.appRuntimeVersion,
      osVersion: osVersion ?? this.osVersion,
      backendType: backendType ?? this.backendType,
      runtimeExecutor: runtimeExecutor ?? this.runtimeExecutor,
      runtimeProfile: runtimeProfile ?? this.runtimeProfile,
      requestedRuntimeExecutor:
          requestedRuntimeExecutor ?? this.requestedRuntimeExecutor,
      actualRuntimeExecutor:
          actualRuntimeExecutor ?? this.actualRuntimeExecutor,
      available: available ?? this.available,
      compatible: compatible ?? this.compatible,
      successful: successful ?? this.successful,
      loadMs: loadMs ?? this.loadMs,
      promptMs: promptMs ?? this.promptMs,
      firstTokenMs: firstTokenMs ?? this.firstTokenMs,
      decodeMsPerToken: decodeMsPerToken ?? this.decodeMsPerToken,
      realisticCaseMs: realisticCaseMs ?? this.realisticCaseMs,
      memoryMb: memoryMb ?? this.memoryMb,
      stabilityPenalty: stabilityPenalty ?? this.stabilityPenalty,
      thermalPenalty: thermalPenalty ?? this.thermalPenalty,
      score: score ?? this.score,
      failureReason: failureReason ?? this.failureReason,
      lastBenchAt: lastBenchAt ?? this.lastBenchAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (deviceKey.present) {
      map['device_key'] = Variable<String>(deviceKey.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (appRuntimeVersion.present) {
      map['app_runtime_version'] = Variable<String>(appRuntimeVersion.value);
    }
    if (osVersion.present) {
      map['os_version'] = Variable<String>(osVersion.value);
    }
    if (backendType.present) {
      map['backend_type'] = Variable<String>(backendType.value);
    }
    if (runtimeExecutor.present) {
      map['runtime_executor'] = Variable<String>(runtimeExecutor.value);
    }
    if (runtimeProfile.present) {
      map['runtime_profile'] = Variable<String>(runtimeProfile.value);
    }
    if (requestedRuntimeExecutor.present) {
      map['requested_runtime_executor'] =
          Variable<String>(requestedRuntimeExecutor.value);
    }
    if (actualRuntimeExecutor.present) {
      map['actual_runtime_executor'] =
          Variable<String>(actualRuntimeExecutor.value);
    }
    if (available.present) {
      map['available'] = Variable<bool>(available.value);
    }
    if (compatible.present) {
      map['compatible'] = Variable<bool>(compatible.value);
    }
    if (successful.present) {
      map['successful'] = Variable<bool>(successful.value);
    }
    if (loadMs.present) {
      map['load_ms'] = Variable<int>(loadMs.value);
    }
    if (promptMs.present) {
      map['prompt_ms'] = Variable<int>(promptMs.value);
    }
    if (firstTokenMs.present) {
      map['first_token_ms'] = Variable<int>(firstTokenMs.value);
    }
    if (decodeMsPerToken.present) {
      map['decode_ms_per_token'] = Variable<double>(decodeMsPerToken.value);
    }
    if (realisticCaseMs.present) {
      map['realistic_case_ms'] = Variable<int>(realisticCaseMs.value);
    }
    if (memoryMb.present) {
      map['memory_mb'] = Variable<double>(memoryMb.value);
    }
    if (stabilityPenalty.present) {
      map['stability_penalty'] = Variable<double>(stabilityPenalty.value);
    }
    if (thermalPenalty.present) {
      map['thermal_penalty'] = Variable<double>(thermalPenalty.value);
    }
    if (score.present) {
      map['score'] = Variable<double>(score.value);
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (lastBenchAt.present) {
      map['last_bench_at'] = Variable<DateTime>(lastBenchAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeProfilesCompanion(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('appRuntimeVersion: $appRuntimeVersion, ')
          ..write('osVersion: $osVersion, ')
          ..write('backendType: $backendType, ')
          ..write('runtimeExecutor: $runtimeExecutor, ')
          ..write('runtimeProfile: $runtimeProfile, ')
          ..write('requestedRuntimeExecutor: $requestedRuntimeExecutor, ')
          ..write('actualRuntimeExecutor: $actualRuntimeExecutor, ')
          ..write('available: $available, ')
          ..write('compatible: $compatible, ')
          ..write('successful: $successful, ')
          ..write('loadMs: $loadMs, ')
          ..write('promptMs: $promptMs, ')
          ..write('firstTokenMs: $firstTokenMs, ')
          ..write('decodeMsPerToken: $decodeMsPerToken, ')
          ..write('realisticCaseMs: $realisticCaseMs, ')
          ..write('memoryMb: $memoryMb, ')
          ..write('stabilityPenalty: $stabilityPenalty, ')
          ..write('thermalPenalty: $thermalPenalty, ')
          ..write('score: $score, ')
          ..write('failureReason: $failureReason, ')
          ..write('lastBenchAt: $lastBenchAt')
          ..write(')'))
        .toString();
  }
}

class $AiRuntimeSelectionsTable extends AiRuntimeSelections
    with TableInfo<$AiRuntimeSelectionsTable, AiRuntimeSelectionRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiRuntimeSelectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _deviceKeyMeta =
      const VerificationMeta('deviceKey');
  @override
  late final GeneratedColumn<String> deviceKey = GeneratedColumn<String>(
      'device_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelIdMeta =
      const VerificationMeta('modelId');
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
      'model_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _selectedBackendMeta =
      const VerificationMeta('selectedBackend');
  @override
  late final GeneratedColumn<String> selectedBackend = GeneratedColumn<String>(
      'selected_backend', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _selectedRuntimeExecutorMeta =
      const VerificationMeta('selectedRuntimeExecutor');
  @override
  late final GeneratedColumn<String> selectedRuntimeExecutor =
      GeneratedColumn<String>('selected_runtime_executor', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _rankedBackendsJsonMeta =
      const VerificationMeta('rankedBackendsJson');
  @override
  late final GeneratedColumn<String> rankedBackendsJson =
      GeneratedColumn<String>('ranked_backends_json', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _selectionReasonMeta =
      const VerificationMeta('selectionReason');
  @override
  late final GeneratedColumn<String> selectionReason = GeneratedColumn<String>(
      'selection_reason', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _calibrationStateMeta =
      const VerificationMeta('calibrationState');
  @override
  late final GeneratedColumn<String> calibrationState = GeneratedColumn<String>(
      'calibration_state', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('never_run'));
  static const VerificationMeta _calibrationVersionMeta =
      const VerificationMeta('calibrationVersion');
  @override
  late final GeneratedColumn<String> calibrationVersion =
      GeneratedColumn<String>('calibration_version', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _performanceModeMeta =
      const VerificationMeta('performanceMode');
  @override
  late final GeneratedColumn<String> performanceMode = GeneratedColumn<String>(
      'performance_mode', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('balanced'));
  static const VerificationMeta _manualOverrideBackendMeta =
      const VerificationMeta('manualOverrideBackend');
  @override
  late final GeneratedColumn<String> manualOverrideBackend =
      GeneratedColumn<String>('manual_override_backend', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _lastFallbackReasonMeta =
      const VerificationMeta('lastFallbackReason');
  @override
  late final GeneratedColumn<String> lastFallbackReason =
      GeneratedColumn<String>('last_fallback_reason', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _lastBenchAtMeta =
      const VerificationMeta('lastBenchAt');
  @override
  late final GeneratedColumn<DateTime> lastBenchAt = GeneratedColumn<DateTime>(
      'last_bench_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _lastWarmAtMeta =
      const VerificationMeta('lastWarmAt');
  @override
  late final GeneratedColumn<DateTime> lastWarmAt = GeneratedColumn<DateTime>(
      'last_warm_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        deviceKey,
        modelId,
        selectedBackend,
        selectedRuntimeExecutor,
        rankedBackendsJson,
        selectionReason,
        calibrationState,
        calibrationVersion,
        performanceMode,
        manualOverrideBackend,
        lastFallbackReason,
        lastBenchAt,
        lastWarmAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_runtime_selections';
  @override
  VerificationContext validateIntegrity(
      Insertable<AiRuntimeSelectionRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('device_key')) {
      context.handle(_deviceKeyMeta,
          deviceKey.isAcceptableOrUnknown(data['device_key']!, _deviceKeyMeta));
    } else if (isInserting) {
      context.missing(_deviceKeyMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(_modelIdMeta,
          modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta));
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('selected_backend')) {
      context.handle(
          _selectedBackendMeta,
          selectedBackend.isAcceptableOrUnknown(
              data['selected_backend']!, _selectedBackendMeta));
    } else if (isInserting) {
      context.missing(_selectedBackendMeta);
    }
    if (data.containsKey('selected_runtime_executor')) {
      context.handle(
          _selectedRuntimeExecutorMeta,
          selectedRuntimeExecutor.isAcceptableOrUnknown(
              data['selected_runtime_executor']!,
              _selectedRuntimeExecutorMeta));
    }
    if (data.containsKey('ranked_backends_json')) {
      context.handle(
          _rankedBackendsJsonMeta,
          rankedBackendsJson.isAcceptableOrUnknown(
              data['ranked_backends_json']!, _rankedBackendsJsonMeta));
    } else if (isInserting) {
      context.missing(_rankedBackendsJsonMeta);
    }
    if (data.containsKey('selection_reason')) {
      context.handle(
          _selectionReasonMeta,
          selectionReason.isAcceptableOrUnknown(
              data['selection_reason']!, _selectionReasonMeta));
    } else if (isInserting) {
      context.missing(_selectionReasonMeta);
    }
    if (data.containsKey('calibration_state')) {
      context.handle(
          _calibrationStateMeta,
          calibrationState.isAcceptableOrUnknown(
              data['calibration_state']!, _calibrationStateMeta));
    }
    if (data.containsKey('calibration_version')) {
      context.handle(
          _calibrationVersionMeta,
          calibrationVersion.isAcceptableOrUnknown(
              data['calibration_version']!, _calibrationVersionMeta));
    } else if (isInserting) {
      context.missing(_calibrationVersionMeta);
    }
    if (data.containsKey('performance_mode')) {
      context.handle(
          _performanceModeMeta,
          performanceMode.isAcceptableOrUnknown(
              data['performance_mode']!, _performanceModeMeta));
    }
    if (data.containsKey('manual_override_backend')) {
      context.handle(
          _manualOverrideBackendMeta,
          manualOverrideBackend.isAcceptableOrUnknown(
              data['manual_override_backend']!, _manualOverrideBackendMeta));
    }
    if (data.containsKey('last_fallback_reason')) {
      context.handle(
          _lastFallbackReasonMeta,
          lastFallbackReason.isAcceptableOrUnknown(
              data['last_fallback_reason']!, _lastFallbackReasonMeta));
    }
    if (data.containsKey('last_bench_at')) {
      context.handle(
          _lastBenchAtMeta,
          lastBenchAt.isAcceptableOrUnknown(
              data['last_bench_at']!, _lastBenchAtMeta));
    }
    if (data.containsKey('last_warm_at')) {
      context.handle(
          _lastWarmAtMeta,
          lastWarmAt.isAcceptableOrUnknown(
              data['last_warm_at']!, _lastWarmAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiRuntimeSelectionRecord map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiRuntimeSelectionRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      deviceKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_key'])!,
      modelId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model_id'])!,
      selectedBackend: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}selected_backend'])!,
      selectedRuntimeExecutor: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}selected_runtime_executor']),
      rankedBackendsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}ranked_backends_json'])!,
      selectionReason: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}selection_reason'])!,
      calibrationState: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}calibration_state'])!,
      calibrationVersion: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}calibration_version'])!,
      performanceMode: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}performance_mode'])!,
      manualOverrideBackend: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}manual_override_backend']),
      lastFallbackReason: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}last_fallback_reason']),
      lastBenchAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}last_bench_at']),
      lastWarmAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}last_warm_at']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $AiRuntimeSelectionsTable createAlias(String alias) {
    return $AiRuntimeSelectionsTable(attachedDatabase, alias);
  }
}

class AiRuntimeSelectionRecord extends DataClass
    implements Insertable<AiRuntimeSelectionRecord> {
  final int id;
  final String deviceKey;
  final String modelId;
  final String selectedBackend;
  final String? selectedRuntimeExecutor;
  final String rankedBackendsJson;
  final String selectionReason;
  final String calibrationState;
  final String calibrationVersion;
  final String performanceMode;
  final String? manualOverrideBackend;
  final String? lastFallbackReason;
  final DateTime? lastBenchAt;
  final DateTime? lastWarmAt;
  final DateTime updatedAt;
  const AiRuntimeSelectionRecord(
      {required this.id,
      required this.deviceKey,
      required this.modelId,
      required this.selectedBackend,
      this.selectedRuntimeExecutor,
      required this.rankedBackendsJson,
      required this.selectionReason,
      required this.calibrationState,
      required this.calibrationVersion,
      required this.performanceMode,
      this.manualOverrideBackend,
      this.lastFallbackReason,
      this.lastBenchAt,
      this.lastWarmAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['device_key'] = Variable<String>(deviceKey);
    map['model_id'] = Variable<String>(modelId);
    map['selected_backend'] = Variable<String>(selectedBackend);
    if (!nullToAbsent || selectedRuntimeExecutor != null) {
      map['selected_runtime_executor'] =
          Variable<String>(selectedRuntimeExecutor);
    }
    map['ranked_backends_json'] = Variable<String>(rankedBackendsJson);
    map['selection_reason'] = Variable<String>(selectionReason);
    map['calibration_state'] = Variable<String>(calibrationState);
    map['calibration_version'] = Variable<String>(calibrationVersion);
    map['performance_mode'] = Variable<String>(performanceMode);
    if (!nullToAbsent || manualOverrideBackend != null) {
      map['manual_override_backend'] = Variable<String>(manualOverrideBackend);
    }
    if (!nullToAbsent || lastFallbackReason != null) {
      map['last_fallback_reason'] = Variable<String>(lastFallbackReason);
    }
    if (!nullToAbsent || lastBenchAt != null) {
      map['last_bench_at'] = Variable<DateTime>(lastBenchAt);
    }
    if (!nullToAbsent || lastWarmAt != null) {
      map['last_warm_at'] = Variable<DateTime>(lastWarmAt);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AiRuntimeSelectionsCompanion toCompanion(bool nullToAbsent) {
    return AiRuntimeSelectionsCompanion(
      id: Value(id),
      deviceKey: Value(deviceKey),
      modelId: Value(modelId),
      selectedBackend: Value(selectedBackend),
      selectedRuntimeExecutor: selectedRuntimeExecutor == null && nullToAbsent
          ? const Value.absent()
          : Value(selectedRuntimeExecutor),
      rankedBackendsJson: Value(rankedBackendsJson),
      selectionReason: Value(selectionReason),
      calibrationState: Value(calibrationState),
      calibrationVersion: Value(calibrationVersion),
      performanceMode: Value(performanceMode),
      manualOverrideBackend: manualOverrideBackend == null && nullToAbsent
          ? const Value.absent()
          : Value(manualOverrideBackend),
      lastFallbackReason: lastFallbackReason == null && nullToAbsent
          ? const Value.absent()
          : Value(lastFallbackReason),
      lastBenchAt: lastBenchAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastBenchAt),
      lastWarmAt: lastWarmAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastWarmAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory AiRuntimeSelectionRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiRuntimeSelectionRecord(
      id: serializer.fromJson<int>(json['id']),
      deviceKey: serializer.fromJson<String>(json['deviceKey']),
      modelId: serializer.fromJson<String>(json['modelId']),
      selectedBackend: serializer.fromJson<String>(json['selectedBackend']),
      selectedRuntimeExecutor:
          serializer.fromJson<String?>(json['selectedRuntimeExecutor']),
      rankedBackendsJson:
          serializer.fromJson<String>(json['rankedBackendsJson']),
      selectionReason: serializer.fromJson<String>(json['selectionReason']),
      calibrationState: serializer.fromJson<String>(json['calibrationState']),
      calibrationVersion:
          serializer.fromJson<String>(json['calibrationVersion']),
      performanceMode: serializer.fromJson<String>(json['performanceMode']),
      manualOverrideBackend:
          serializer.fromJson<String?>(json['manualOverrideBackend']),
      lastFallbackReason:
          serializer.fromJson<String?>(json['lastFallbackReason']),
      lastBenchAt: serializer.fromJson<DateTime?>(json['lastBenchAt']),
      lastWarmAt: serializer.fromJson<DateTime?>(json['lastWarmAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'deviceKey': serializer.toJson<String>(deviceKey),
      'modelId': serializer.toJson<String>(modelId),
      'selectedBackend': serializer.toJson<String>(selectedBackend),
      'selectedRuntimeExecutor':
          serializer.toJson<String?>(selectedRuntimeExecutor),
      'rankedBackendsJson': serializer.toJson<String>(rankedBackendsJson),
      'selectionReason': serializer.toJson<String>(selectionReason),
      'calibrationState': serializer.toJson<String>(calibrationState),
      'calibrationVersion': serializer.toJson<String>(calibrationVersion),
      'performanceMode': serializer.toJson<String>(performanceMode),
      'manualOverrideBackend':
          serializer.toJson<String?>(manualOverrideBackend),
      'lastFallbackReason': serializer.toJson<String?>(lastFallbackReason),
      'lastBenchAt': serializer.toJson<DateTime?>(lastBenchAt),
      'lastWarmAt': serializer.toJson<DateTime?>(lastWarmAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AiRuntimeSelectionRecord copyWith(
          {int? id,
          String? deviceKey,
          String? modelId,
          String? selectedBackend,
          Value<String?> selectedRuntimeExecutor = const Value.absent(),
          String? rankedBackendsJson,
          String? selectionReason,
          String? calibrationState,
          String? calibrationVersion,
          String? performanceMode,
          Value<String?> manualOverrideBackend = const Value.absent(),
          Value<String?> lastFallbackReason = const Value.absent(),
          Value<DateTime?> lastBenchAt = const Value.absent(),
          Value<DateTime?> lastWarmAt = const Value.absent(),
          DateTime? updatedAt}) =>
      AiRuntimeSelectionRecord(
        id: id ?? this.id,
        deviceKey: deviceKey ?? this.deviceKey,
        modelId: modelId ?? this.modelId,
        selectedBackend: selectedBackend ?? this.selectedBackend,
        selectedRuntimeExecutor: selectedRuntimeExecutor.present
            ? selectedRuntimeExecutor.value
            : this.selectedRuntimeExecutor,
        rankedBackendsJson: rankedBackendsJson ?? this.rankedBackendsJson,
        selectionReason: selectionReason ?? this.selectionReason,
        calibrationState: calibrationState ?? this.calibrationState,
        calibrationVersion: calibrationVersion ?? this.calibrationVersion,
        performanceMode: performanceMode ?? this.performanceMode,
        manualOverrideBackend: manualOverrideBackend.present
            ? manualOverrideBackend.value
            : this.manualOverrideBackend,
        lastFallbackReason: lastFallbackReason.present
            ? lastFallbackReason.value
            : this.lastFallbackReason,
        lastBenchAt: lastBenchAt.present ? lastBenchAt.value : this.lastBenchAt,
        lastWarmAt: lastWarmAt.present ? lastWarmAt.value : this.lastWarmAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  AiRuntimeSelectionRecord copyWithCompanion(
      AiRuntimeSelectionsCompanion data) {
    return AiRuntimeSelectionRecord(
      id: data.id.present ? data.id.value : this.id,
      deviceKey: data.deviceKey.present ? data.deviceKey.value : this.deviceKey,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      selectedBackend: data.selectedBackend.present
          ? data.selectedBackend.value
          : this.selectedBackend,
      selectedRuntimeExecutor: data.selectedRuntimeExecutor.present
          ? data.selectedRuntimeExecutor.value
          : this.selectedRuntimeExecutor,
      rankedBackendsJson: data.rankedBackendsJson.present
          ? data.rankedBackendsJson.value
          : this.rankedBackendsJson,
      selectionReason: data.selectionReason.present
          ? data.selectionReason.value
          : this.selectionReason,
      calibrationState: data.calibrationState.present
          ? data.calibrationState.value
          : this.calibrationState,
      calibrationVersion: data.calibrationVersion.present
          ? data.calibrationVersion.value
          : this.calibrationVersion,
      performanceMode: data.performanceMode.present
          ? data.performanceMode.value
          : this.performanceMode,
      manualOverrideBackend: data.manualOverrideBackend.present
          ? data.manualOverrideBackend.value
          : this.manualOverrideBackend,
      lastFallbackReason: data.lastFallbackReason.present
          ? data.lastFallbackReason.value
          : this.lastFallbackReason,
      lastBenchAt:
          data.lastBenchAt.present ? data.lastBenchAt.value : this.lastBenchAt,
      lastWarmAt:
          data.lastWarmAt.present ? data.lastWarmAt.value : this.lastWarmAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeSelectionRecord(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('selectedBackend: $selectedBackend, ')
          ..write('selectedRuntimeExecutor: $selectedRuntimeExecutor, ')
          ..write('rankedBackendsJson: $rankedBackendsJson, ')
          ..write('selectionReason: $selectionReason, ')
          ..write('calibrationState: $calibrationState, ')
          ..write('calibrationVersion: $calibrationVersion, ')
          ..write('performanceMode: $performanceMode, ')
          ..write('manualOverrideBackend: $manualOverrideBackend, ')
          ..write('lastFallbackReason: $lastFallbackReason, ')
          ..write('lastBenchAt: $lastBenchAt, ')
          ..write('lastWarmAt: $lastWarmAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      deviceKey,
      modelId,
      selectedBackend,
      selectedRuntimeExecutor,
      rankedBackendsJson,
      selectionReason,
      calibrationState,
      calibrationVersion,
      performanceMode,
      manualOverrideBackend,
      lastFallbackReason,
      lastBenchAt,
      lastWarmAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiRuntimeSelectionRecord &&
          other.id == this.id &&
          other.deviceKey == this.deviceKey &&
          other.modelId == this.modelId &&
          other.selectedBackend == this.selectedBackend &&
          other.selectedRuntimeExecutor == this.selectedRuntimeExecutor &&
          other.rankedBackendsJson == this.rankedBackendsJson &&
          other.selectionReason == this.selectionReason &&
          other.calibrationState == this.calibrationState &&
          other.calibrationVersion == this.calibrationVersion &&
          other.performanceMode == this.performanceMode &&
          other.manualOverrideBackend == this.manualOverrideBackend &&
          other.lastFallbackReason == this.lastFallbackReason &&
          other.lastBenchAt == this.lastBenchAt &&
          other.lastWarmAt == this.lastWarmAt &&
          other.updatedAt == this.updatedAt);
}

class AiRuntimeSelectionsCompanion
    extends UpdateCompanion<AiRuntimeSelectionRecord> {
  final Value<int> id;
  final Value<String> deviceKey;
  final Value<String> modelId;
  final Value<String> selectedBackend;
  final Value<String?> selectedRuntimeExecutor;
  final Value<String> rankedBackendsJson;
  final Value<String> selectionReason;
  final Value<String> calibrationState;
  final Value<String> calibrationVersion;
  final Value<String> performanceMode;
  final Value<String?> manualOverrideBackend;
  final Value<String?> lastFallbackReason;
  final Value<DateTime?> lastBenchAt;
  final Value<DateTime?> lastWarmAt;
  final Value<DateTime> updatedAt;
  const AiRuntimeSelectionsCompanion({
    this.id = const Value.absent(),
    this.deviceKey = const Value.absent(),
    this.modelId = const Value.absent(),
    this.selectedBackend = const Value.absent(),
    this.selectedRuntimeExecutor = const Value.absent(),
    this.rankedBackendsJson = const Value.absent(),
    this.selectionReason = const Value.absent(),
    this.calibrationState = const Value.absent(),
    this.calibrationVersion = const Value.absent(),
    this.performanceMode = const Value.absent(),
    this.manualOverrideBackend = const Value.absent(),
    this.lastFallbackReason = const Value.absent(),
    this.lastBenchAt = const Value.absent(),
    this.lastWarmAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  AiRuntimeSelectionsCompanion.insert({
    this.id = const Value.absent(),
    required String deviceKey,
    required String modelId,
    required String selectedBackend,
    this.selectedRuntimeExecutor = const Value.absent(),
    required String rankedBackendsJson,
    required String selectionReason,
    this.calibrationState = const Value.absent(),
    required String calibrationVersion,
    this.performanceMode = const Value.absent(),
    this.manualOverrideBackend = const Value.absent(),
    this.lastFallbackReason = const Value.absent(),
    this.lastBenchAt = const Value.absent(),
    this.lastWarmAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  })  : deviceKey = Value(deviceKey),
        modelId = Value(modelId),
        selectedBackend = Value(selectedBackend),
        rankedBackendsJson = Value(rankedBackendsJson),
        selectionReason = Value(selectionReason),
        calibrationVersion = Value(calibrationVersion);
  static Insertable<AiRuntimeSelectionRecord> custom({
    Expression<int>? id,
    Expression<String>? deviceKey,
    Expression<String>? modelId,
    Expression<String>? selectedBackend,
    Expression<String>? selectedRuntimeExecutor,
    Expression<String>? rankedBackendsJson,
    Expression<String>? selectionReason,
    Expression<String>? calibrationState,
    Expression<String>? calibrationVersion,
    Expression<String>? performanceMode,
    Expression<String>? manualOverrideBackend,
    Expression<String>? lastFallbackReason,
    Expression<DateTime>? lastBenchAt,
    Expression<DateTime>? lastWarmAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceKey != null) 'device_key': deviceKey,
      if (modelId != null) 'model_id': modelId,
      if (selectedBackend != null) 'selected_backend': selectedBackend,
      if (selectedRuntimeExecutor != null)
        'selected_runtime_executor': selectedRuntimeExecutor,
      if (rankedBackendsJson != null)
        'ranked_backends_json': rankedBackendsJson,
      if (selectionReason != null) 'selection_reason': selectionReason,
      if (calibrationState != null) 'calibration_state': calibrationState,
      if (calibrationVersion != null) 'calibration_version': calibrationVersion,
      if (performanceMode != null) 'performance_mode': performanceMode,
      if (manualOverrideBackend != null)
        'manual_override_backend': manualOverrideBackend,
      if (lastFallbackReason != null)
        'last_fallback_reason': lastFallbackReason,
      if (lastBenchAt != null) 'last_bench_at': lastBenchAt,
      if (lastWarmAt != null) 'last_warm_at': lastWarmAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  AiRuntimeSelectionsCompanion copyWith(
      {Value<int>? id,
      Value<String>? deviceKey,
      Value<String>? modelId,
      Value<String>? selectedBackend,
      Value<String?>? selectedRuntimeExecutor,
      Value<String>? rankedBackendsJson,
      Value<String>? selectionReason,
      Value<String>? calibrationState,
      Value<String>? calibrationVersion,
      Value<String>? performanceMode,
      Value<String?>? manualOverrideBackend,
      Value<String?>? lastFallbackReason,
      Value<DateTime?>? lastBenchAt,
      Value<DateTime?>? lastWarmAt,
      Value<DateTime>? updatedAt}) {
    return AiRuntimeSelectionsCompanion(
      id: id ?? this.id,
      deviceKey: deviceKey ?? this.deviceKey,
      modelId: modelId ?? this.modelId,
      selectedBackend: selectedBackend ?? this.selectedBackend,
      selectedRuntimeExecutor:
          selectedRuntimeExecutor ?? this.selectedRuntimeExecutor,
      rankedBackendsJson: rankedBackendsJson ?? this.rankedBackendsJson,
      selectionReason: selectionReason ?? this.selectionReason,
      calibrationState: calibrationState ?? this.calibrationState,
      calibrationVersion: calibrationVersion ?? this.calibrationVersion,
      performanceMode: performanceMode ?? this.performanceMode,
      manualOverrideBackend:
          manualOverrideBackend ?? this.manualOverrideBackend,
      lastFallbackReason: lastFallbackReason ?? this.lastFallbackReason,
      lastBenchAt: lastBenchAt ?? this.lastBenchAt,
      lastWarmAt: lastWarmAt ?? this.lastWarmAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (deviceKey.present) {
      map['device_key'] = Variable<String>(deviceKey.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (selectedBackend.present) {
      map['selected_backend'] = Variable<String>(selectedBackend.value);
    }
    if (selectedRuntimeExecutor.present) {
      map['selected_runtime_executor'] =
          Variable<String>(selectedRuntimeExecutor.value);
    }
    if (rankedBackendsJson.present) {
      map['ranked_backends_json'] = Variable<String>(rankedBackendsJson.value);
    }
    if (selectionReason.present) {
      map['selection_reason'] = Variable<String>(selectionReason.value);
    }
    if (calibrationState.present) {
      map['calibration_state'] = Variable<String>(calibrationState.value);
    }
    if (calibrationVersion.present) {
      map['calibration_version'] = Variable<String>(calibrationVersion.value);
    }
    if (performanceMode.present) {
      map['performance_mode'] = Variable<String>(performanceMode.value);
    }
    if (manualOverrideBackend.present) {
      map['manual_override_backend'] =
          Variable<String>(manualOverrideBackend.value);
    }
    if (lastFallbackReason.present) {
      map['last_fallback_reason'] = Variable<String>(lastFallbackReason.value);
    }
    if (lastBenchAt.present) {
      map['last_bench_at'] = Variable<DateTime>(lastBenchAt.value);
    }
    if (lastWarmAt.present) {
      map['last_warm_at'] = Variable<DateTime>(lastWarmAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeSelectionsCompanion(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('selectedBackend: $selectedBackend, ')
          ..write('selectedRuntimeExecutor: $selectedRuntimeExecutor, ')
          ..write('rankedBackendsJson: $rankedBackendsJson, ')
          ..write('selectionReason: $selectionReason, ')
          ..write('calibrationState: $calibrationState, ')
          ..write('calibrationVersion: $calibrationVersion, ')
          ..write('performanceMode: $performanceMode, ')
          ..write('manualOverrideBackend: $manualOverrideBackend, ')
          ..write('lastFallbackReason: $lastFallbackReason, ')
          ..write('lastBenchAt: $lastBenchAt, ')
          ..write('lastWarmAt: $lastWarmAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $AiRuntimeEventsTable extends AiRuntimeEvents
    with TableInfo<$AiRuntimeEventsTable, AiRuntimeEventRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiRuntimeEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _deviceKeyMeta =
      const VerificationMeta('deviceKey');
  @override
  late final GeneratedColumn<String> deviceKey = GeneratedColumn<String>(
      'device_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelIdMeta =
      const VerificationMeta('modelId');
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
      'model_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _backendTypeMeta =
      const VerificationMeta('backendType');
  @override
  late final GeneratedColumn<String> backendType = GeneratedColumn<String>(
      'backend_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _eventTypeMeta =
      const VerificationMeta('eventType');
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
      'event_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _detailsMeta =
      const VerificationMeta('details');
  @override
  late final GeneratedColumn<String> details = GeneratedColumn<String>(
      'details', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _failureReasonMeta =
      const VerificationMeta('failureReason');
  @override
  late final GeneratedColumn<String> failureReason = GeneratedColumn<String>(
      'failure_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        deviceKey,
        modelId,
        backendType,
        eventType,
        details,
        failureReason,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_runtime_events';
  @override
  VerificationContext validateIntegrity(
      Insertable<AiRuntimeEventRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('device_key')) {
      context.handle(_deviceKeyMeta,
          deviceKey.isAcceptableOrUnknown(data['device_key']!, _deviceKeyMeta));
    } else if (isInserting) {
      context.missing(_deviceKeyMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(_modelIdMeta,
          modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta));
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('backend_type')) {
      context.handle(
          _backendTypeMeta,
          backendType.isAcceptableOrUnknown(
              data['backend_type']!, _backendTypeMeta));
    }
    if (data.containsKey('event_type')) {
      context.handle(_eventTypeMeta,
          eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta));
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('details')) {
      context.handle(_detailsMeta,
          details.isAcceptableOrUnknown(data['details']!, _detailsMeta));
    } else if (isInserting) {
      context.missing(_detailsMeta);
    }
    if (data.containsKey('failure_reason')) {
      context.handle(
          _failureReasonMeta,
          failureReason.isAcceptableOrUnknown(
              data['failure_reason']!, _failureReasonMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiRuntimeEventRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiRuntimeEventRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      deviceKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_key'])!,
      modelId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model_id'])!,
      backendType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}backend_type']),
      eventType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}event_type'])!,
      details: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}details'])!,
      failureReason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}failure_reason']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $AiRuntimeEventsTable createAlias(String alias) {
    return $AiRuntimeEventsTable(attachedDatabase, alias);
  }
}

class AiRuntimeEventRecord extends DataClass
    implements Insertable<AiRuntimeEventRecord> {
  final int id;
  final String deviceKey;
  final String modelId;
  final String? backendType;
  final String eventType;
  final String details;
  final String? failureReason;
  final DateTime createdAt;
  const AiRuntimeEventRecord(
      {required this.id,
      required this.deviceKey,
      required this.modelId,
      this.backendType,
      required this.eventType,
      required this.details,
      this.failureReason,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['device_key'] = Variable<String>(deviceKey);
    map['model_id'] = Variable<String>(modelId);
    if (!nullToAbsent || backendType != null) {
      map['backend_type'] = Variable<String>(backendType);
    }
    map['event_type'] = Variable<String>(eventType);
    map['details'] = Variable<String>(details);
    if (!nullToAbsent || failureReason != null) {
      map['failure_reason'] = Variable<String>(failureReason);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  AiRuntimeEventsCompanion toCompanion(bool nullToAbsent) {
    return AiRuntimeEventsCompanion(
      id: Value(id),
      deviceKey: Value(deviceKey),
      modelId: Value(modelId),
      backendType: backendType == null && nullToAbsent
          ? const Value.absent()
          : Value(backendType),
      eventType: Value(eventType),
      details: Value(details),
      failureReason: failureReason == null && nullToAbsent
          ? const Value.absent()
          : Value(failureReason),
      createdAt: Value(createdAt),
    );
  }

  factory AiRuntimeEventRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiRuntimeEventRecord(
      id: serializer.fromJson<int>(json['id']),
      deviceKey: serializer.fromJson<String>(json['deviceKey']),
      modelId: serializer.fromJson<String>(json['modelId']),
      backendType: serializer.fromJson<String?>(json['backendType']),
      eventType: serializer.fromJson<String>(json['eventType']),
      details: serializer.fromJson<String>(json['details']),
      failureReason: serializer.fromJson<String?>(json['failureReason']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'deviceKey': serializer.toJson<String>(deviceKey),
      'modelId': serializer.toJson<String>(modelId),
      'backendType': serializer.toJson<String?>(backendType),
      'eventType': serializer.toJson<String>(eventType),
      'details': serializer.toJson<String>(details),
      'failureReason': serializer.toJson<String?>(failureReason),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AiRuntimeEventRecord copyWith(
          {int? id,
          String? deviceKey,
          String? modelId,
          Value<String?> backendType = const Value.absent(),
          String? eventType,
          String? details,
          Value<String?> failureReason = const Value.absent(),
          DateTime? createdAt}) =>
      AiRuntimeEventRecord(
        id: id ?? this.id,
        deviceKey: deviceKey ?? this.deviceKey,
        modelId: modelId ?? this.modelId,
        backendType: backendType.present ? backendType.value : this.backendType,
        eventType: eventType ?? this.eventType,
        details: details ?? this.details,
        failureReason:
            failureReason.present ? failureReason.value : this.failureReason,
        createdAt: createdAt ?? this.createdAt,
      );
  AiRuntimeEventRecord copyWithCompanion(AiRuntimeEventsCompanion data) {
    return AiRuntimeEventRecord(
      id: data.id.present ? data.id.value : this.id,
      deviceKey: data.deviceKey.present ? data.deviceKey.value : this.deviceKey,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      backendType:
          data.backendType.present ? data.backendType.value : this.backendType,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      details: data.details.present ? data.details.value : this.details,
      failureReason: data.failureReason.present
          ? data.failureReason.value
          : this.failureReason,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeEventRecord(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('backendType: $backendType, ')
          ..write('eventType: $eventType, ')
          ..write('details: $details, ')
          ..write('failureReason: $failureReason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, deviceKey, modelId, backendType,
      eventType, details, failureReason, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiRuntimeEventRecord &&
          other.id == this.id &&
          other.deviceKey == this.deviceKey &&
          other.modelId == this.modelId &&
          other.backendType == this.backendType &&
          other.eventType == this.eventType &&
          other.details == this.details &&
          other.failureReason == this.failureReason &&
          other.createdAt == this.createdAt);
}

class AiRuntimeEventsCompanion extends UpdateCompanion<AiRuntimeEventRecord> {
  final Value<int> id;
  final Value<String> deviceKey;
  final Value<String> modelId;
  final Value<String?> backendType;
  final Value<String> eventType;
  final Value<String> details;
  final Value<String?> failureReason;
  final Value<DateTime> createdAt;
  const AiRuntimeEventsCompanion({
    this.id = const Value.absent(),
    this.deviceKey = const Value.absent(),
    this.modelId = const Value.absent(),
    this.backendType = const Value.absent(),
    this.eventType = const Value.absent(),
    this.details = const Value.absent(),
    this.failureReason = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  AiRuntimeEventsCompanion.insert({
    this.id = const Value.absent(),
    required String deviceKey,
    required String modelId,
    this.backendType = const Value.absent(),
    required String eventType,
    required String details,
    this.failureReason = const Value.absent(),
    this.createdAt = const Value.absent(),
  })  : deviceKey = Value(deviceKey),
        modelId = Value(modelId),
        eventType = Value(eventType),
        details = Value(details);
  static Insertable<AiRuntimeEventRecord> custom({
    Expression<int>? id,
    Expression<String>? deviceKey,
    Expression<String>? modelId,
    Expression<String>? backendType,
    Expression<String>? eventType,
    Expression<String>? details,
    Expression<String>? failureReason,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceKey != null) 'device_key': deviceKey,
      if (modelId != null) 'model_id': modelId,
      if (backendType != null) 'backend_type': backendType,
      if (eventType != null) 'event_type': eventType,
      if (details != null) 'details': details,
      if (failureReason != null) 'failure_reason': failureReason,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  AiRuntimeEventsCompanion copyWith(
      {Value<int>? id,
      Value<String>? deviceKey,
      Value<String>? modelId,
      Value<String?>? backendType,
      Value<String>? eventType,
      Value<String>? details,
      Value<String?>? failureReason,
      Value<DateTime>? createdAt}) {
    return AiRuntimeEventsCompanion(
      id: id ?? this.id,
      deviceKey: deviceKey ?? this.deviceKey,
      modelId: modelId ?? this.modelId,
      backendType: backendType ?? this.backendType,
      eventType: eventType ?? this.eventType,
      details: details ?? this.details,
      failureReason: failureReason ?? this.failureReason,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (deviceKey.present) {
      map['device_key'] = Variable<String>(deviceKey.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (backendType.present) {
      map['backend_type'] = Variable<String>(backendType.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (details.present) {
      map['details'] = Variable<String>(details.value);
    }
    if (failureReason.present) {
      map['failure_reason'] = Variable<String>(failureReason.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiRuntimeEventsCompanion(')
          ..write('id: $id, ')
          ..write('deviceKey: $deviceKey, ')
          ..write('modelId: $modelId, ')
          ..write('backendType: $backendType, ')
          ..write('eventType: $eventType, ')
          ..write('details: $details, ')
          ..write('failureReason: $failureReason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $NoteAttachmentsTable noteAttachments =
      $NoteAttachmentsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $RoutineItemsTable routineItems = $RoutineItemsTable(this);
  late final $RoutineLogsTable routineLogs = $RoutineLogsTable(this);
  late final $EventSuggestionsTable eventSuggestions =
      $EventSuggestionsTable(this);
  late final $AiJobsTable aiJobs = $AiJobsTable(this);
  late final $AiSuggestionsTable aiSuggestions = $AiSuggestionsTable(this);
  late final $LabelsTable labels = $LabelsTable(this);
  late final $PinnedLabelsTable pinnedLabels = $PinnedLabelsTable(this);
  late final $AiChatConversationsTable aiChatConversations =
      $AiChatConversationsTable(this);
  late final $AiChatMessagesTable aiChatMessages = $AiChatMessagesTable(this);
  late final $AiModelLibraryTable aiModelLibrary = $AiModelLibraryTable(this);
  late final $AiRuntimeProfilesTable aiRuntimeProfiles =
      $AiRuntimeProfilesTable(this);
  late final $AiRuntimeSelectionsTable aiRuntimeSelections =
      $AiRuntimeSelectionsTable(this);
  late final $AiRuntimeEventsTable aiRuntimeEvents =
      $AiRuntimeEventsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        notes,
        noteAttachments,
        tasks,
        routineItems,
        routineLogs,
        eventSuggestions,
        aiJobs,
        aiSuggestions,
        labels,
        pinnedLabels,
        aiChatConversations,
        aiChatMessages,
        aiModelLibrary,
        aiRuntimeProfiles,
        aiRuntimeSelections,
        aiRuntimeEvents
      ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('notes',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('note_attachments', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
}

typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  required String title,
  required String originalText,
  Value<String?> refinedText,
  Value<String> aiStatus,
  Value<String?> aiError,
  Value<int> aiRevision,
  Value<String?> aiPrimaryKind,
  Value<String?> aiPrimaryCategory,
  Value<double?> aiConfidence,
  Value<String?> aiIntentClass,
  Value<String?> aiDecisionReason,
  Value<DateTime?> lastAiProcessedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String?> tags,
  Value<int> manualOrder,
  Value<bool> isPinned,
  Value<bool> isArchived,
  Value<DateTime?> trashedAt,
  Value<int?> colorIndex,
  Value<bool> isChecklist,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<String> originalText,
  Value<String?> refinedText,
  Value<String> aiStatus,
  Value<String?> aiError,
  Value<int> aiRevision,
  Value<String?> aiPrimaryKind,
  Value<String?> aiPrimaryCategory,
  Value<double?> aiConfidence,
  Value<String?> aiIntentClass,
  Value<String?> aiDecisionReason,
  Value<DateTime?> lastAiProcessedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String?> tags,
  Value<int> manualOrder,
  Value<bool> isPinned,
  Value<bool> isArchived,
  Value<DateTime?> trashedAt,
  Value<int?> colorIndex,
  Value<bool> isChecklist,
});

final class $$NotesTableReferences
    extends BaseReferences<_$AppDatabase, $NotesTable, Note> {
  $$NotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$NoteAttachmentsTable, List<NoteAttachment>>
      _noteAttachmentsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.noteAttachments,
              aliasName:
                  $_aliasNameGenerator(db.notes.id, db.noteAttachments.noteId));

  $$NoteAttachmentsTableProcessedTableManager get noteAttachmentsRefs {
    final manager =
        $$NoteAttachmentsTableTableManager($_db, $_db.noteAttachments)
            .filter((f) => f.noteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_noteAttachmentsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$EventSuggestionsTable, List<EventSuggestion>>
      _eventSuggestionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.eventSuggestions,
              aliasName: $_aliasNameGenerator(
                  db.notes.id, db.eventSuggestions.sourceNoteId));

  $$EventSuggestionsTableProcessedTableManager get eventSuggestionsRefs {
    final manager = $$EventSuggestionsTableTableManager(
            $_db, $_db.eventSuggestions)
        .filter((f) => f.sourceNoteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_eventSuggestionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AiJobsTable, List<AiJob>> _aiJobsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.aiJobs,
          aliasName: $_aliasNameGenerator(db.notes.id, db.aiJobs.noteId));

  $$AiJobsTableProcessedTableManager get aiJobsRefs {
    final manager = $$AiJobsTableTableManager($_db, $_db.aiJobs)
        .filter((f) => f.noteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_aiJobsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AiSuggestionsTable, List<AiSuggestionEntry>>
      _aiSuggestionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.aiSuggestions,
              aliasName: $_aliasNameGenerator(
                  db.notes.id, db.aiSuggestions.sourceNoteId));

  $$AiSuggestionsTableProcessedTableManager get aiSuggestionsRefs {
    final manager = $$AiSuggestionsTableTableManager($_db, $_db.aiSuggestions)
        .filter((f) => f.sourceNoteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_aiSuggestionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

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

  ColumnFilters<int> get aiRevision => $composableBuilder(
      column: $table.aiRevision, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiPrimaryKind => $composableBuilder(
      column: $table.aiPrimaryKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiPrimaryCategory => $composableBuilder(
      column: $table.aiPrimaryCategory,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get aiConfidence => $composableBuilder(
      column: $table.aiConfidence, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiIntentClass => $composableBuilder(
      column: $table.aiIntentClass, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiDecisionReason => $composableBuilder(
      column: $table.aiDecisionReason,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastAiProcessedAt => $composableBuilder(
      column: $table.lastAiProcessedAt,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isPinned => $composableBuilder(
      column: $table.isPinned, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get colorIndex => $composableBuilder(
      column: $table.colorIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isChecklist => $composableBuilder(
      column: $table.isChecklist, builder: (column) => ColumnFilters(column));

  Expression<bool> noteAttachmentsRefs(
      Expression<bool> Function($$NoteAttachmentsTableFilterComposer f) f) {
    final $$NoteAttachmentsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.noteAttachments,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NoteAttachmentsTableFilterComposer(
              $db: $db,
              $table: $db.noteAttachments,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> eventSuggestionsRefs(
      Expression<bool> Function($$EventSuggestionsTableFilterComposer f) f) {
    final $$EventSuggestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.eventSuggestions,
        getReferencedColumn: (t) => t.sourceNoteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EventSuggestionsTableFilterComposer(
              $db: $db,
              $table: $db.eventSuggestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> aiJobsRefs(
      Expression<bool> Function($$AiJobsTableFilterComposer f) f) {
    final $$AiJobsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiJobs,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiJobsTableFilterComposer(
              $db: $db,
              $table: $db.aiJobs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> aiSuggestionsRefs(
      Expression<bool> Function($$AiSuggestionsTableFilterComposer f) f) {
    final $$AiSuggestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiSuggestions,
        getReferencedColumn: (t) => t.sourceNoteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiSuggestionsTableFilterComposer(
              $db: $db,
              $table: $db.aiSuggestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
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

  ColumnOrderings<int> get aiRevision => $composableBuilder(
      column: $table.aiRevision, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiPrimaryKind => $composableBuilder(
      column: $table.aiPrimaryKind,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiPrimaryCategory => $composableBuilder(
      column: $table.aiPrimaryCategory,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get aiConfidence => $composableBuilder(
      column: $table.aiConfidence,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiIntentClass => $composableBuilder(
      column: $table.aiIntentClass,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiDecisionReason => $composableBuilder(
      column: $table.aiDecisionReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastAiProcessedAt => $composableBuilder(
      column: $table.lastAiProcessedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isPinned => $composableBuilder(
      column: $table.isPinned, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get colorIndex => $composableBuilder(
      column: $table.colorIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isChecklist => $composableBuilder(
      column: $table.isChecklist, builder: (column) => ColumnOrderings(column));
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

  GeneratedColumn<int> get aiRevision => $composableBuilder(
      column: $table.aiRevision, builder: (column) => column);

  GeneratedColumn<String> get aiPrimaryKind => $composableBuilder(
      column: $table.aiPrimaryKind, builder: (column) => column);

  GeneratedColumn<String> get aiPrimaryCategory => $composableBuilder(
      column: $table.aiPrimaryCategory, builder: (column) => column);

  GeneratedColumn<double> get aiConfidence => $composableBuilder(
      column: $table.aiConfidence, builder: (column) => column);

  GeneratedColumn<String> get aiIntentClass => $composableBuilder(
      column: $table.aiIntentClass, builder: (column) => column);

  GeneratedColumn<String> get aiDecisionReason => $composableBuilder(
      column: $table.aiDecisionReason, builder: (column) => column);

  GeneratedColumn<DateTime> get lastAiProcessedAt => $composableBuilder(
      column: $table.lastAiProcessedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => column);

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<int> get colorIndex => $composableBuilder(
      column: $table.colorIndex, builder: (column) => column);

  GeneratedColumn<bool> get isChecklist => $composableBuilder(
      column: $table.isChecklist, builder: (column) => column);

  Expression<T> noteAttachmentsRefs<T extends Object>(
      Expression<T> Function($$NoteAttachmentsTableAnnotationComposer a) f) {
    final $$NoteAttachmentsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.noteAttachments,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NoteAttachmentsTableAnnotationComposer(
              $db: $db,
              $table: $db.noteAttachments,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> eventSuggestionsRefs<T extends Object>(
      Expression<T> Function($$EventSuggestionsTableAnnotationComposer a) f) {
    final $$EventSuggestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.eventSuggestions,
        getReferencedColumn: (t) => t.sourceNoteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EventSuggestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.eventSuggestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> aiJobsRefs<T extends Object>(
      Expression<T> Function($$AiJobsTableAnnotationComposer a) f) {
    final $$AiJobsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiJobs,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiJobsTableAnnotationComposer(
              $db: $db,
              $table: $db.aiJobs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> aiSuggestionsRefs<T extends Object>(
      Expression<T> Function($$AiSuggestionsTableAnnotationComposer a) f) {
    final $$AiSuggestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiSuggestions,
        getReferencedColumn: (t) => t.sourceNoteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiSuggestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.aiSuggestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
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
    (Note, $$NotesTableReferences),
    Note,
    PrefetchHooks Function(
        {bool noteAttachmentsRefs,
        bool eventSuggestionsRefs,
        bool aiJobsRefs,
        bool aiSuggestionsRefs})> {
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
            Value<int> aiRevision = const Value.absent(),
            Value<String?> aiPrimaryKind = const Value.absent(),
            Value<String?> aiPrimaryCategory = const Value.absent(),
            Value<double?> aiConfidence = const Value.absent(),
            Value<String?> aiIntentClass = const Value.absent(),
            Value<String?> aiDecisionReason = const Value.absent(),
            Value<DateTime?> lastAiProcessedAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<String?> tags = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
            Value<bool> isPinned = const Value.absent(),
            Value<bool> isArchived = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<int?> colorIndex = const Value.absent(),
            Value<bool> isChecklist = const Value.absent(),
          }) =>
              NotesCompanion(
            id: id,
            title: title,
            originalText: originalText,
            refinedText: refinedText,
            aiStatus: aiStatus,
            aiError: aiError,
            aiRevision: aiRevision,
            aiPrimaryKind: aiPrimaryKind,
            aiPrimaryCategory: aiPrimaryCategory,
            aiConfidence: aiConfidence,
            aiIntentClass: aiIntentClass,
            aiDecisionReason: aiDecisionReason,
            lastAiProcessedAt: lastAiProcessedAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            tags: tags,
            manualOrder: manualOrder,
            isPinned: isPinned,
            isArchived: isArchived,
            trashedAt: trashedAt,
            colorIndex: colorIndex,
            isChecklist: isChecklist,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String title,
            required String originalText,
            Value<String?> refinedText = const Value.absent(),
            Value<String> aiStatus = const Value.absent(),
            Value<String?> aiError = const Value.absent(),
            Value<int> aiRevision = const Value.absent(),
            Value<String?> aiPrimaryKind = const Value.absent(),
            Value<String?> aiPrimaryCategory = const Value.absent(),
            Value<double?> aiConfidence = const Value.absent(),
            Value<String?> aiIntentClass = const Value.absent(),
            Value<String?> aiDecisionReason = const Value.absent(),
            Value<DateTime?> lastAiProcessedAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<String?> tags = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
            Value<bool> isPinned = const Value.absent(),
            Value<bool> isArchived = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<int?> colorIndex = const Value.absent(),
            Value<bool> isChecklist = const Value.absent(),
          }) =>
              NotesCompanion.insert(
            id: id,
            title: title,
            originalText: originalText,
            refinedText: refinedText,
            aiStatus: aiStatus,
            aiError: aiError,
            aiRevision: aiRevision,
            aiPrimaryKind: aiPrimaryKind,
            aiPrimaryCategory: aiPrimaryCategory,
            aiConfidence: aiConfidence,
            aiIntentClass: aiIntentClass,
            aiDecisionReason: aiDecisionReason,
            lastAiProcessedAt: lastAiProcessedAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            tags: tags,
            manualOrder: manualOrder,
            isPinned: isPinned,
            isArchived: isArchived,
            trashedAt: trashedAt,
            colorIndex: colorIndex,
            isChecklist: isChecklist,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$NotesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {noteAttachmentsRefs = false,
              eventSuggestionsRefs = false,
              aiJobsRefs = false,
              aiSuggestionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (noteAttachmentsRefs) db.noteAttachments,
                if (eventSuggestionsRefs) db.eventSuggestions,
                if (aiJobsRefs) db.aiJobs,
                if (aiSuggestionsRefs) db.aiSuggestions
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (noteAttachmentsRefs)
                    await $_getPrefetchedData<Note, $NotesTable,
                            NoteAttachment>(
                        currentTable: table,
                        referencedTable: $$NotesTableReferences
                            ._noteAttachmentsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0)
                                .noteAttachmentsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.noteId == item.id),
                        typedResults: items),
                  if (eventSuggestionsRefs)
                    await $_getPrefetchedData<Note, $NotesTable,
                            EventSuggestion>(
                        currentTable: table,
                        referencedTable: $$NotesTableReferences
                            ._eventSuggestionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0)
                                .eventSuggestionsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourceNoteId == item.id),
                        typedResults: items),
                  if (aiJobsRefs)
                    await $_getPrefetchedData<Note, $NotesTable, AiJob>(
                        currentTable: table,
                        referencedTable:
                            $$NotesTableReferences._aiJobsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0).aiJobsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.noteId == item.id),
                        typedResults: items),
                  if (aiSuggestionsRefs)
                    await $_getPrefetchedData<Note, $NotesTable,
                            AiSuggestionEntry>(
                        currentTable: table,
                        referencedTable:
                            $$NotesTableReferences._aiSuggestionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0)
                                .aiSuggestionsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourceNoteId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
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
    (Note, $$NotesTableReferences),
    Note,
    PrefetchHooks Function(
        {bool noteAttachmentsRefs,
        bool eventSuggestionsRefs,
        bool aiJobsRefs,
        bool aiSuggestionsRefs})>;
typedef $$NoteAttachmentsTableCreateCompanionBuilder = NoteAttachmentsCompanion
    Function({
  Value<int> id,
  required int noteId,
  required String filePath,
  Value<DateTime> createdAt,
});
typedef $$NoteAttachmentsTableUpdateCompanionBuilder = NoteAttachmentsCompanion
    Function({
  Value<int> id,
  Value<int> noteId,
  Value<String> filePath,
  Value<DateTime> createdAt,
});

final class $$NoteAttachmentsTableReferences extends BaseReferences<
    _$AppDatabase, $NoteAttachmentsTable, NoteAttachment> {
  $$NoteAttachmentsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _noteIdTable(_$AppDatabase db) => db.notes.createAlias(
      $_aliasNameGenerator(db.noteAttachments.noteId, db.notes.id));

  $$NotesTableProcessedTableManager get noteId {
    final $_column = $_itemColumn<int>('note_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_noteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$NoteAttachmentsTableFilterComposer
    extends Composer<_$AppDatabase, $NoteAttachmentsTable> {
  $$NoteAttachmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get filePath => $composableBuilder(
      column: $table.filePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get noteId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NoteAttachmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $NoteAttachmentsTable> {
  $$NoteAttachmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get filePath => $composableBuilder(
      column: $table.filePath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get noteId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NoteAttachmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NoteAttachmentsTable> {
  $$NoteAttachmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$NotesTableAnnotationComposer get noteId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NoteAttachmentsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NoteAttachmentsTable,
    NoteAttachment,
    $$NoteAttachmentsTableFilterComposer,
    $$NoteAttachmentsTableOrderingComposer,
    $$NoteAttachmentsTableAnnotationComposer,
    $$NoteAttachmentsTableCreateCompanionBuilder,
    $$NoteAttachmentsTableUpdateCompanionBuilder,
    (NoteAttachment, $$NoteAttachmentsTableReferences),
    NoteAttachment,
    PrefetchHooks Function({bool noteId})> {
  $$NoteAttachmentsTableTableManager(
      _$AppDatabase db, $NoteAttachmentsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoteAttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoteAttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoteAttachmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> noteId = const Value.absent(),
            Value<String> filePath = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              NoteAttachmentsCompanion(
            id: id,
            noteId: noteId,
            filePath: filePath,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int noteId,
            required String filePath,
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              NoteAttachmentsCompanion.insert(
            id: id,
            noteId: noteId,
            filePath: filePath,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$NoteAttachmentsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({noteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (noteId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.noteId,
                    referencedTable:
                        $$NoteAttachmentsTableReferences._noteIdTable(db),
                    referencedColumn:
                        $$NoteAttachmentsTableReferences._noteIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$NoteAttachmentsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NoteAttachmentsTable,
    NoteAttachment,
    $$NoteAttachmentsTableFilterComposer,
    $$NoteAttachmentsTableOrderingComposer,
    $$NoteAttachmentsTableAnnotationComposer,
    $$NoteAttachmentsTableCreateCompanionBuilder,
    $$NoteAttachmentsTableUpdateCompanionBuilder,
    (NoteAttachment, $$NoteAttachmentsTableReferences),
    NoteAttachment,
    PrefetchHooks Function({bool noteId})>;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  required String title,
  Value<String?> details,
  Value<DateTime?> dueAt,
  Value<DateTime?> reminderAt,
  Value<String> status,
  Value<String?> category,
  Value<String> placement,
  Value<String> priority,
  Value<DateTime?> archivedAt,
  Value<DateTime?> trashedAt,
  Value<int> manualOrder,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  Value<String> title,
  Value<String?> details,
  Value<DateTime?> dueAt,
  Value<DateTime?> reminderAt,
  Value<String> status,
  Value<String?> category,
  Value<String> placement,
  Value<String> priority,
  Value<DateTime?> archivedAt,
  Value<DateTime?> trashedAt,
  Value<int> manualOrder,
});

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get dueAt => $composableBuilder(
      column: $table.dueAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get reminderAt => $composableBuilder(
      column: $table.reminderAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get placement => $composableBuilder(
      column: $table.placement, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get archivedAt => $composableBuilder(
      column: $table.archivedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnFilters(column));
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get dueAt => $composableBuilder(
      column: $table.dueAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get reminderAt => $composableBuilder(
      column: $table.reminderAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get placement => $composableBuilder(
      column: $table.placement, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get archivedAt => $composableBuilder(
      column: $table.archivedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnOrderings(column));
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get details =>
      $composableBuilder(column: $table.details, builder: (column) => column);

  GeneratedColumn<DateTime> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<DateTime> get reminderAt => $composableBuilder(
      column: $table.reminderAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get placement =>
      $composableBuilder(column: $table.placement, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<DateTime> get archivedAt => $composableBuilder(
      column: $table.archivedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => column);
}

class $$TasksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TasksTable,
    Task,
    $$TasksTableFilterComposer,
    $$TasksTableOrderingComposer,
    $$TasksTableAnnotationComposer,
    $$TasksTableCreateCompanionBuilder,
    $$TasksTableUpdateCompanionBuilder,
    (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
    Task,
    PrefetchHooks Function()> {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> details = const Value.absent(),
            Value<DateTime?> dueAt = const Value.absent(),
            Value<DateTime?> reminderAt = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String> placement = const Value.absent(),
            Value<String> priority = const Value.absent(),
            Value<DateTime?> archivedAt = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
          }) =>
              TasksCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            dueAt: dueAt,
            reminderAt: reminderAt,
            status: status,
            category: category,
            placement: placement,
            priority: priority,
            archivedAt: archivedAt,
            trashedAt: trashedAt,
            manualOrder: manualOrder,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            required String title,
            Value<String?> details = const Value.absent(),
            Value<DateTime?> dueAt = const Value.absent(),
            Value<DateTime?> reminderAt = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String> placement = const Value.absent(),
            Value<String> priority = const Value.absent(),
            Value<DateTime?> archivedAt = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
          }) =>
              TasksCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            dueAt: dueAt,
            reminderAt: reminderAt,
            status: status,
            category: category,
            placement: placement,
            priority: priority,
            archivedAt: archivedAt,
            trashedAt: trashedAt,
            manualOrder: manualOrder,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$TasksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TasksTable,
    Task,
    $$TasksTableFilterComposer,
    $$TasksTableOrderingComposer,
    $$TasksTableAnnotationComposer,
    $$TasksTableCreateCompanionBuilder,
    $$TasksTableUpdateCompanionBuilder,
    (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
    Task,
    PrefetchHooks Function()>;
typedef $$RoutineItemsTableCreateCompanionBuilder = RoutineItemsCompanion
    Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  required String title,
  Value<String?> details,
  Value<String> repeatPattern,
  Value<String?> repeatDaysCsv,
  Value<int?> scheduledMinutes,
  Value<int?> reminderMinutes,
  Value<DateTime> createdAt,
  Value<int> manualOrder,
  Value<bool> archived,
  Value<DateTime?> trashedAt,
});
typedef $$RoutineItemsTableUpdateCompanionBuilder = RoutineItemsCompanion
    Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  Value<String> title,
  Value<String?> details,
  Value<String> repeatPattern,
  Value<String?> repeatDaysCsv,
  Value<int?> scheduledMinutes,
  Value<int?> reminderMinutes,
  Value<DateTime> createdAt,
  Value<int> manualOrder,
  Value<bool> archived,
  Value<DateTime?> trashedAt,
});

final class $$RoutineItemsTableReferences
    extends BaseReferences<_$AppDatabase, $RoutineItemsTable, RoutineItem> {
  $$RoutineItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RoutineLogsTable, List<RoutineLog>>
      _routineLogsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.routineLogs,
              aliasName: $_aliasNameGenerator(
                  db.routineItems.id, db.routineLogs.routineItemId));

  $$RoutineLogsTableProcessedTableManager get routineLogsRefs {
    final manager = $$RoutineLogsTableTableManager($_db, $_db.routineLogs)
        .filter((f) => f.routineItemId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_routineLogsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$RoutineItemsTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineItemsTable> {
  $$RoutineItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get repeatDaysCsv => $composableBuilder(
      column: $table.repeatDaysCsv, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get scheduledMinutes => $composableBuilder(
      column: $table.scheduledMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reminderMinutes => $composableBuilder(
      column: $table.reminderMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> routineLogsRefs(
      Expression<bool> Function($$RoutineLogsTableFilterComposer f) f) {
    final $$RoutineLogsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.routineLogs,
        getReferencedColumn: (t) => t.routineItemId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RoutineLogsTableFilterComposer(
              $db: $db,
              $table: $db.routineLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$RoutineItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineItemsTable> {
  $$RoutineItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get repeatDaysCsv => $composableBuilder(
      column: $table.repeatDaysCsv,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get scheduledMinutes => $composableBuilder(
      column: $table.scheduledMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reminderMinutes => $composableBuilder(
      column: $table.reminderMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnOrderings(column));
}

class $$RoutineItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineItemsTable> {
  $$RoutineItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sourceNoteId => $composableBuilder(
      column: $table.sourceNoteId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get details =>
      $composableBuilder(column: $table.details, builder: (column) => column);

  GeneratedColumn<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern, builder: (column) => column);

  GeneratedColumn<String> get repeatDaysCsv => $composableBuilder(
      column: $table.repeatDaysCsv, builder: (column) => column);

  GeneratedColumn<int> get scheduledMinutes => $composableBuilder(
      column: $table.scheduledMinutes, builder: (column) => column);

  GeneratedColumn<int> get reminderMinutes => $composableBuilder(
      column: $table.reminderMinutes, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get manualOrder => $composableBuilder(
      column: $table.manualOrder, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  Expression<T> routineLogsRefs<T extends Object>(
      Expression<T> Function($$RoutineLogsTableAnnotationComposer a) f) {
    final $$RoutineLogsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.routineLogs,
        getReferencedColumn: (t) => t.routineItemId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RoutineLogsTableAnnotationComposer(
              $db: $db,
              $table: $db.routineLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$RoutineItemsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RoutineItemsTable,
    RoutineItem,
    $$RoutineItemsTableFilterComposer,
    $$RoutineItemsTableOrderingComposer,
    $$RoutineItemsTableAnnotationComposer,
    $$RoutineItemsTableCreateCompanionBuilder,
    $$RoutineItemsTableUpdateCompanionBuilder,
    (RoutineItem, $$RoutineItemsTableReferences),
    RoutineItem,
    PrefetchHooks Function({bool routineLogsRefs})> {
  $$RoutineItemsTableTableManager(_$AppDatabase db, $RoutineItemsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> details = const Value.absent(),
            Value<String> repeatPattern = const Value.absent(),
            Value<String?> repeatDaysCsv = const Value.absent(),
            Value<int?> scheduledMinutes = const Value.absent(),
            Value<int?> reminderMinutes = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
          }) =>
              RoutineItemsCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            repeatPattern: repeatPattern,
            repeatDaysCsv: repeatDaysCsv,
            scheduledMinutes: scheduledMinutes,
            reminderMinutes: reminderMinutes,
            createdAt: createdAt,
            manualOrder: manualOrder,
            archived: archived,
            trashedAt: trashedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            required String title,
            Value<String?> details = const Value.absent(),
            Value<String> repeatPattern = const Value.absent(),
            Value<String?> repeatDaysCsv = const Value.absent(),
            Value<int?> scheduledMinutes = const Value.absent(),
            Value<int?> reminderMinutes = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> manualOrder = const Value.absent(),
            Value<bool> archived = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
          }) =>
              RoutineItemsCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            repeatPattern: repeatPattern,
            repeatDaysCsv: repeatDaysCsv,
            scheduledMinutes: scheduledMinutes,
            reminderMinutes: reminderMinutes,
            createdAt: createdAt,
            manualOrder: manualOrder,
            archived: archived,
            trashedAt: trashedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$RoutineItemsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({routineLogsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (routineLogsRefs) db.routineLogs],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (routineLogsRefs)
                    await $_getPrefetchedData<RoutineItem, $RoutineItemsTable,
                            RoutineLog>(
                        currentTable: table,
                        referencedTable: $$RoutineItemsTableReferences
                            ._routineLogsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$RoutineItemsTableReferences(db, table, p0)
                                .routineLogsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.routineItemId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$RoutineItemsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RoutineItemsTable,
    RoutineItem,
    $$RoutineItemsTableFilterComposer,
    $$RoutineItemsTableOrderingComposer,
    $$RoutineItemsTableAnnotationComposer,
    $$RoutineItemsTableCreateCompanionBuilder,
    $$RoutineItemsTableUpdateCompanionBuilder,
    (RoutineItem, $$RoutineItemsTableReferences),
    RoutineItem,
    PrefetchHooks Function({bool routineLogsRefs})>;
typedef $$RoutineLogsTableCreateCompanionBuilder = RoutineLogsCompanion
    Function({
  Value<int> id,
  required int routineItemId,
  required String dayKey,
  Value<bool> completed,
  Value<DateTime?> completedAt,
});
typedef $$RoutineLogsTableUpdateCompanionBuilder = RoutineLogsCompanion
    Function({
  Value<int> id,
  Value<int> routineItemId,
  Value<String> dayKey,
  Value<bool> completed,
  Value<DateTime?> completedAt,
});

final class $$RoutineLogsTableReferences
    extends BaseReferences<_$AppDatabase, $RoutineLogsTable, RoutineLog> {
  $$RoutineLogsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RoutineItemsTable _routineItemIdTable(_$AppDatabase db) =>
      db.routineItems.createAlias($_aliasNameGenerator(
          db.routineLogs.routineItemId, db.routineItems.id));

  $$RoutineItemsTableProcessedTableManager get routineItemId {
    final $_column = $_itemColumn<int>('routine_item_id')!;

    final manager = $$RoutineItemsTableTableManager($_db, $_db.routineItems)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routineItemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$RoutineLogsTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineLogsTable> {
  $$RoutineLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dayKey => $composableBuilder(
      column: $table.dayKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => ColumnFilters(column));

  $$RoutineItemsTableFilterComposer get routineItemId {
    final $$RoutineItemsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.routineItemId,
        referencedTable: $db.routineItems,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RoutineItemsTableFilterComposer(
              $db: $db,
              $table: $db.routineItems,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RoutineLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineLogsTable> {
  $$RoutineLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dayKey => $composableBuilder(
      column: $table.dayKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => ColumnOrderings(column));

  $$RoutineItemsTableOrderingComposer get routineItemId {
    final $$RoutineItemsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.routineItemId,
        referencedTable: $db.routineItems,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RoutineItemsTableOrderingComposer(
              $db: $db,
              $table: $db.routineItems,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RoutineLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineLogsTable> {
  $$RoutineLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dayKey =>
      $composableBuilder(column: $table.dayKey, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => column);

  $$RoutineItemsTableAnnotationComposer get routineItemId {
    final $$RoutineItemsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.routineItemId,
        referencedTable: $db.routineItems,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$RoutineItemsTableAnnotationComposer(
              $db: $db,
              $table: $db.routineItems,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$RoutineLogsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RoutineLogsTable,
    RoutineLog,
    $$RoutineLogsTableFilterComposer,
    $$RoutineLogsTableOrderingComposer,
    $$RoutineLogsTableAnnotationComposer,
    $$RoutineLogsTableCreateCompanionBuilder,
    $$RoutineLogsTableUpdateCompanionBuilder,
    (RoutineLog, $$RoutineLogsTableReferences),
    RoutineLog,
    PrefetchHooks Function({bool routineItemId})> {
  $$RoutineLogsTableTableManager(_$AppDatabase db, $RoutineLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> routineItemId = const Value.absent(),
            Value<String> dayKey = const Value.absent(),
            Value<bool> completed = const Value.absent(),
            Value<DateTime?> completedAt = const Value.absent(),
          }) =>
              RoutineLogsCompanion(
            id: id,
            routineItemId: routineItemId,
            dayKey: dayKey,
            completed: completed,
            completedAt: completedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int routineItemId,
            required String dayKey,
            Value<bool> completed = const Value.absent(),
            Value<DateTime?> completedAt = const Value.absent(),
          }) =>
              RoutineLogsCompanion.insert(
            id: id,
            routineItemId: routineItemId,
            dayKey: dayKey,
            completed: completed,
            completedAt: completedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$RoutineLogsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({routineItemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (routineItemId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.routineItemId,
                    referencedTable:
                        $$RoutineLogsTableReferences._routineItemIdTable(db),
                    referencedColumn:
                        $$RoutineLogsTableReferences._routineItemIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$RoutineLogsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RoutineLogsTable,
    RoutineLog,
    $$RoutineLogsTableFilterComposer,
    $$RoutineLogsTableOrderingComposer,
    $$RoutineLogsTableAnnotationComposer,
    $$RoutineLogsTableCreateCompanionBuilder,
    $$RoutineLogsTableUpdateCompanionBuilder,
    (RoutineLog, $$RoutineLogsTableReferences),
    RoutineLog,
    PrefetchHooks Function({bool routineItemId})>;
typedef $$EventSuggestionsTableCreateCompanionBuilder
    = EventSuggestionsCompanion Function({
  Value<int> id,
  required int sourceNoteId,
  required String title,
  Value<DateTime?> startAt,
  Value<DateTime?> endAt,
  Value<bool> confirmedToCalendar,
});
typedef $$EventSuggestionsTableUpdateCompanionBuilder
    = EventSuggestionsCompanion Function({
  Value<int> id,
  Value<int> sourceNoteId,
  Value<String> title,
  Value<DateTime?> startAt,
  Value<DateTime?> endAt,
  Value<bool> confirmedToCalendar,
});

final class $$EventSuggestionsTableReferences extends BaseReferences<
    _$AppDatabase, $EventSuggestionsTable, EventSuggestion> {
  $$EventSuggestionsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _sourceNoteIdTable(_$AppDatabase db) =>
      db.notes.createAlias(
          $_aliasNameGenerator(db.eventSuggestions.sourceNoteId, db.notes.id));

  $$NotesTableProcessedTableManager get sourceNoteId {
    final $_column = $_itemColumn<int>('source_note_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceNoteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$EventSuggestionsTableFilterComposer
    extends Composer<_$AppDatabase, $EventSuggestionsTable> {
  $$EventSuggestionsTableFilterComposer({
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

  ColumnFilters<DateTime> get startAt => $composableBuilder(
      column: $table.startAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endAt => $composableBuilder(
      column: $table.endAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get confirmedToCalendar => $composableBuilder(
      column: $table.confirmedToCalendar,
      builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get sourceNoteId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EventSuggestionsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventSuggestionsTable> {
  $$EventSuggestionsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get startAt => $composableBuilder(
      column: $table.startAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endAt => $composableBuilder(
      column: $table.endAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get confirmedToCalendar => $composableBuilder(
      column: $table.confirmedToCalendar,
      builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get sourceNoteId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EventSuggestionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventSuggestionsTable> {
  $$EventSuggestionsTableAnnotationComposer({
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

  GeneratedColumn<DateTime> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endAt =>
      $composableBuilder(column: $table.endAt, builder: (column) => column);

  GeneratedColumn<bool> get confirmedToCalendar => $composableBuilder(
      column: $table.confirmedToCalendar, builder: (column) => column);

  $$NotesTableAnnotationComposer get sourceNoteId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EventSuggestionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $EventSuggestionsTable,
    EventSuggestion,
    $$EventSuggestionsTableFilterComposer,
    $$EventSuggestionsTableOrderingComposer,
    $$EventSuggestionsTableAnnotationComposer,
    $$EventSuggestionsTableCreateCompanionBuilder,
    $$EventSuggestionsTableUpdateCompanionBuilder,
    (EventSuggestion, $$EventSuggestionsTableReferences),
    EventSuggestion,
    PrefetchHooks Function({bool sourceNoteId})> {
  $$EventSuggestionsTableTableManager(
      _$AppDatabase db, $EventSuggestionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventSuggestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventSuggestionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventSuggestionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sourceNoteId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<DateTime?> startAt = const Value.absent(),
            Value<DateTime?> endAt = const Value.absent(),
            Value<bool> confirmedToCalendar = const Value.absent(),
          }) =>
              EventSuggestionsCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            startAt: startAt,
            endAt: endAt,
            confirmedToCalendar: confirmedToCalendar,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sourceNoteId,
            required String title,
            Value<DateTime?> startAt = const Value.absent(),
            Value<DateTime?> endAt = const Value.absent(),
            Value<bool> confirmedToCalendar = const Value.absent(),
          }) =>
              EventSuggestionsCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            startAt: startAt,
            endAt: endAt,
            confirmedToCalendar: confirmedToCalendar,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$EventSuggestionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sourceNoteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (sourceNoteId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourceNoteId,
                    referencedTable: $$EventSuggestionsTableReferences
                        ._sourceNoteIdTable(db),
                    referencedColumn: $$EventSuggestionsTableReferences
                        ._sourceNoteIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$EventSuggestionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $EventSuggestionsTable,
    EventSuggestion,
    $$EventSuggestionsTableFilterComposer,
    $$EventSuggestionsTableOrderingComposer,
    $$EventSuggestionsTableAnnotationComposer,
    $$EventSuggestionsTableCreateCompanionBuilder,
    $$EventSuggestionsTableUpdateCompanionBuilder,
    (EventSuggestion, $$EventSuggestionsTableReferences),
    EventSuggestion,
    PrefetchHooks Function({bool sourceNoteId})>;
typedef $$AiJobsTableCreateCompanionBuilder = AiJobsCompanion Function({
  Value<int> id,
  required int noteId,
  required int noteRevision,
  Value<String> status,
  Value<DateTime> startedAt,
  Value<DateTime?> finishedAt,
  Value<DateTime?> notifiedAt,
  Value<String?> errorStage,
  Value<String?> errorMessage,
  Value<String?> modelName,
  Value<String?> promptVersion,
});
typedef $$AiJobsTableUpdateCompanionBuilder = AiJobsCompanion Function({
  Value<int> id,
  Value<int> noteId,
  Value<int> noteRevision,
  Value<String> status,
  Value<DateTime> startedAt,
  Value<DateTime?> finishedAt,
  Value<DateTime?> notifiedAt,
  Value<String?> errorStage,
  Value<String?> errorMessage,
  Value<String?> modelName,
  Value<String?> promptVersion,
});

final class $$AiJobsTableReferences
    extends BaseReferences<_$AppDatabase, $AiJobsTable, AiJob> {
  $$AiJobsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _noteIdTable(_$AppDatabase db) =>
      db.notes.createAlias($_aliasNameGenerator(db.aiJobs.noteId, db.notes.id));

  $$NotesTableProcessedTableManager get noteId {
    final $_column = $_itemColumn<int>('note_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_noteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$AiJobsTableFilterComposer
    extends Composer<_$AppDatabase, $AiJobsTable> {
  $$AiJobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get notifiedAt => $composableBuilder(
      column: $table.notifiedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get errorStage => $composableBuilder(
      column: $table.errorStage, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modelName => $composableBuilder(
      column: $table.modelName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get promptVersion => $composableBuilder(
      column: $table.promptVersion, builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get noteId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiJobsTableOrderingComposer
    extends Composer<_$AppDatabase, $AiJobsTable> {
  $$AiJobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get notifiedAt => $composableBuilder(
      column: $table.notifiedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get errorStage => $composableBuilder(
      column: $table.errorStage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modelName => $composableBuilder(
      column: $table.modelName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get promptVersion => $composableBuilder(
      column: $table.promptVersion,
      builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get noteId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiJobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiJobsTable> {
  $$AiJobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get notifiedAt => $composableBuilder(
      column: $table.notifiedAt, builder: (column) => column);

  GeneratedColumn<String> get errorStage => $composableBuilder(
      column: $table.errorStage, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => column);

  GeneratedColumn<String> get modelName =>
      $composableBuilder(column: $table.modelName, builder: (column) => column);

  GeneratedColumn<String> get promptVersion => $composableBuilder(
      column: $table.promptVersion, builder: (column) => column);

  $$NotesTableAnnotationComposer get noteId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiJobsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiJobsTable,
    AiJob,
    $$AiJobsTableFilterComposer,
    $$AiJobsTableOrderingComposer,
    $$AiJobsTableAnnotationComposer,
    $$AiJobsTableCreateCompanionBuilder,
    $$AiJobsTableUpdateCompanionBuilder,
    (AiJob, $$AiJobsTableReferences),
    AiJob,
    PrefetchHooks Function({bool noteId})> {
  $$AiJobsTableTableManager(_$AppDatabase db, $AiJobsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiJobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiJobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiJobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> noteId = const Value.absent(),
            Value<int> noteRevision = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime?> finishedAt = const Value.absent(),
            Value<DateTime?> notifiedAt = const Value.absent(),
            Value<String?> errorStage = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<String?> modelName = const Value.absent(),
            Value<String?> promptVersion = const Value.absent(),
          }) =>
              AiJobsCompanion(
            id: id,
            noteId: noteId,
            noteRevision: noteRevision,
            status: status,
            startedAt: startedAt,
            finishedAt: finishedAt,
            notifiedAt: notifiedAt,
            errorStage: errorStage,
            errorMessage: errorMessage,
            modelName: modelName,
            promptVersion: promptVersion,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int noteId,
            required int noteRevision,
            Value<String> status = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime?> finishedAt = const Value.absent(),
            Value<DateTime?> notifiedAt = const Value.absent(),
            Value<String?> errorStage = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<String?> modelName = const Value.absent(),
            Value<String?> promptVersion = const Value.absent(),
          }) =>
              AiJobsCompanion.insert(
            id: id,
            noteId: noteId,
            noteRevision: noteRevision,
            status: status,
            startedAt: startedAt,
            finishedAt: finishedAt,
            notifiedAt: notifiedAt,
            errorStage: errorStage,
            errorMessage: errorMessage,
            modelName: modelName,
            promptVersion: promptVersion,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$AiJobsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({noteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (noteId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.noteId,
                    referencedTable: $$AiJobsTableReferences._noteIdTable(db),
                    referencedColumn:
                        $$AiJobsTableReferences._noteIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$AiJobsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiJobsTable,
    AiJob,
    $$AiJobsTableFilterComposer,
    $$AiJobsTableOrderingComposer,
    $$AiJobsTableAnnotationComposer,
    $$AiJobsTableCreateCompanionBuilder,
    $$AiJobsTableUpdateCompanionBuilder,
    (AiJob, $$AiJobsTableReferences),
    AiJob,
    PrefetchHooks Function({bool noteId})>;
typedef $$AiSuggestionsTableCreateCompanionBuilder = AiSuggestionsCompanion
    Function({
  Value<int> id,
  required int sourceNoteId,
  required int noteRevision,
  required String kind,
  Value<String> status,
  required String title,
  Value<String?> details,
  Value<String?> category,
  Value<String?> commandIntent,
  Value<String?> suggestedDestination,
  Value<DateTime?> dueAt,
  Value<DateTime?> startAt,
  Value<DateTime?> endAt,
  Value<String?> repeatPattern,
  Value<double?> confidence,
  Value<String?> extractedText,
  Value<String?> appliedEntityType,
  Value<int?> appliedEntityId,
  Value<String?> externalRef,
  Value<String?> metadataJson,
  Value<String> strength,
  Value<String> surfaceState,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> trashedAt,
  Value<bool> trashedWithSourceNote,
});
typedef $$AiSuggestionsTableUpdateCompanionBuilder = AiSuggestionsCompanion
    Function({
  Value<int> id,
  Value<int> sourceNoteId,
  Value<int> noteRevision,
  Value<String> kind,
  Value<String> status,
  Value<String> title,
  Value<String?> details,
  Value<String?> category,
  Value<String?> commandIntent,
  Value<String?> suggestedDestination,
  Value<DateTime?> dueAt,
  Value<DateTime?> startAt,
  Value<DateTime?> endAt,
  Value<String?> repeatPattern,
  Value<double?> confidence,
  Value<String?> extractedText,
  Value<String?> appliedEntityType,
  Value<int?> appliedEntityId,
  Value<String?> externalRef,
  Value<String?> metadataJson,
  Value<String> strength,
  Value<String> surfaceState,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> trashedAt,
  Value<bool> trashedWithSourceNote,
});

final class $$AiSuggestionsTableReferences extends BaseReferences<_$AppDatabase,
    $AiSuggestionsTable, AiSuggestionEntry> {
  $$AiSuggestionsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _sourceNoteIdTable(_$AppDatabase db) =>
      db.notes.createAlias(
          $_aliasNameGenerator(db.aiSuggestions.sourceNoteId, db.notes.id));

  $$NotesTableProcessedTableManager get sourceNoteId {
    final $_column = $_itemColumn<int>('source_note_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceNoteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$AiSuggestionsTableFilterComposer
    extends Composer<_$AppDatabase, $AiSuggestionsTable> {
  $$AiSuggestionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get commandIntent => $composableBuilder(
      column: $table.commandIntent, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get suggestedDestination => $composableBuilder(
      column: $table.suggestedDestination,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get dueAt => $composableBuilder(
      column: $table.dueAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startAt => $composableBuilder(
      column: $table.startAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endAt => $composableBuilder(
      column: $table.endAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get extractedText => $composableBuilder(
      column: $table.extractedText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appliedEntityType => $composableBuilder(
      column: $table.appliedEntityType,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get appliedEntityId => $composableBuilder(
      column: $table.appliedEntityId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get externalRef => $composableBuilder(
      column: $table.externalRef, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get strength => $composableBuilder(
      column: $table.strength, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get surfaceState => $composableBuilder(
      column: $table.surfaceState, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get trashedWithSourceNote => $composableBuilder(
      column: $table.trashedWithSourceNote,
      builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get sourceNoteId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiSuggestionsTableOrderingComposer
    extends Composer<_$AppDatabase, $AiSuggestionsTable> {
  $$AiSuggestionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get commandIntent => $composableBuilder(
      column: $table.commandIntent,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get suggestedDestination => $composableBuilder(
      column: $table.suggestedDestination,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get dueAt => $composableBuilder(
      column: $table.dueAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startAt => $composableBuilder(
      column: $table.startAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endAt => $composableBuilder(
      column: $table.endAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get extractedText => $composableBuilder(
      column: $table.extractedText,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appliedEntityType => $composableBuilder(
      column: $table.appliedEntityType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get appliedEntityId => $composableBuilder(
      column: $table.appliedEntityId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get externalRef => $composableBuilder(
      column: $table.externalRef, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get strength => $composableBuilder(
      column: $table.strength, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get surfaceState => $composableBuilder(
      column: $table.surfaceState,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt => $composableBuilder(
      column: $table.trashedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get trashedWithSourceNote => $composableBuilder(
      column: $table.trashedWithSourceNote,
      builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get sourceNoteId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiSuggestionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiSuggestionsTable> {
  $$AiSuggestionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get noteRevision => $composableBuilder(
      column: $table.noteRevision, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get details =>
      $composableBuilder(column: $table.details, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get commandIntent => $composableBuilder(
      column: $table.commandIntent, builder: (column) => column);

  GeneratedColumn<String> get suggestedDestination => $composableBuilder(
      column: $table.suggestedDestination, builder: (column) => column);

  GeneratedColumn<DateTime> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<DateTime> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endAt =>
      $composableBuilder(column: $table.endAt, builder: (column) => column);

  GeneratedColumn<String> get repeatPattern => $composableBuilder(
      column: $table.repeatPattern, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => column);

  GeneratedColumn<String> get extractedText => $composableBuilder(
      column: $table.extractedText, builder: (column) => column);

  GeneratedColumn<String> get appliedEntityType => $composableBuilder(
      column: $table.appliedEntityType, builder: (column) => column);

  GeneratedColumn<int> get appliedEntityId => $composableBuilder(
      column: $table.appliedEntityId, builder: (column) => column);

  GeneratedColumn<String> get externalRef => $composableBuilder(
      column: $table.externalRef, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => column);

  GeneratedColumn<String> get strength =>
      $composableBuilder(column: $table.strength, builder: (column) => column);

  GeneratedColumn<String> get surfaceState => $composableBuilder(
      column: $table.surfaceState, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<bool> get trashedWithSourceNote => $composableBuilder(
      column: $table.trashedWithSourceNote, builder: (column) => column);

  $$NotesTableAnnotationComposer get sourceNoteId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNoteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiSuggestionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiSuggestionsTable,
    AiSuggestionEntry,
    $$AiSuggestionsTableFilterComposer,
    $$AiSuggestionsTableOrderingComposer,
    $$AiSuggestionsTableAnnotationComposer,
    $$AiSuggestionsTableCreateCompanionBuilder,
    $$AiSuggestionsTableUpdateCompanionBuilder,
    (AiSuggestionEntry, $$AiSuggestionsTableReferences),
    AiSuggestionEntry,
    PrefetchHooks Function({bool sourceNoteId})> {
  $$AiSuggestionsTableTableManager(_$AppDatabase db, $AiSuggestionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiSuggestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiSuggestionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiSuggestionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sourceNoteId = const Value.absent(),
            Value<int> noteRevision = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> details = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> commandIntent = const Value.absent(),
            Value<String?> suggestedDestination = const Value.absent(),
            Value<DateTime?> dueAt = const Value.absent(),
            Value<DateTime?> startAt = const Value.absent(),
            Value<DateTime?> endAt = const Value.absent(),
            Value<String?> repeatPattern = const Value.absent(),
            Value<double?> confidence = const Value.absent(),
            Value<String?> extractedText = const Value.absent(),
            Value<String?> appliedEntityType = const Value.absent(),
            Value<int?> appliedEntityId = const Value.absent(),
            Value<String?> externalRef = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<String> strength = const Value.absent(),
            Value<String> surfaceState = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<bool> trashedWithSourceNote = const Value.absent(),
          }) =>
              AiSuggestionsCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            noteRevision: noteRevision,
            kind: kind,
            status: status,
            title: title,
            details: details,
            category: category,
            commandIntent: commandIntent,
            suggestedDestination: suggestedDestination,
            dueAt: dueAt,
            startAt: startAt,
            endAt: endAt,
            repeatPattern: repeatPattern,
            confidence: confidence,
            extractedText: extractedText,
            appliedEntityType: appliedEntityType,
            appliedEntityId: appliedEntityId,
            externalRef: externalRef,
            metadataJson: metadataJson,
            strength: strength,
            surfaceState: surfaceState,
            createdAt: createdAt,
            updatedAt: updatedAt,
            trashedAt: trashedAt,
            trashedWithSourceNote: trashedWithSourceNote,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sourceNoteId,
            required int noteRevision,
            required String kind,
            Value<String> status = const Value.absent(),
            required String title,
            Value<String?> details = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> commandIntent = const Value.absent(),
            Value<String?> suggestedDestination = const Value.absent(),
            Value<DateTime?> dueAt = const Value.absent(),
            Value<DateTime?> startAt = const Value.absent(),
            Value<DateTime?> endAt = const Value.absent(),
            Value<String?> repeatPattern = const Value.absent(),
            Value<double?> confidence = const Value.absent(),
            Value<String?> extractedText = const Value.absent(),
            Value<String?> appliedEntityType = const Value.absent(),
            Value<int?> appliedEntityId = const Value.absent(),
            Value<String?> externalRef = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<String> strength = const Value.absent(),
            Value<String> surfaceState = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<DateTime?> trashedAt = const Value.absent(),
            Value<bool> trashedWithSourceNote = const Value.absent(),
          }) =>
              AiSuggestionsCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            noteRevision: noteRevision,
            kind: kind,
            status: status,
            title: title,
            details: details,
            category: category,
            commandIntent: commandIntent,
            suggestedDestination: suggestedDestination,
            dueAt: dueAt,
            startAt: startAt,
            endAt: endAt,
            repeatPattern: repeatPattern,
            confidence: confidence,
            extractedText: extractedText,
            appliedEntityType: appliedEntityType,
            appliedEntityId: appliedEntityId,
            externalRef: externalRef,
            metadataJson: metadataJson,
            strength: strength,
            surfaceState: surfaceState,
            createdAt: createdAt,
            updatedAt: updatedAt,
            trashedAt: trashedAt,
            trashedWithSourceNote: trashedWithSourceNote,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$AiSuggestionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sourceNoteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (sourceNoteId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourceNoteId,
                    referencedTable:
                        $$AiSuggestionsTableReferences._sourceNoteIdTable(db),
                    referencedColumn: $$AiSuggestionsTableReferences
                        ._sourceNoteIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$AiSuggestionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiSuggestionsTable,
    AiSuggestionEntry,
    $$AiSuggestionsTableFilterComposer,
    $$AiSuggestionsTableOrderingComposer,
    $$AiSuggestionsTableAnnotationComposer,
    $$AiSuggestionsTableCreateCompanionBuilder,
    $$AiSuggestionsTableUpdateCompanionBuilder,
    (AiSuggestionEntry, $$AiSuggestionsTableReferences),
    AiSuggestionEntry,
    PrefetchHooks Function({bool sourceNoteId})>;
typedef $$LabelsTableCreateCompanionBuilder = LabelsCompanion Function({
  required String name,
  Value<int?> defaultColorIndex,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$LabelsTableUpdateCompanionBuilder = LabelsCompanion Function({
  Value<String> name,
  Value<int?> defaultColorIndex,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$LabelsTableFilterComposer
    extends Composer<_$AppDatabase, $LabelsTable> {
  $$LabelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get defaultColorIndex => $composableBuilder(
      column: $table.defaultColorIndex,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$LabelsTableOrderingComposer
    extends Composer<_$AppDatabase, $LabelsTable> {
  $$LabelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get defaultColorIndex => $composableBuilder(
      column: $table.defaultColorIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$LabelsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LabelsTable> {
  $$LabelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get defaultColorIndex => $composableBuilder(
      column: $table.defaultColorIndex, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$LabelsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LabelsTable,
    AppLabel,
    $$LabelsTableFilterComposer,
    $$LabelsTableOrderingComposer,
    $$LabelsTableAnnotationComposer,
    $$LabelsTableCreateCompanionBuilder,
    $$LabelsTableUpdateCompanionBuilder,
    (AppLabel, BaseReferences<_$AppDatabase, $LabelsTable, AppLabel>),
    AppLabel,
    PrefetchHooks Function()> {
  $$LabelsTableTableManager(_$AppDatabase db, $LabelsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LabelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LabelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LabelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> name = const Value.absent(),
            Value<int?> defaultColorIndex = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LabelsCompanion(
            name: name,
            defaultColorIndex: defaultColorIndex,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String name,
            Value<int?> defaultColorIndex = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LabelsCompanion.insert(
            name: name,
            defaultColorIndex: defaultColorIndex,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LabelsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LabelsTable,
    AppLabel,
    $$LabelsTableFilterComposer,
    $$LabelsTableOrderingComposer,
    $$LabelsTableAnnotationComposer,
    $$LabelsTableCreateCompanionBuilder,
    $$LabelsTableUpdateCompanionBuilder,
    (AppLabel, BaseReferences<_$AppDatabase, $LabelsTable, AppLabel>),
    AppLabel,
    PrefetchHooks Function()>;
typedef $$PinnedLabelsTableCreateCompanionBuilder = PinnedLabelsCompanion
    Function({
  required String label,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$PinnedLabelsTableUpdateCompanionBuilder = PinnedLabelsCompanion
    Function({
  Value<String> label,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$PinnedLabelsTableFilterComposer
    extends Composer<_$AppDatabase, $PinnedLabelsTable> {
  $$PinnedLabelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$PinnedLabelsTableOrderingComposer
    extends Composer<_$AppDatabase, $PinnedLabelsTable> {
  $$PinnedLabelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$PinnedLabelsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PinnedLabelsTable> {
  $$PinnedLabelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PinnedLabelsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PinnedLabelsTable,
    PinnedLabel,
    $$PinnedLabelsTableFilterComposer,
    $$PinnedLabelsTableOrderingComposer,
    $$PinnedLabelsTableAnnotationComposer,
    $$PinnedLabelsTableCreateCompanionBuilder,
    $$PinnedLabelsTableUpdateCompanionBuilder,
    (
      PinnedLabel,
      BaseReferences<_$AppDatabase, $PinnedLabelsTable, PinnedLabel>
    ),
    PinnedLabel,
    PrefetchHooks Function()> {
  $$PinnedLabelsTableTableManager(_$AppDatabase db, $PinnedLabelsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PinnedLabelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PinnedLabelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PinnedLabelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> label = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PinnedLabelsCompanion(
            label: label,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String label,
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PinnedLabelsCompanion.insert(
            label: label,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PinnedLabelsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PinnedLabelsTable,
    PinnedLabel,
    $$PinnedLabelsTableFilterComposer,
    $$PinnedLabelsTableOrderingComposer,
    $$PinnedLabelsTableAnnotationComposer,
    $$PinnedLabelsTableCreateCompanionBuilder,
    $$PinnedLabelsTableUpdateCompanionBuilder,
    (
      PinnedLabel,
      BaseReferences<_$AppDatabase, $PinnedLabelsTable, PinnedLabel>
    ),
    PinnedLabel,
    PrefetchHooks Function()>;
typedef $$AiChatConversationsTableCreateCompanionBuilder
    = AiChatConversationsCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
});
typedef $$AiChatConversationsTableUpdateCompanionBuilder
    = AiChatConversationsCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
});

final class $$AiChatConversationsTableReferences extends BaseReferences<
    _$AppDatabase, $AiChatConversationsTable, AiChatConversation> {
  $$AiChatConversationsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AiChatMessagesTable, List<AiChatMessage>>
      _aiChatMessagesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.aiChatMessages,
              aliasName: $_aliasNameGenerator(
                  db.aiChatConversations.id, db.aiChatMessages.conversationId));

  $$AiChatMessagesTableProcessedTableManager get aiChatMessagesRefs {
    final manager = $$AiChatMessagesTableTableManager($_db, $_db.aiChatMessages)
        .filter((f) => f.conversationId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_aiChatMessagesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$AiChatConversationsTableFilterComposer
    extends Composer<_$AppDatabase, $AiChatConversationsTable> {
  $$AiChatConversationsTableFilterComposer({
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

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> aiChatMessagesRefs(
      Expression<bool> Function($$AiChatMessagesTableFilterComposer f) f) {
    final $$AiChatMessagesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiChatMessages,
        getReferencedColumn: (t) => t.conversationId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiChatMessagesTableFilterComposer(
              $db: $db,
              $table: $db.aiChatMessages,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$AiChatConversationsTableOrderingComposer
    extends Composer<_$AppDatabase, $AiChatConversationsTable> {
  $$AiChatConversationsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$AiChatConversationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiChatConversationsTable> {
  $$AiChatConversationsTableAnnotationComposer({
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

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> aiChatMessagesRefs<T extends Object>(
      Expression<T> Function($$AiChatMessagesTableAnnotationComposer a) f) {
    final $$AiChatMessagesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.aiChatMessages,
        getReferencedColumn: (t) => t.conversationId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiChatMessagesTableAnnotationComposer(
              $db: $db,
              $table: $db.aiChatMessages,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$AiChatConversationsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiChatConversationsTable,
    AiChatConversation,
    $$AiChatConversationsTableFilterComposer,
    $$AiChatConversationsTableOrderingComposer,
    $$AiChatConversationsTableAnnotationComposer,
    $$AiChatConversationsTableCreateCompanionBuilder,
    $$AiChatConversationsTableUpdateCompanionBuilder,
    (AiChatConversation, $$AiChatConversationsTableReferences),
    AiChatConversation,
    PrefetchHooks Function({bool aiChatMessagesRefs})> {
  $$AiChatConversationsTableTableManager(
      _$AppDatabase db, $AiChatConversationsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiChatConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiChatConversationsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiChatConversationsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              AiChatConversationsCompanion(
            id: id,
            title: title,
            createdAt: createdAt,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              AiChatConversationsCompanion.insert(
            id: id,
            title: title,
            createdAt: createdAt,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$AiChatConversationsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({aiChatMessagesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (aiChatMessagesRefs) db.aiChatMessages
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (aiChatMessagesRefs)
                    await $_getPrefetchedData<AiChatConversation,
                            $AiChatConversationsTable, AiChatMessage>(
                        currentTable: table,
                        referencedTable: $$AiChatConversationsTableReferences
                            ._aiChatMessagesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$AiChatConversationsTableReferences(db, table, p0)
                                .aiChatMessagesRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.conversationId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$AiChatConversationsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiChatConversationsTable,
    AiChatConversation,
    $$AiChatConversationsTableFilterComposer,
    $$AiChatConversationsTableOrderingComposer,
    $$AiChatConversationsTableAnnotationComposer,
    $$AiChatConversationsTableCreateCompanionBuilder,
    $$AiChatConversationsTableUpdateCompanionBuilder,
    (AiChatConversation, $$AiChatConversationsTableReferences),
    AiChatConversation,
    PrefetchHooks Function({bool aiChatMessagesRefs})>;
typedef $$AiChatMessagesTableCreateCompanionBuilder = AiChatMessagesCompanion
    Function({
  Value<int> id,
  required int conversationId,
  required String role,
  required String content,
  Value<String?> attachmentPath,
  Value<String?> thinking,
  Value<String> status,
  Value<String?> error,
  Value<DateTime> createdAt,
});
typedef $$AiChatMessagesTableUpdateCompanionBuilder = AiChatMessagesCompanion
    Function({
  Value<int> id,
  Value<int> conversationId,
  Value<String> role,
  Value<String> content,
  Value<String?> attachmentPath,
  Value<String?> thinking,
  Value<String> status,
  Value<String?> error,
  Value<DateTime> createdAt,
});

final class $$AiChatMessagesTableReferences
    extends BaseReferences<_$AppDatabase, $AiChatMessagesTable, AiChatMessage> {
  $$AiChatMessagesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $AiChatConversationsTable _conversationIdTable(_$AppDatabase db) =>
      db.aiChatConversations.createAlias($_aliasNameGenerator(
          db.aiChatMessages.conversationId, db.aiChatConversations.id));

  $$AiChatConversationsTableProcessedTableManager get conversationId {
    final $_column = $_itemColumn<int>('conversation_id')!;

    final manager =
        $$AiChatConversationsTableTableManager($_db, $_db.aiChatConversations)
            .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_conversationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$AiChatMessagesTableFilterComposer
    extends Composer<_$AppDatabase, $AiChatMessagesTable> {
  $$AiChatMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get attachmentPath => $composableBuilder(
      column: $table.attachmentPath,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get thinking => $composableBuilder(
      column: $table.thinking, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$AiChatConversationsTableFilterComposer get conversationId {
    final $$AiChatConversationsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.conversationId,
        referencedTable: $db.aiChatConversations,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AiChatConversationsTableFilterComposer(
              $db: $db,
              $table: $db.aiChatConversations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AiChatMessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $AiChatMessagesTable> {
  $$AiChatMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get attachmentPath => $composableBuilder(
      column: $table.attachmentPath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get thinking => $composableBuilder(
      column: $table.thinking, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$AiChatConversationsTableOrderingComposer get conversationId {
    final $$AiChatConversationsTableOrderingComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.conversationId,
            referencedTable: $db.aiChatConversations,
            getReferencedColumn: (t) => t.id,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$AiChatConversationsTableOrderingComposer(
                  $db: $db,
                  $table: $db.aiChatConversations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }
}

class $$AiChatMessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiChatMessagesTable> {
  $$AiChatMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get attachmentPath => $composableBuilder(
      column: $table.attachmentPath, builder: (column) => column);

  GeneratedColumn<String> get thinking =>
      $composableBuilder(column: $table.thinking, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$AiChatConversationsTableAnnotationComposer get conversationId {
    final $$AiChatConversationsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.conversationId,
            referencedTable: $db.aiChatConversations,
            getReferencedColumn: (t) => t.id,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$AiChatConversationsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.aiChatConversations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }
}

class $$AiChatMessagesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiChatMessagesTable,
    AiChatMessage,
    $$AiChatMessagesTableFilterComposer,
    $$AiChatMessagesTableOrderingComposer,
    $$AiChatMessagesTableAnnotationComposer,
    $$AiChatMessagesTableCreateCompanionBuilder,
    $$AiChatMessagesTableUpdateCompanionBuilder,
    (AiChatMessage, $$AiChatMessagesTableReferences),
    AiChatMessage,
    PrefetchHooks Function({bool conversationId})> {
  $$AiChatMessagesTableTableManager(
      _$AppDatabase db, $AiChatMessagesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiChatMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiChatMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiChatMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> conversationId = const Value.absent(),
            Value<String> role = const Value.absent(),
            Value<String> content = const Value.absent(),
            Value<String?> attachmentPath = const Value.absent(),
            Value<String?> thinking = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> error = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              AiChatMessagesCompanion(
            id: id,
            conversationId: conversationId,
            role: role,
            content: content,
            attachmentPath: attachmentPath,
            thinking: thinking,
            status: status,
            error: error,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int conversationId,
            required String role,
            required String content,
            Value<String?> attachmentPath = const Value.absent(),
            Value<String?> thinking = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> error = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              AiChatMessagesCompanion.insert(
            id: id,
            conversationId: conversationId,
            role: role,
            content: content,
            attachmentPath: attachmentPath,
            thinking: thinking,
            status: status,
            error: error,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$AiChatMessagesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({conversationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (conversationId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.conversationId,
                    referencedTable: $$AiChatMessagesTableReferences
                        ._conversationIdTable(db),
                    referencedColumn: $$AiChatMessagesTableReferences
                        ._conversationIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$AiChatMessagesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiChatMessagesTable,
    AiChatMessage,
    $$AiChatMessagesTableFilterComposer,
    $$AiChatMessagesTableOrderingComposer,
    $$AiChatMessagesTableAnnotationComposer,
    $$AiChatMessagesTableCreateCompanionBuilder,
    $$AiChatMessagesTableUpdateCompanionBuilder,
    (AiChatMessage, $$AiChatMessagesTableReferences),
    AiChatMessage,
    PrefetchHooks Function({bool conversationId})>;
typedef $$AiModelLibraryTableCreateCompanionBuilder = AiModelLibraryCompanion
    Function({
  required String modelId,
  required String displayName,
  required String modelFileName,
  required String quantization,
  required String runtimeCompatibilityVersion,
  required String installSource,
  Value<String?> bundledAssetPath,
  required String artifactManifestJson,
  Value<String?> checksum,
  required int expectedSizeBytes,
  Value<String> installState,
  Value<bool> isActive,
  Value<bool> isUserPreferred,
  Value<bool> isPreinstalled,
  Value<String?> installedPath,
  Value<int?> downloadedBytes,
  Value<int?> downloadTotalBytes,
  Value<int?> downloadTaskId,
  Value<String?> downloadStagingPath,
  Value<String?> downloadStatusDetail,
  Value<int> downloadRetryCount,
  Value<DateTime?> installedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$AiModelLibraryTableUpdateCompanionBuilder = AiModelLibraryCompanion
    Function({
  Value<String> modelId,
  Value<String> displayName,
  Value<String> modelFileName,
  Value<String> quantization,
  Value<String> runtimeCompatibilityVersion,
  Value<String> installSource,
  Value<String?> bundledAssetPath,
  Value<String> artifactManifestJson,
  Value<String?> checksum,
  Value<int> expectedSizeBytes,
  Value<String> installState,
  Value<bool> isActive,
  Value<bool> isUserPreferred,
  Value<bool> isPreinstalled,
  Value<String?> installedPath,
  Value<int?> downloadedBytes,
  Value<int?> downloadTotalBytes,
  Value<int?> downloadTaskId,
  Value<String?> downloadStagingPath,
  Value<String?> downloadStatusDetail,
  Value<int> downloadRetryCount,
  Value<DateTime?> installedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$AiModelLibraryTableFilterComposer
    extends Composer<_$AppDatabase, $AiModelLibraryTable> {
  $$AiModelLibraryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modelFileName => $composableBuilder(
      column: $table.modelFileName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get quantization => $composableBuilder(
      column: $table.quantization, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get runtimeCompatibilityVersion => $composableBuilder(
      column: $table.runtimeCompatibilityVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get installSource => $composableBuilder(
      column: $table.installSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bundledAssetPath => $composableBuilder(
      column: $table.bundledAssetPath,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get artifactManifestJson => $composableBuilder(
      column: $table.artifactManifestJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get checksum => $composableBuilder(
      column: $table.checksum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get expectedSizeBytes => $composableBuilder(
      column: $table.expectedSizeBytes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get installState => $composableBuilder(
      column: $table.installState, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isUserPreferred => $composableBuilder(
      column: $table.isUserPreferred,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isPreinstalled => $composableBuilder(
      column: $table.isPreinstalled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get installedPath => $composableBuilder(
      column: $table.installedPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get downloadedBytes => $composableBuilder(
      column: $table.downloadedBytes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get downloadTotalBytes => $composableBuilder(
      column: $table.downloadTotalBytes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get downloadTaskId => $composableBuilder(
      column: $table.downloadTaskId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get downloadStagingPath => $composableBuilder(
      column: $table.downloadStagingPath,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get downloadStatusDetail => $composableBuilder(
      column: $table.downloadStatusDetail,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get downloadRetryCount => $composableBuilder(
      column: $table.downloadRetryCount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$AiModelLibraryTableOrderingComposer
    extends Composer<_$AppDatabase, $AiModelLibraryTable> {
  $$AiModelLibraryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modelFileName => $composableBuilder(
      column: $table.modelFileName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get quantization => $composableBuilder(
      column: $table.quantization,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get runtimeCompatibilityVersion => $composableBuilder(
      column: $table.runtimeCompatibilityVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get installSource => $composableBuilder(
      column: $table.installSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bundledAssetPath => $composableBuilder(
      column: $table.bundledAssetPath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get artifactManifestJson => $composableBuilder(
      column: $table.artifactManifestJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get checksum => $composableBuilder(
      column: $table.checksum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get expectedSizeBytes => $composableBuilder(
      column: $table.expectedSizeBytes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get installState => $composableBuilder(
      column: $table.installState,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isUserPreferred => $composableBuilder(
      column: $table.isUserPreferred,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isPreinstalled => $composableBuilder(
      column: $table.isPreinstalled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get installedPath => $composableBuilder(
      column: $table.installedPath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get downloadedBytes => $composableBuilder(
      column: $table.downloadedBytes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get downloadTotalBytes => $composableBuilder(
      column: $table.downloadTotalBytes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get downloadTaskId => $composableBuilder(
      column: $table.downloadTaskId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get downloadStagingPath => $composableBuilder(
      column: $table.downloadStagingPath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get downloadStatusDetail => $composableBuilder(
      column: $table.downloadStatusDetail,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get downloadRetryCount => $composableBuilder(
      column: $table.downloadRetryCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$AiModelLibraryTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiModelLibraryTable> {
  $$AiModelLibraryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => column);

  GeneratedColumn<String> get modelFileName => $composableBuilder(
      column: $table.modelFileName, builder: (column) => column);

  GeneratedColumn<String> get quantization => $composableBuilder(
      column: $table.quantization, builder: (column) => column);

  GeneratedColumn<String> get runtimeCompatibilityVersion => $composableBuilder(
      column: $table.runtimeCompatibilityVersion, builder: (column) => column);

  GeneratedColumn<String> get installSource => $composableBuilder(
      column: $table.installSource, builder: (column) => column);

  GeneratedColumn<String> get bundledAssetPath => $composableBuilder(
      column: $table.bundledAssetPath, builder: (column) => column);

  GeneratedColumn<String> get artifactManifestJson => $composableBuilder(
      column: $table.artifactManifestJson, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<int> get expectedSizeBytes => $composableBuilder(
      column: $table.expectedSizeBytes, builder: (column) => column);

  GeneratedColumn<String> get installState => $composableBuilder(
      column: $table.installState, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<bool> get isUserPreferred => $composableBuilder(
      column: $table.isUserPreferred, builder: (column) => column);

  GeneratedColumn<bool> get isPreinstalled => $composableBuilder(
      column: $table.isPreinstalled, builder: (column) => column);

  GeneratedColumn<String> get installedPath => $composableBuilder(
      column: $table.installedPath, builder: (column) => column);

  GeneratedColumn<int> get downloadedBytes => $composableBuilder(
      column: $table.downloadedBytes, builder: (column) => column);

  GeneratedColumn<int> get downloadTotalBytes => $composableBuilder(
      column: $table.downloadTotalBytes, builder: (column) => column);

  GeneratedColumn<int> get downloadTaskId => $composableBuilder(
      column: $table.downloadTaskId, builder: (column) => column);

  GeneratedColumn<String> get downloadStagingPath => $composableBuilder(
      column: $table.downloadStagingPath, builder: (column) => column);

  GeneratedColumn<String> get downloadStatusDetail => $composableBuilder(
      column: $table.downloadStatusDetail, builder: (column) => column);

  GeneratedColumn<int> get downloadRetryCount => $composableBuilder(
      column: $table.downloadRetryCount, builder: (column) => column);

  GeneratedColumn<DateTime> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AiModelLibraryTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiModelLibraryTable,
    AiManagedModel,
    $$AiModelLibraryTableFilterComposer,
    $$AiModelLibraryTableOrderingComposer,
    $$AiModelLibraryTableAnnotationComposer,
    $$AiModelLibraryTableCreateCompanionBuilder,
    $$AiModelLibraryTableUpdateCompanionBuilder,
    (
      AiManagedModel,
      BaseReferences<_$AppDatabase, $AiModelLibraryTable, AiManagedModel>
    ),
    AiManagedModel,
    PrefetchHooks Function()> {
  $$AiModelLibraryTableTableManager(
      _$AppDatabase db, $AiModelLibraryTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiModelLibraryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiModelLibraryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiModelLibraryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> modelId = const Value.absent(),
            Value<String> displayName = const Value.absent(),
            Value<String> modelFileName = const Value.absent(),
            Value<String> quantization = const Value.absent(),
            Value<String> runtimeCompatibilityVersion = const Value.absent(),
            Value<String> installSource = const Value.absent(),
            Value<String?> bundledAssetPath = const Value.absent(),
            Value<String> artifactManifestJson = const Value.absent(),
            Value<String?> checksum = const Value.absent(),
            Value<int> expectedSizeBytes = const Value.absent(),
            Value<String> installState = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<bool> isUserPreferred = const Value.absent(),
            Value<bool> isPreinstalled = const Value.absent(),
            Value<String?> installedPath = const Value.absent(),
            Value<int?> downloadedBytes = const Value.absent(),
            Value<int?> downloadTotalBytes = const Value.absent(),
            Value<int?> downloadTaskId = const Value.absent(),
            Value<String?> downloadStagingPath = const Value.absent(),
            Value<String?> downloadStatusDetail = const Value.absent(),
            Value<int> downloadRetryCount = const Value.absent(),
            Value<DateTime?> installedAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AiModelLibraryCompanion(
            modelId: modelId,
            displayName: displayName,
            modelFileName: modelFileName,
            quantization: quantization,
            runtimeCompatibilityVersion: runtimeCompatibilityVersion,
            installSource: installSource,
            bundledAssetPath: bundledAssetPath,
            artifactManifestJson: artifactManifestJson,
            checksum: checksum,
            expectedSizeBytes: expectedSizeBytes,
            installState: installState,
            isActive: isActive,
            isUserPreferred: isUserPreferred,
            isPreinstalled: isPreinstalled,
            installedPath: installedPath,
            downloadedBytes: downloadedBytes,
            downloadTotalBytes: downloadTotalBytes,
            downloadTaskId: downloadTaskId,
            downloadStagingPath: downloadStagingPath,
            downloadStatusDetail: downloadStatusDetail,
            downloadRetryCount: downloadRetryCount,
            installedAt: installedAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String modelId,
            required String displayName,
            required String modelFileName,
            required String quantization,
            required String runtimeCompatibilityVersion,
            required String installSource,
            Value<String?> bundledAssetPath = const Value.absent(),
            required String artifactManifestJson,
            Value<String?> checksum = const Value.absent(),
            required int expectedSizeBytes,
            Value<String> installState = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<bool> isUserPreferred = const Value.absent(),
            Value<bool> isPreinstalled = const Value.absent(),
            Value<String?> installedPath = const Value.absent(),
            Value<int?> downloadedBytes = const Value.absent(),
            Value<int?> downloadTotalBytes = const Value.absent(),
            Value<int?> downloadTaskId = const Value.absent(),
            Value<String?> downloadStagingPath = const Value.absent(),
            Value<String?> downloadStatusDetail = const Value.absent(),
            Value<int> downloadRetryCount = const Value.absent(),
            Value<DateTime?> installedAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AiModelLibraryCompanion.insert(
            modelId: modelId,
            displayName: displayName,
            modelFileName: modelFileName,
            quantization: quantization,
            runtimeCompatibilityVersion: runtimeCompatibilityVersion,
            installSource: installSource,
            bundledAssetPath: bundledAssetPath,
            artifactManifestJson: artifactManifestJson,
            checksum: checksum,
            expectedSizeBytes: expectedSizeBytes,
            installState: installState,
            isActive: isActive,
            isUserPreferred: isUserPreferred,
            isPreinstalled: isPreinstalled,
            installedPath: installedPath,
            downloadedBytes: downloadedBytes,
            downloadTotalBytes: downloadTotalBytes,
            downloadTaskId: downloadTaskId,
            downloadStagingPath: downloadStagingPath,
            downloadStatusDetail: downloadStatusDetail,
            downloadRetryCount: downloadRetryCount,
            installedAt: installedAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AiModelLibraryTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiModelLibraryTable,
    AiManagedModel,
    $$AiModelLibraryTableFilterComposer,
    $$AiModelLibraryTableOrderingComposer,
    $$AiModelLibraryTableAnnotationComposer,
    $$AiModelLibraryTableCreateCompanionBuilder,
    $$AiModelLibraryTableUpdateCompanionBuilder,
    (
      AiManagedModel,
      BaseReferences<_$AppDatabase, $AiModelLibraryTable, AiManagedModel>
    ),
    AiManagedModel,
    PrefetchHooks Function()>;
typedef $$AiRuntimeProfilesTableCreateCompanionBuilder
    = AiRuntimeProfilesCompanion Function({
  Value<int> id,
  required String deviceKey,
  required String modelId,
  required String appRuntimeVersion,
  required String osVersion,
  required String backendType,
  Value<String?> runtimeExecutor,
  Value<String?> runtimeProfile,
  Value<String?> requestedRuntimeExecutor,
  Value<String?> actualRuntimeExecutor,
  Value<bool> available,
  Value<bool> compatible,
  Value<bool> successful,
  Value<int> loadMs,
  Value<int> promptMs,
  Value<int> firstTokenMs,
  Value<double> decodeMsPerToken,
  Value<int> realisticCaseMs,
  Value<double> memoryMb,
  Value<double> stabilityPenalty,
  Value<double> thermalPenalty,
  Value<double> score,
  Value<String?> failureReason,
  Value<DateTime> lastBenchAt,
});
typedef $$AiRuntimeProfilesTableUpdateCompanionBuilder
    = AiRuntimeProfilesCompanion Function({
  Value<int> id,
  Value<String> deviceKey,
  Value<String> modelId,
  Value<String> appRuntimeVersion,
  Value<String> osVersion,
  Value<String> backendType,
  Value<String?> runtimeExecutor,
  Value<String?> runtimeProfile,
  Value<String?> requestedRuntimeExecutor,
  Value<String?> actualRuntimeExecutor,
  Value<bool> available,
  Value<bool> compatible,
  Value<bool> successful,
  Value<int> loadMs,
  Value<int> promptMs,
  Value<int> firstTokenMs,
  Value<double> decodeMsPerToken,
  Value<int> realisticCaseMs,
  Value<double> memoryMb,
  Value<double> stabilityPenalty,
  Value<double> thermalPenalty,
  Value<double> score,
  Value<String?> failureReason,
  Value<DateTime> lastBenchAt,
});

class $$AiRuntimeProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $AiRuntimeProfilesTable> {
  $$AiRuntimeProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appRuntimeVersion => $composableBuilder(
      column: $table.appRuntimeVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get osVersion => $composableBuilder(
      column: $table.osVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get runtimeExecutor => $composableBuilder(
      column: $table.runtimeExecutor,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get runtimeProfile => $composableBuilder(
      column: $table.runtimeProfile,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get requestedRuntimeExecutor => $composableBuilder(
      column: $table.requestedRuntimeExecutor,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get actualRuntimeExecutor => $composableBuilder(
      column: $table.actualRuntimeExecutor,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get available => $composableBuilder(
      column: $table.available, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get compatible => $composableBuilder(
      column: $table.compatible, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get successful => $composableBuilder(
      column: $table.successful, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get loadMs => $composableBuilder(
      column: $table.loadMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get promptMs => $composableBuilder(
      column: $table.promptMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get firstTokenMs => $composableBuilder(
      column: $table.firstTokenMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get decodeMsPerToken => $composableBuilder(
      column: $table.decodeMsPerToken,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get realisticCaseMs => $composableBuilder(
      column: $table.realisticCaseMs,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get memoryMb => $composableBuilder(
      column: $table.memoryMb, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get stabilityPenalty => $composableBuilder(
      column: $table.stabilityPenalty,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get thermalPenalty => $composableBuilder(
      column: $table.thermalPenalty,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get score => $composableBuilder(
      column: $table.score, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get failureReason => $composableBuilder(
      column: $table.failureReason, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => ColumnFilters(column));
}

class $$AiRuntimeProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $AiRuntimeProfilesTable> {
  $$AiRuntimeProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appRuntimeVersion => $composableBuilder(
      column: $table.appRuntimeVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get osVersion => $composableBuilder(
      column: $table.osVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get runtimeExecutor => $composableBuilder(
      column: $table.runtimeExecutor,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get runtimeProfile => $composableBuilder(
      column: $table.runtimeProfile,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get requestedRuntimeExecutor => $composableBuilder(
      column: $table.requestedRuntimeExecutor,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get actualRuntimeExecutor => $composableBuilder(
      column: $table.actualRuntimeExecutor,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get available => $composableBuilder(
      column: $table.available, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get compatible => $composableBuilder(
      column: $table.compatible, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get successful => $composableBuilder(
      column: $table.successful, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get loadMs => $composableBuilder(
      column: $table.loadMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get promptMs => $composableBuilder(
      column: $table.promptMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get firstTokenMs => $composableBuilder(
      column: $table.firstTokenMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get decodeMsPerToken => $composableBuilder(
      column: $table.decodeMsPerToken,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get realisticCaseMs => $composableBuilder(
      column: $table.realisticCaseMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get memoryMb => $composableBuilder(
      column: $table.memoryMb, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get stabilityPenalty => $composableBuilder(
      column: $table.stabilityPenalty,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get thermalPenalty => $composableBuilder(
      column: $table.thermalPenalty,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get score => $composableBuilder(
      column: $table.score, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get failureReason => $composableBuilder(
      column: $table.failureReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => ColumnOrderings(column));
}

class $$AiRuntimeProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiRuntimeProfilesTable> {
  $$AiRuntimeProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceKey =>
      $composableBuilder(column: $table.deviceKey, builder: (column) => column);

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get appRuntimeVersion => $composableBuilder(
      column: $table.appRuntimeVersion, builder: (column) => column);

  GeneratedColumn<String> get osVersion =>
      $composableBuilder(column: $table.osVersion, builder: (column) => column);

  GeneratedColumn<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => column);

  GeneratedColumn<String> get runtimeExecutor => $composableBuilder(
      column: $table.runtimeExecutor, builder: (column) => column);

  GeneratedColumn<String> get runtimeProfile => $composableBuilder(
      column: $table.runtimeProfile, builder: (column) => column);

  GeneratedColumn<String> get requestedRuntimeExecutor => $composableBuilder(
      column: $table.requestedRuntimeExecutor, builder: (column) => column);

  GeneratedColumn<String> get actualRuntimeExecutor => $composableBuilder(
      column: $table.actualRuntimeExecutor, builder: (column) => column);

  GeneratedColumn<bool> get available =>
      $composableBuilder(column: $table.available, builder: (column) => column);

  GeneratedColumn<bool> get compatible => $composableBuilder(
      column: $table.compatible, builder: (column) => column);

  GeneratedColumn<bool> get successful => $composableBuilder(
      column: $table.successful, builder: (column) => column);

  GeneratedColumn<int> get loadMs =>
      $composableBuilder(column: $table.loadMs, builder: (column) => column);

  GeneratedColumn<int> get promptMs =>
      $composableBuilder(column: $table.promptMs, builder: (column) => column);

  GeneratedColumn<int> get firstTokenMs => $composableBuilder(
      column: $table.firstTokenMs, builder: (column) => column);

  GeneratedColumn<double> get decodeMsPerToken => $composableBuilder(
      column: $table.decodeMsPerToken, builder: (column) => column);

  GeneratedColumn<int> get realisticCaseMs => $composableBuilder(
      column: $table.realisticCaseMs, builder: (column) => column);

  GeneratedColumn<double> get memoryMb =>
      $composableBuilder(column: $table.memoryMb, builder: (column) => column);

  GeneratedColumn<double> get stabilityPenalty => $composableBuilder(
      column: $table.stabilityPenalty, builder: (column) => column);

  GeneratedColumn<double> get thermalPenalty => $composableBuilder(
      column: $table.thermalPenalty, builder: (column) => column);

  GeneratedColumn<double> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<String> get failureReason => $composableBuilder(
      column: $table.failureReason, builder: (column) => column);

  GeneratedColumn<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => column);
}

class $$AiRuntimeProfilesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiRuntimeProfilesTable,
    AiRuntimeProfileRecord,
    $$AiRuntimeProfilesTableFilterComposer,
    $$AiRuntimeProfilesTableOrderingComposer,
    $$AiRuntimeProfilesTableAnnotationComposer,
    $$AiRuntimeProfilesTableCreateCompanionBuilder,
    $$AiRuntimeProfilesTableUpdateCompanionBuilder,
    (
      AiRuntimeProfileRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeProfilesTable,
          AiRuntimeProfileRecord>
    ),
    AiRuntimeProfileRecord,
    PrefetchHooks Function()> {
  $$AiRuntimeProfilesTableTableManager(
      _$AppDatabase db, $AiRuntimeProfilesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiRuntimeProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiRuntimeProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiRuntimeProfilesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> deviceKey = const Value.absent(),
            Value<String> modelId = const Value.absent(),
            Value<String> appRuntimeVersion = const Value.absent(),
            Value<String> osVersion = const Value.absent(),
            Value<String> backendType = const Value.absent(),
            Value<String?> runtimeExecutor = const Value.absent(),
            Value<String?> runtimeProfile = const Value.absent(),
            Value<String?> requestedRuntimeExecutor = const Value.absent(),
            Value<String?> actualRuntimeExecutor = const Value.absent(),
            Value<bool> available = const Value.absent(),
            Value<bool> compatible = const Value.absent(),
            Value<bool> successful = const Value.absent(),
            Value<int> loadMs = const Value.absent(),
            Value<int> promptMs = const Value.absent(),
            Value<int> firstTokenMs = const Value.absent(),
            Value<double> decodeMsPerToken = const Value.absent(),
            Value<int> realisticCaseMs = const Value.absent(),
            Value<double> memoryMb = const Value.absent(),
            Value<double> stabilityPenalty = const Value.absent(),
            Value<double> thermalPenalty = const Value.absent(),
            Value<double> score = const Value.absent(),
            Value<String?> failureReason = const Value.absent(),
            Value<DateTime> lastBenchAt = const Value.absent(),
          }) =>
              AiRuntimeProfilesCompanion(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            appRuntimeVersion: appRuntimeVersion,
            osVersion: osVersion,
            backendType: backendType,
            runtimeExecutor: runtimeExecutor,
            runtimeProfile: runtimeProfile,
            requestedRuntimeExecutor: requestedRuntimeExecutor,
            actualRuntimeExecutor: actualRuntimeExecutor,
            available: available,
            compatible: compatible,
            successful: successful,
            loadMs: loadMs,
            promptMs: promptMs,
            firstTokenMs: firstTokenMs,
            decodeMsPerToken: decodeMsPerToken,
            realisticCaseMs: realisticCaseMs,
            memoryMb: memoryMb,
            stabilityPenalty: stabilityPenalty,
            thermalPenalty: thermalPenalty,
            score: score,
            failureReason: failureReason,
            lastBenchAt: lastBenchAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String deviceKey,
            required String modelId,
            required String appRuntimeVersion,
            required String osVersion,
            required String backendType,
            Value<String?> runtimeExecutor = const Value.absent(),
            Value<String?> runtimeProfile = const Value.absent(),
            Value<String?> requestedRuntimeExecutor = const Value.absent(),
            Value<String?> actualRuntimeExecutor = const Value.absent(),
            Value<bool> available = const Value.absent(),
            Value<bool> compatible = const Value.absent(),
            Value<bool> successful = const Value.absent(),
            Value<int> loadMs = const Value.absent(),
            Value<int> promptMs = const Value.absent(),
            Value<int> firstTokenMs = const Value.absent(),
            Value<double> decodeMsPerToken = const Value.absent(),
            Value<int> realisticCaseMs = const Value.absent(),
            Value<double> memoryMb = const Value.absent(),
            Value<double> stabilityPenalty = const Value.absent(),
            Value<double> thermalPenalty = const Value.absent(),
            Value<double> score = const Value.absent(),
            Value<String?> failureReason = const Value.absent(),
            Value<DateTime> lastBenchAt = const Value.absent(),
          }) =>
              AiRuntimeProfilesCompanion.insert(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            appRuntimeVersion: appRuntimeVersion,
            osVersion: osVersion,
            backendType: backendType,
            runtimeExecutor: runtimeExecutor,
            runtimeProfile: runtimeProfile,
            requestedRuntimeExecutor: requestedRuntimeExecutor,
            actualRuntimeExecutor: actualRuntimeExecutor,
            available: available,
            compatible: compatible,
            successful: successful,
            loadMs: loadMs,
            promptMs: promptMs,
            firstTokenMs: firstTokenMs,
            decodeMsPerToken: decodeMsPerToken,
            realisticCaseMs: realisticCaseMs,
            memoryMb: memoryMb,
            stabilityPenalty: stabilityPenalty,
            thermalPenalty: thermalPenalty,
            score: score,
            failureReason: failureReason,
            lastBenchAt: lastBenchAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AiRuntimeProfilesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiRuntimeProfilesTable,
    AiRuntimeProfileRecord,
    $$AiRuntimeProfilesTableFilterComposer,
    $$AiRuntimeProfilesTableOrderingComposer,
    $$AiRuntimeProfilesTableAnnotationComposer,
    $$AiRuntimeProfilesTableCreateCompanionBuilder,
    $$AiRuntimeProfilesTableUpdateCompanionBuilder,
    (
      AiRuntimeProfileRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeProfilesTable,
          AiRuntimeProfileRecord>
    ),
    AiRuntimeProfileRecord,
    PrefetchHooks Function()>;
typedef $$AiRuntimeSelectionsTableCreateCompanionBuilder
    = AiRuntimeSelectionsCompanion Function({
  Value<int> id,
  required String deviceKey,
  required String modelId,
  required String selectedBackend,
  Value<String?> selectedRuntimeExecutor,
  required String rankedBackendsJson,
  required String selectionReason,
  Value<String> calibrationState,
  required String calibrationVersion,
  Value<String> performanceMode,
  Value<String?> manualOverrideBackend,
  Value<String?> lastFallbackReason,
  Value<DateTime?> lastBenchAt,
  Value<DateTime?> lastWarmAt,
  Value<DateTime> updatedAt,
});
typedef $$AiRuntimeSelectionsTableUpdateCompanionBuilder
    = AiRuntimeSelectionsCompanion Function({
  Value<int> id,
  Value<String> deviceKey,
  Value<String> modelId,
  Value<String> selectedBackend,
  Value<String?> selectedRuntimeExecutor,
  Value<String> rankedBackendsJson,
  Value<String> selectionReason,
  Value<String> calibrationState,
  Value<String> calibrationVersion,
  Value<String> performanceMode,
  Value<String?> manualOverrideBackend,
  Value<String?> lastFallbackReason,
  Value<DateTime?> lastBenchAt,
  Value<DateTime?> lastWarmAt,
  Value<DateTime> updatedAt,
});

class $$AiRuntimeSelectionsTableFilterComposer
    extends Composer<_$AppDatabase, $AiRuntimeSelectionsTable> {
  $$AiRuntimeSelectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get selectedBackend => $composableBuilder(
      column: $table.selectedBackend,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get selectedRuntimeExecutor => $composableBuilder(
      column: $table.selectedRuntimeExecutor,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rankedBackendsJson => $composableBuilder(
      column: $table.rankedBackendsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get selectionReason => $composableBuilder(
      column: $table.selectionReason,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get calibrationState => $composableBuilder(
      column: $table.calibrationState,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get calibrationVersion => $composableBuilder(
      column: $table.calibrationVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get performanceMode => $composableBuilder(
      column: $table.performanceMode,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manualOverrideBackend => $composableBuilder(
      column: $table.manualOverrideBackend,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastFallbackReason => $composableBuilder(
      column: $table.lastFallbackReason,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastWarmAt => $composableBuilder(
      column: $table.lastWarmAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$AiRuntimeSelectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $AiRuntimeSelectionsTable> {
  $$AiRuntimeSelectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get selectedBackend => $composableBuilder(
      column: $table.selectedBackend,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get selectedRuntimeExecutor => $composableBuilder(
      column: $table.selectedRuntimeExecutor,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rankedBackendsJson => $composableBuilder(
      column: $table.rankedBackendsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get selectionReason => $composableBuilder(
      column: $table.selectionReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get calibrationState => $composableBuilder(
      column: $table.calibrationState,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get calibrationVersion => $composableBuilder(
      column: $table.calibrationVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get performanceMode => $composableBuilder(
      column: $table.performanceMode,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manualOverrideBackend => $composableBuilder(
      column: $table.manualOverrideBackend,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastFallbackReason => $composableBuilder(
      column: $table.lastFallbackReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastWarmAt => $composableBuilder(
      column: $table.lastWarmAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$AiRuntimeSelectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiRuntimeSelectionsTable> {
  $$AiRuntimeSelectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceKey =>
      $composableBuilder(column: $table.deviceKey, builder: (column) => column);

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get selectedBackend => $composableBuilder(
      column: $table.selectedBackend, builder: (column) => column);

  GeneratedColumn<String> get selectedRuntimeExecutor => $composableBuilder(
      column: $table.selectedRuntimeExecutor, builder: (column) => column);

  GeneratedColumn<String> get rankedBackendsJson => $composableBuilder(
      column: $table.rankedBackendsJson, builder: (column) => column);

  GeneratedColumn<String> get selectionReason => $composableBuilder(
      column: $table.selectionReason, builder: (column) => column);

  GeneratedColumn<String> get calibrationState => $composableBuilder(
      column: $table.calibrationState, builder: (column) => column);

  GeneratedColumn<String> get calibrationVersion => $composableBuilder(
      column: $table.calibrationVersion, builder: (column) => column);

  GeneratedColumn<String> get performanceMode => $composableBuilder(
      column: $table.performanceMode, builder: (column) => column);

  GeneratedColumn<String> get manualOverrideBackend => $composableBuilder(
      column: $table.manualOverrideBackend, builder: (column) => column);

  GeneratedColumn<String> get lastFallbackReason => $composableBuilder(
      column: $table.lastFallbackReason, builder: (column) => column);

  GeneratedColumn<DateTime> get lastBenchAt => $composableBuilder(
      column: $table.lastBenchAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastWarmAt => $composableBuilder(
      column: $table.lastWarmAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AiRuntimeSelectionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiRuntimeSelectionsTable,
    AiRuntimeSelectionRecord,
    $$AiRuntimeSelectionsTableFilterComposer,
    $$AiRuntimeSelectionsTableOrderingComposer,
    $$AiRuntimeSelectionsTableAnnotationComposer,
    $$AiRuntimeSelectionsTableCreateCompanionBuilder,
    $$AiRuntimeSelectionsTableUpdateCompanionBuilder,
    (
      AiRuntimeSelectionRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeSelectionsTable,
          AiRuntimeSelectionRecord>
    ),
    AiRuntimeSelectionRecord,
    PrefetchHooks Function()> {
  $$AiRuntimeSelectionsTableTableManager(
      _$AppDatabase db, $AiRuntimeSelectionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiRuntimeSelectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiRuntimeSelectionsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiRuntimeSelectionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> deviceKey = const Value.absent(),
            Value<String> modelId = const Value.absent(),
            Value<String> selectedBackend = const Value.absent(),
            Value<String?> selectedRuntimeExecutor = const Value.absent(),
            Value<String> rankedBackendsJson = const Value.absent(),
            Value<String> selectionReason = const Value.absent(),
            Value<String> calibrationState = const Value.absent(),
            Value<String> calibrationVersion = const Value.absent(),
            Value<String> performanceMode = const Value.absent(),
            Value<String?> manualOverrideBackend = const Value.absent(),
            Value<String?> lastFallbackReason = const Value.absent(),
            Value<DateTime?> lastBenchAt = const Value.absent(),
            Value<DateTime?> lastWarmAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              AiRuntimeSelectionsCompanion(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            selectedBackend: selectedBackend,
            selectedRuntimeExecutor: selectedRuntimeExecutor,
            rankedBackendsJson: rankedBackendsJson,
            selectionReason: selectionReason,
            calibrationState: calibrationState,
            calibrationVersion: calibrationVersion,
            performanceMode: performanceMode,
            manualOverrideBackend: manualOverrideBackend,
            lastFallbackReason: lastFallbackReason,
            lastBenchAt: lastBenchAt,
            lastWarmAt: lastWarmAt,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String deviceKey,
            required String modelId,
            required String selectedBackend,
            Value<String?> selectedRuntimeExecutor = const Value.absent(),
            required String rankedBackendsJson,
            required String selectionReason,
            Value<String> calibrationState = const Value.absent(),
            required String calibrationVersion,
            Value<String> performanceMode = const Value.absent(),
            Value<String?> manualOverrideBackend = const Value.absent(),
            Value<String?> lastFallbackReason = const Value.absent(),
            Value<DateTime?> lastBenchAt = const Value.absent(),
            Value<DateTime?> lastWarmAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              AiRuntimeSelectionsCompanion.insert(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            selectedBackend: selectedBackend,
            selectedRuntimeExecutor: selectedRuntimeExecutor,
            rankedBackendsJson: rankedBackendsJson,
            selectionReason: selectionReason,
            calibrationState: calibrationState,
            calibrationVersion: calibrationVersion,
            performanceMode: performanceMode,
            manualOverrideBackend: manualOverrideBackend,
            lastFallbackReason: lastFallbackReason,
            lastBenchAt: lastBenchAt,
            lastWarmAt: lastWarmAt,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AiRuntimeSelectionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiRuntimeSelectionsTable,
    AiRuntimeSelectionRecord,
    $$AiRuntimeSelectionsTableFilterComposer,
    $$AiRuntimeSelectionsTableOrderingComposer,
    $$AiRuntimeSelectionsTableAnnotationComposer,
    $$AiRuntimeSelectionsTableCreateCompanionBuilder,
    $$AiRuntimeSelectionsTableUpdateCompanionBuilder,
    (
      AiRuntimeSelectionRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeSelectionsTable,
          AiRuntimeSelectionRecord>
    ),
    AiRuntimeSelectionRecord,
    PrefetchHooks Function()>;
typedef $$AiRuntimeEventsTableCreateCompanionBuilder = AiRuntimeEventsCompanion
    Function({
  Value<int> id,
  required String deviceKey,
  required String modelId,
  Value<String?> backendType,
  required String eventType,
  required String details,
  Value<String?> failureReason,
  Value<DateTime> createdAt,
});
typedef $$AiRuntimeEventsTableUpdateCompanionBuilder = AiRuntimeEventsCompanion
    Function({
  Value<int> id,
  Value<String> deviceKey,
  Value<String> modelId,
  Value<String?> backendType,
  Value<String> eventType,
  Value<String> details,
  Value<String?> failureReason,
  Value<DateTime> createdAt,
});

class $$AiRuntimeEventsTableFilterComposer
    extends Composer<_$AppDatabase, $AiRuntimeEventsTable> {
  $$AiRuntimeEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get eventType => $composableBuilder(
      column: $table.eventType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get failureReason => $composableBuilder(
      column: $table.failureReason, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$AiRuntimeEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $AiRuntimeEventsTable> {
  $$AiRuntimeEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceKey => $composableBuilder(
      column: $table.deviceKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modelId => $composableBuilder(
      column: $table.modelId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get eventType => $composableBuilder(
      column: $table.eventType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get details => $composableBuilder(
      column: $table.details, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get failureReason => $composableBuilder(
      column: $table.failureReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$AiRuntimeEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiRuntimeEventsTable> {
  $$AiRuntimeEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceKey =>
      $composableBuilder(column: $table.deviceKey, builder: (column) => column);

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get backendType => $composableBuilder(
      column: $table.backendType, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get details =>
      $composableBuilder(column: $table.details, builder: (column) => column);

  GeneratedColumn<String> get failureReason => $composableBuilder(
      column: $table.failureReason, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$AiRuntimeEventsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AiRuntimeEventsTable,
    AiRuntimeEventRecord,
    $$AiRuntimeEventsTableFilterComposer,
    $$AiRuntimeEventsTableOrderingComposer,
    $$AiRuntimeEventsTableAnnotationComposer,
    $$AiRuntimeEventsTableCreateCompanionBuilder,
    $$AiRuntimeEventsTableUpdateCompanionBuilder,
    (
      AiRuntimeEventRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeEventsTable, AiRuntimeEventRecord>
    ),
    AiRuntimeEventRecord,
    PrefetchHooks Function()> {
  $$AiRuntimeEventsTableTableManager(
      _$AppDatabase db, $AiRuntimeEventsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiRuntimeEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiRuntimeEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiRuntimeEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> deviceKey = const Value.absent(),
            Value<String> modelId = const Value.absent(),
            Value<String?> backendType = const Value.absent(),
            Value<String> eventType = const Value.absent(),
            Value<String> details = const Value.absent(),
            Value<String?> failureReason = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              AiRuntimeEventsCompanion(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            backendType: backendType,
            eventType: eventType,
            details: details,
            failureReason: failureReason,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String deviceKey,
            required String modelId,
            Value<String?> backendType = const Value.absent(),
            required String eventType,
            required String details,
            Value<String?> failureReason = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              AiRuntimeEventsCompanion.insert(
            id: id,
            deviceKey: deviceKey,
            modelId: modelId,
            backendType: backendType,
            eventType: eventType,
            details: details,
            failureReason: failureReason,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AiRuntimeEventsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AiRuntimeEventsTable,
    AiRuntimeEventRecord,
    $$AiRuntimeEventsTableFilterComposer,
    $$AiRuntimeEventsTableOrderingComposer,
    $$AiRuntimeEventsTableAnnotationComposer,
    $$AiRuntimeEventsTableCreateCompanionBuilder,
    $$AiRuntimeEventsTableUpdateCompanionBuilder,
    (
      AiRuntimeEventRecord,
      BaseReferences<_$AppDatabase, $AiRuntimeEventsTable, AiRuntimeEventRecord>
    ),
    AiRuntimeEventRecord,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$NoteAttachmentsTableTableManager get noteAttachments =>
      $$NoteAttachmentsTableTableManager(_db, _db.noteAttachments);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$RoutineItemsTableTableManager get routineItems =>
      $$RoutineItemsTableTableManager(_db, _db.routineItems);
  $$RoutineLogsTableTableManager get routineLogs =>
      $$RoutineLogsTableTableManager(_db, _db.routineLogs);
  $$EventSuggestionsTableTableManager get eventSuggestions =>
      $$EventSuggestionsTableTableManager(_db, _db.eventSuggestions);
  $$AiJobsTableTableManager get aiJobs =>
      $$AiJobsTableTableManager(_db, _db.aiJobs);
  $$AiSuggestionsTableTableManager get aiSuggestions =>
      $$AiSuggestionsTableTableManager(_db, _db.aiSuggestions);
  $$LabelsTableTableManager get labels =>
      $$LabelsTableTableManager(_db, _db.labels);
  $$PinnedLabelsTableTableManager get pinnedLabels =>
      $$PinnedLabelsTableTableManager(_db, _db.pinnedLabels);
  $$AiChatConversationsTableTableManager get aiChatConversations =>
      $$AiChatConversationsTableTableManager(_db, _db.aiChatConversations);
  $$AiChatMessagesTableTableManager get aiChatMessages =>
      $$AiChatMessagesTableTableManager(_db, _db.aiChatMessages);
  $$AiModelLibraryTableTableManager get aiModelLibrary =>
      $$AiModelLibraryTableTableManager(_db, _db.aiModelLibrary);
  $$AiRuntimeProfilesTableTableManager get aiRuntimeProfiles =>
      $$AiRuntimeProfilesTableTableManager(_db, _db.aiRuntimeProfiles);
  $$AiRuntimeSelectionsTableTableManager get aiRuntimeSelections =>
      $$AiRuntimeSelectionsTableTableManager(_db, _db.aiRuntimeSelections);
  $$AiRuntimeEventsTableTableManager get aiRuntimeEvents =>
      $$AiRuntimeEventsTableTableManager(_db, _db.aiRuntimeEvents);
}
