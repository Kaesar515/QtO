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
        isArchived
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
      required this.isArchived});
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
          bool? isArchived}) =>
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
          ..write('isArchived: $isArchived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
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
      isArchived);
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
          other.isArchived == this.isArchived);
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
      Value<bool>? isArchived}) {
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
          ..write('isArchived: $isArchived')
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
  @override
  List<GeneratedColumn> get $columns =>
      [id, sourceNoteId, title, details, dueAt, status, category, placement];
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
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category']),
      placement: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}placement'])!,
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
  final String status;
  final String? category;
  final String placement;
  const Task(
      {required this.id,
      this.sourceNoteId,
      required this.title,
      this.details,
      this.dueAt,
      required this.status,
      this.category,
      required this.placement});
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
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    map['placement'] = Variable<String>(placement);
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
      status: Value(status),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      placement: Value(placement),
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
      status: serializer.fromJson<String>(json['status']),
      category: serializer.fromJson<String?>(json['category']),
      placement: serializer.fromJson<String>(json['placement']),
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
      'status': serializer.toJson<String>(status),
      'category': serializer.toJson<String?>(category),
      'placement': serializer.toJson<String>(placement),
    };
  }

  Task copyWith(
          {int? id,
          Value<int?> sourceNoteId = const Value.absent(),
          String? title,
          Value<String?> details = const Value.absent(),
          Value<DateTime?> dueAt = const Value.absent(),
          String? status,
          Value<String?> category = const Value.absent(),
          String? placement}) =>
      Task(
        id: id ?? this.id,
        sourceNoteId:
            sourceNoteId.present ? sourceNoteId.value : this.sourceNoteId,
        title: title ?? this.title,
        details: details.present ? details.value : this.details,
        dueAt: dueAt.present ? dueAt.value : this.dueAt,
        status: status ?? this.status,
        category: category.present ? category.value : this.category,
        placement: placement ?? this.placement,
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
      status: data.status.present ? data.status.value : this.status,
      category: data.category.present ? data.category.value : this.category,
      placement: data.placement.present ? data.placement.value : this.placement,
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
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('placement: $placement')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, sourceNoteId, title, details, dueAt, status, category, placement);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.title == this.title &&
          other.details == this.details &&
          other.dueAt == this.dueAt &&
          other.status == this.status &&
          other.category == this.category &&
          other.placement == this.placement);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<int> id;
  final Value<int?> sourceNoteId;
  final Value<String> title;
  final Value<String?> details;
  final Value<DateTime?> dueAt;
  final Value<String> status;
  final Value<String?> category;
  final Value<String> placement;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.status = const Value.absent(),
    this.category = const Value.absent(),
    this.placement = const Value.absent(),
  });
  TasksCompanion.insert({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    required String title,
    this.details = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.status = const Value.absent(),
    this.category = const Value.absent(),
    this.placement = const Value.absent(),
  }) : title = Value(title);
  static Insertable<Task> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<String>? title,
    Expression<String>? details,
    Expression<DateTime>? dueAt,
    Expression<String>? status,
    Expression<String>? category,
    Expression<String>? placement,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (dueAt != null) 'due_at': dueAt,
      if (status != null) 'status': status,
      if (category != null) 'category': category,
      if (placement != null) 'placement': placement,
    });
  }

  TasksCompanion copyWith(
      {Value<int>? id,
      Value<int?>? sourceNoteId,
      Value<String>? title,
      Value<String?>? details,
      Value<DateTime?>? dueAt,
      Value<String>? status,
      Value<String?>? category,
      Value<String>? placement}) {
    return TasksCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      title: title ?? this.title,
      details: details ?? this.details,
      dueAt: dueAt ?? this.dueAt,
      status: status ?? this.status,
      category: category ?? this.category,
      placement: placement ?? this.placement,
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
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (placement.present) {
      map['placement'] = Variable<String>(placement.value);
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
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('placement: $placement')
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
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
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
  @override
  List<GeneratedColumn> get $columns =>
      [id, sourceNoteId, title, details, repeatPattern, createdAt, archived];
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
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('archived')) {
      context.handle(_archivedMeta,
          archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta));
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
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      archived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}archived'])!,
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
  final DateTime createdAt;
  final bool archived;
  const RoutineItem(
      {required this.id,
      this.sourceNoteId,
      required this.title,
      this.details,
      required this.repeatPattern,
      required this.createdAt,
      required this.archived});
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
    map['created_at'] = Variable<DateTime>(createdAt);
    map['archived'] = Variable<bool>(archived);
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
      createdAt: Value(createdAt),
      archived: Value(archived),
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
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      archived: serializer.fromJson<bool>(json['archived']),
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
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'archived': serializer.toJson<bool>(archived),
    };
  }

  RoutineItem copyWith(
          {int? id,
          Value<int?> sourceNoteId = const Value.absent(),
          String? title,
          Value<String?> details = const Value.absent(),
          String? repeatPattern,
          DateTime? createdAt,
          bool? archived}) =>
      RoutineItem(
        id: id ?? this.id,
        sourceNoteId:
            sourceNoteId.present ? sourceNoteId.value : this.sourceNoteId,
        title: title ?? this.title,
        details: details.present ? details.value : this.details,
        repeatPattern: repeatPattern ?? this.repeatPattern,
        createdAt: createdAt ?? this.createdAt,
        archived: archived ?? this.archived,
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
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      archived: data.archived.present ? data.archived.value : this.archived,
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
          ..write('createdAt: $createdAt, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, sourceNoteId, title, details, repeatPattern, createdAt, archived);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineItem &&
          other.id == this.id &&
          other.sourceNoteId == this.sourceNoteId &&
          other.title == this.title &&
          other.details == this.details &&
          other.repeatPattern == this.repeatPattern &&
          other.createdAt == this.createdAt &&
          other.archived == this.archived);
}

