import 'dart:math' as math;

import 'exercise.dart';

/// Represents a single set inside an active workout session, clearly separating
/// planned/target values from recorded/completed values.
class ActiveSetEntry {
  const ActiveSetEntry({
    required this.id,
    this.plannedWeightKg,
    this.plannedReps,
    this.recordedWeightKg,
    this.recordedReps,
    this.isCompleted = false,
    this.completedAtUtc,
    this.rir,
    this.setType,
    this.techniqueOk,
    this.painReported,
  });

  final String id;
  final double? plannedWeightKg;
  final int? plannedReps;
  final double? recordedWeightKg;
  final int? recordedReps;
  final bool isCompleted;
  final DateTime? completedAtUtc;
  final int? rir;
  final String? setType;
  final bool? techniqueOk;
  final bool? painReported;

  bool get hasRecordedData => recordedWeightKg != null || recordedReps != null;

  bool get hasValidRecordedData =>
      recordedWeightKg != null &&
      recordedWeightKg! > 0 &&
      recordedWeightKg! <= 1000 &&
      recordedReps != null &&
      recordedReps! >= 1 &&
      recordedReps! <= 30;

  double get completedVolumeKg => (isCompleted && hasValidRecordedData)
      ? recordedWeightKg! * recordedReps!
      : 0.0;

  double get enteredVolumeKg =>
      hasValidRecordedData ? recordedWeightKg! * recordedReps! : 0.0;

  ActiveSetEntry copyWith({
    String? id,
    double? plannedWeightKg,
    bool clearPlannedWeight = false,
    int? plannedReps,
    bool clearPlannedReps = false,
    double? recordedWeightKg,
    bool clearRecordedWeight = false,
    int? recordedReps,
    bool clearRecordedReps = false,
    bool? isCompleted,
    DateTime? completedAtUtc,
    bool clearCompletedAt = false,
  }) {
    return ActiveSetEntry(
      id: id ?? this.id,
      rir: rir,
      setType: setType,
      techniqueOk: techniqueOk,
      painReported: painReported,
      plannedWeightKg: clearPlannedWeight
          ? null
          : (plannedWeightKg ?? this.plannedWeightKg),
      plannedReps: clearPlannedReps ? null : (plannedReps ?? this.plannedReps),
      recordedWeightKg: clearRecordedWeight
          ? null
          : (recordedWeightKg ?? this.recordedWeightKg),
      recordedReps: clearRecordedReps
          ? null
          : (recordedReps ?? this.recordedReps),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtUtc: clearCompletedAt
          ? null
          : (completedAtUtc ?? this.completedAtUtc),
    );
  }

  factory ActiveSetEntry.fromJson(Map<String, dynamic> json) {
    return ActiveSetEntry(
      id: (json['id'] as String?) ?? '',
      rir: json['rir'] as int?,
      setType: json['set_type'] as String?,
      techniqueOk: json['technique_ok'] as bool?,
      painReported: json['pain_reported'] as bool?,
      plannedWeightKg: (json['planned_weight_kg'] as num?)?.toDouble(),
      plannedReps: (json['planned_reps'] as num?)?.toInt(),
      recordedWeightKg: (json['recorded_weight_kg'] as num?)?.toDouble(),
      recordedReps: (json['recorded_reps'] as num?)?.toInt(),
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedAtUtc: DateTime.tryParse(
        (json['completed_at_utc'] as String?) ?? '',
      )?.toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      if (rir != null) 'rir': rir,
      if (setType != null) 'set_type': setType,
      if (techniqueOk != null) 'technique_ok': techniqueOk,
      if (painReported != null) 'pain_reported': painReported,
      if (plannedWeightKg != null) 'planned_weight_kg': plannedWeightKg,
      if (plannedReps != null) 'planned_reps': plannedReps,
      if (recordedWeightKg != null) 'recorded_weight_kg': recordedWeightKg,
      if (recordedReps != null) 'recorded_reps': recordedReps,
      'is_completed': isCompleted,
      if (completedAtUtc != null)
        'completed_at_utc': completedAtUtc!.toIso8601String(),
    };
  }
}

/// Exercise block inside an [ActiveWorkoutSession].
class ActiveExerciseBlock {
  const ActiveExerciseBlock({
    required this.blockId,
    required this.exercise,
    required this.sets,
  });

  final String blockId;
  final Exercise exercise;
  final List<ActiveSetEntry> sets;

  int get completedSetsCount => sets.where((s) => s.isCompleted).length;

