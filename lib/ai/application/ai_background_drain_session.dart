import 'package:flutter/foundation.dart';

@immutable
class AiBackgroundDrainSession {
  const AiBackgroundDrainSession({
    required this.reason,
    required this.maxTotalNotes,
    required this.activeCountedInBudget,
    required this.remainingAdditionalStarts,
    required this.startedAt,
    required this.maxDuration,
    this.memoryPressureSeen = false,
    this.stopReason,
  });

  final String reason;
  final int maxTotalNotes;
  final bool activeCountedInBudget;
  final int remainingAdditionalStarts;
  final DateTime startedAt;
  final Duration maxDuration;
  final bool memoryPressureSeen;
  final String? stopReason;

  AiBackgroundDrainSession copyWith({
    String? reason,
    int? maxTotalNotes,
    bool? activeCountedInBudget,
    int? remainingAdditionalStarts,
    DateTime? startedAt,
    Duration? maxDuration,
    bool? memoryPressureSeen,
    Object? stopReason = _unsetStopReason,
  }) {
    return AiBackgroundDrainSession(
      reason: reason ?? this.reason,
      maxTotalNotes: maxTotalNotes ?? this.maxTotalNotes,
      activeCountedInBudget:
          activeCountedInBudget ?? this.activeCountedInBudget,
      remainingAdditionalStarts:
          remainingAdditionalStarts ?? this.remainingAdditionalStarts,
      startedAt: startedAt ?? this.startedAt,
      maxDuration: maxDuration ?? this.maxDuration,
      memoryPressureSeen: memoryPressureSeen ?? this.memoryPressureSeen,
      stopReason:
          identical(stopReason, _unsetStopReason) ? this.stopReason : stopReason as String?,
    );
  }
}

const Object _unsetStopReason = Object();