class RoutineItemsCompanion extends UpdateCompanion<RoutineItem> {
  final Value<int> id;
  final Value<int?> sourceNoteId;
  final Value<String> title;
  final Value<String?> details;
  final Value<String> repeatPattern;
  final Value<DateTime> createdAt;
  final Value<bool> archived;
  const RoutineItemsCompanion({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.archived = const Value.absent(),
  });
  RoutineItemsCompanion.insert({
    this.id = const Value.absent(),
    this.sourceNoteId = const Value.absent(),
    required String title,
    this.details = const Value.absent(),
    this.repeatPattern = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.archived = const Value.absent(),
  }) : title = Value(title);
  static Insertable<RoutineItem> custom({
    Expression<int>? id,
    Expression<int>? sourceNoteId,
    Expression<String>? title,
    Expression<String>? details,
    Expression<String>? repeatPattern,
    Expression<DateTime>? createdAt,
    Expression<bool>? archived,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceNoteId != null) 'source_note_id': sourceNoteId,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (repeatPattern != null) 'repeat_pattern': repeatPattern,
      if (createdAt != null) 'created_at': createdAt,
      if (archived != null) 'archived': archived,
    });
  }

  RoutineItemsCompanion copyWith(
      {Value<int>? id,
      Value<int?>? sourceNoteId,
      Value<String>? title,
      Value<String?>? details,
      Value<String>? repeatPattern,
      Value<DateTime>? createdAt,
      Value<bool>? archived}) {
    return RoutineItemsCompanion(
      id: id ?? this.id,
      sourceNoteId: sourceNoteId ?? this.sourceNoteId,
      title: title ?? this.title,
      details: details ?? this.details,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      createdAt: createdAt ?? this.createdAt,
      archived: archived ?? this.archived,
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
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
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
          ..write('createdAt: $createdAt, ')
          ..write('archived: $archived')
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
          ..write('errorStage: $errorStage, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('modelName: $modelName, ')
          ..write('promptVersion: $promptVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, noteId, noteRevision, status, startedAt,
      finishedAt, errorStage, errorMessage, modelName, promptVersion);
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
        updatedAt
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
      required this.updatedAt});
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
          DateTime? updatedAt}) =>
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
          ..write('updatedAt: $updatedAt')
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
        updatedAt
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
          other.updatedAt == this.updatedAt);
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
      Value<DateTime>? updatedAt}) {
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
          ..write('updatedAt: $updatedAt')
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
  late final $AiChatConversationsTable aiChatConversations =
      $AiChatConversationsTable(this);
  late final $AiChatMessagesTable aiChatMessages = $AiChatMessagesTable(this);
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
        aiChatConversations,
        aiChatMessages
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
  Value<String> status,
  Value<String?> category,
  Value<String> placement,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  Value<String> title,
  Value<String?> details,
  Value<DateTime?> dueAt,
  Value<String> status,
  Value<String?> category,
  Value<String> placement,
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

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get placement => $composableBuilder(
      column: $table.placement, builder: (column) => ColumnFilters(column));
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

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get placement => $composableBuilder(
      column: $table.placement, builder: (column) => ColumnOrderings(column));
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

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get placement =>
      $composableBuilder(column: $table.placement, builder: (column) => column);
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
            Value<String> status = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String> placement = const Value.absent(),
          }) =>
              TasksCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            dueAt: dueAt,
            status: status,
            category: category,
            placement: placement,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            required String title,
            Value<String?> details = const Value.absent(),
            Value<DateTime?> dueAt = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String> placement = const Value.absent(),
          }) =>
              TasksCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            dueAt: dueAt,
            status: status,
            category: category,
            placement: placement,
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
  Value<DateTime> createdAt,
  Value<bool> archived,
});
typedef $$RoutineItemsTableUpdateCompanionBuilder = RoutineItemsCompanion
    Function({
  Value<int> id,
  Value<int?> sourceNoteId,
  Value<String> title,
  Value<String?> details,
  Value<String> repeatPattern,
  Value<DateTime> createdAt,
  Value<bool> archived,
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

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnFilters(column));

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

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnOrderings(column));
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

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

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
            Value<DateTime> createdAt = const Value.absent(),
            Value<bool> archived = const Value.absent(),
          }) =>
              RoutineItemsCompanion(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            repeatPattern: repeatPattern,
            createdAt: createdAt,
            archived: archived,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int?> sourceNoteId = const Value.absent(),
            required String title,
            Value<String?> details = const Value.absent(),
            Value<String> repeatPattern = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<bool> archived = const Value.absent(),
          }) =>
              RoutineItemsCompanion.insert(
            id: id,
            sourceNoteId: sourceNoteId,
            title: title,
            details: details,
            repeatPattern: repeatPattern,
            createdAt: createdAt,
            archived: archived,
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
  $$AiChatConversationsTableTableManager get aiChatConversations =>
      $$AiChatConversationsTableTableManager(_db, _db.aiChatConversations);
  $$AiChatMessagesTableTableManager get aiChatMessages =>
      $$AiChatMessagesTableTableManager(_db, _db.aiChatMessages);
}