  double get completedVolumeKg =>
      sets.fold(0.0, (sum, s) => sum + s.completedVolumeKg);

  double get enteredVolumeKg =>
      sets.fold(0.0, (sum, s) => sum + s.enteredVolumeKg);

  bool get hasRecordedOrCompletedData =>
      sets.any((s) => s.isCompleted || s.hasRecordedData);

  ActiveExerciseBlock copyWith({
    String? blockId,
    Exercise? exercise,
    List<ActiveSetEntry>? sets,
  }) {
    return ActiveExerciseBlock(
      blockId: blockId ?? this.blockId,
      exercise: exercise ?? this.exercise,
      sets: sets ?? this.sets,
    );
  }

  factory ActiveExerciseBlock.fromJson(Map<String, dynamic> json) {
    final rawSets = (json['sets'] as List<dynamic>? ?? const <dynamic>[]);
    return ActiveExerciseBlock(
      blockId: (json['block_id'] as String?) ?? '',
      exercise: Exercise.fromJson(json['exercise'] as Map<String, dynamic>),
      sets: rawSets
          .whereType<Map<String, dynamic>>()
          .map(ActiveSetEntry.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'block_id': blockId,
      'exercise': exercise.toJson(),
      'sets': sets.map((s) => s.toJson()).toList(growable: false),
    };
  }
}

/// Persistent active workout session supporting pause/resume time tracking,
/// multiple pause/resume cycles, and in-session editing.
class ActiveWorkoutSession {
  const ActiveWorkoutSession({
    required this.sessionId,
    required this.dateIso,
    required this.notes,
    required this.startedAtUtc,
    required this.accumulatedActiveMs,
    required this.lastResumedAtUtc,
    required this.totalPausedMs,
    required this.lastPausedAtUtc,
    required this.exercises,
  });

  factory ActiveWorkoutSession.startNew({
    required String dateIso,
    String notes = '',
    List<ActiveExerciseBlock> exercises = const <ActiveExerciseBlock>[],
    DateTime? nowUtc,
    bool autoStart = false,
  }) {
    final start = (nowUtc ?? DateTime.now()).toUtc();
    return ActiveWorkoutSession(
      sessionId: 'ws_${start.microsecondsSinceEpoch}',
      dateIso: dateIso,
      notes: notes,
      startedAtUtc: start,
      accumulatedActiveMs: 0,
      lastResumedAtUtc: autoStart ? start : null,
      totalPausedMs: 0,
      lastPausedAtUtc: null,
      exercises: exercises,
    );
  }

  final String sessionId;
  final String dateIso;
  final String notes;
  final DateTime startedAtUtc;
  final int accumulatedActiveMs;
  final DateTime? lastResumedAtUtc;
  final int totalPausedMs;
  final DateTime? lastPausedAtUtc;
  final List<ActiveExerciseBlock> exercises;

  bool get isIdle =>
      lastResumedAtUtc == null &&
      accumulatedActiveMs == 0 &&
      lastPausedAtUtc == null &&
      totalPausedMs == 0;

  bool get isRunning => lastResumedAtUtc != null;

  bool get isPaused => !isIdle && lastResumedAtUtc == null;

  int get exerciseCount => exercises.length;

  int get totalSetsCount =>
      exercises.fold(0, (sum, block) => sum + block.sets.length);

  int get completedSetsCount =>
      exercises.fold(0, (sum, block) => sum + block.completedSetsCount);

  double get completedVolumeKg =>
      exercises.fold(0.0, (sum, block) => sum + block.completedVolumeKg);

  double get enteredVolumeKg =>
      exercises.fold(0.0, (sum, block) => sum + block.enteredVolumeKg);

  bool get hasRecordedProgress =>
      notes.trim().isNotEmpty ||
      exercises.any((block) => block.hasRecordedOrCompletedData);

  /// Computes exact active workout duration at [nowUtc] across all resume/pause cycles.
  Duration activeElapsedAt(DateTime nowUtc) {
    final runningMs = lastResumedAtUtc == null
        ? 0
        : math.max(
            0,
            nowUtc.toUtc().difference(lastResumedAtUtc!).inMilliseconds,
          );
    return Duration(milliseconds: math.max(0, accumulatedActiveMs + runningMs));
  }

  /// Computes exact total paused duration at [nowUtc] across all pause intervals.
  Duration pausedElapsedAt(DateTime nowUtc) {
    final currentPauseMs = lastPausedAtUtc == null
        ? 0
        : math.max(
            0,
            nowUtc.toUtc().difference(lastPausedAtUtc!).inMilliseconds,
          );
    return Duration(milliseconds: math.max(0, totalPausedMs + currentPauseMs));
  }

  /// Transitions from running to paused at [nowUtc], freezing active elapsed time.
  ActiveWorkoutSession pauseAt(DateTime nowUtc) {
    if (!isRunning) return this;
    final now = nowUtc.toUtc();
    final activeDelta = math.max(
      0,
      now.difference(lastResumedAtUtc!).inMilliseconds,
    );
    return copyWith(
      accumulatedActiveMs: accumulatedActiveMs + activeDelta,
      clearLastResumedAt: true,
      lastPausedAtUtc: now,
    );
  }

  /// Transitions from idle or paused to running at [nowUtc], preserving
  /// accumulated active time and adding any completed pause interval to [totalPausedMs].
  ActiveWorkoutSession resumeAt(DateTime nowUtc) {
    if (isRunning) return this;
    final now = nowUtc.toUtc();
    final pauseDelta = lastPausedAtUtc == null
        ? 0
        : math.max(0, now.difference(lastPausedAtUtc!).inMilliseconds);
    return copyWith(
      totalPausedMs: totalPausedMs + pauseDelta,
      clearLastPausedAt: true,
      lastResumedAtUtc: now,
    );
  }

  ActiveWorkoutSession copyWith({
    String? sessionId,
    String? dateIso,
    String? notes,
    DateTime? startedAtUtc,
    int? accumulatedActiveMs,
    DateTime? lastResumedAtUtc,
    bool clearLastResumedAt = false,
    int? totalPausedMs,
    DateTime? lastPausedAtUtc,
    bool clearLastPausedAt = false,
    List<ActiveExerciseBlock>? exercises,
  }) {
    return ActiveWorkoutSession(
      sessionId: sessionId ?? this.sessionId,
      dateIso: dateIso ?? this.dateIso,
      notes: notes ?? this.notes,
      startedAtUtc: startedAtUtc ?? this.startedAtUtc,
      accumulatedActiveMs: accumulatedActiveMs ?? this.accumulatedActiveMs,
      lastResumedAtUtc: clearLastResumedAt
          ? null
          : (lastResumedAtUtc ?? this.lastResumedAtUtc),
      totalPausedMs: totalPausedMs ?? this.totalPausedMs,
      lastPausedAtUtc: clearLastPausedAt
          ? null
          : (lastPausedAtUtc ?? this.lastPausedAtUtc),
      exercises: exercises ?? this.exercises,
    );
  }

  factory ActiveWorkoutSession.fromJson(Map<String, dynamic> json) {
    final rawExercises =
        (json['exercises'] as List<dynamic>? ?? const <dynamic>[]);
    final now = DateTime.now().toUtc();
    return ActiveWorkoutSession(
      sessionId: (json['session_id'] as String?) ?? '',
      dateIso: (json['date_iso'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      startedAtUtc:
          DateTime.tryParse(
            (json['started_at_utc'] as String?) ?? '',
          )?.toUtc() ??
          now,
      accumulatedActiveMs: math.max(
        0,
        (json['accumulated_active_ms'] as num?)?.toInt() ?? 0,
      ),
      lastResumedAtUtc: DateTime.tryParse(
        (json['last_resumed_at_utc'] as String?) ?? '',
      )?.toUtc(),
      totalPausedMs: math.max(
        0,
        (json['total_paused_ms'] as num?)?.toInt() ?? 0,
      ),
      lastPausedAtUtc: DateTime.tryParse(
        (json['last_paused_at_utc'] as String?) ?? '',
      )?.toUtc(),
      exercises: rawExercises
          .whereType<Map<String, dynamic>>()
          .map(ActiveExerciseBlock.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'session_id': sessionId,
      'date_iso': dateIso,
      'notes': notes,
      'started_at_utc': startedAtUtc.toIso8601String(),
      'accumulated_active_ms': accumulatedActiveMs,
      if (lastResumedAtUtc != null)
        'last_resumed_at_utc': lastResumedAtUtc!.toIso8601String(),
      'total_paused_ms': totalPausedMs,
      if (lastPausedAtUtc != null)
        'last_paused_at_utc': lastPausedAtUtc!.toIso8601String(),
      'exercises': exercises.map((e) => e.toJson()).toList(growable: false),
    };
  }
}
