/// One logged set returned inside [Workout] (`SetOut` schema).
class WorkoutSet {
  const WorkoutSet({
    required this.id,
    required this.exerciseId,
    required this.weightKg,
    required this.reps,
    required this.estimated1rmKg,
    this.isPr = false,
    this.rir,
    this.setType,
    this.techniqueOk,
    this.painReported,
  });

  final int id;
  final int exerciseId;
  final double weightKg;
  final int reps;
  final double estimated1rmKg;
  final bool isPr;
  final int? rir;
  final String? setType;
  final bool? techniqueOk;
  final bool? painReported;

  factory WorkoutSet.fromJson(Map<String, dynamic> json) {
    return WorkoutSet(
      id: (json['id'] as num).toInt(),
      exerciseId: (json['exercise_id'] as num).toInt(),
      weightKg: (json['weight_kg'] as num).toDouble(),
      reps: (json['reps'] as num).toInt(),
      estimated1rmKg: (json['estimated_1rm_kg'] as num).toDouble(),
      isPr: (json['is_pr'] as bool?) ?? false,
      rir: (json['rir'] as num?)?.toInt(),
      setType: json['set_type'] as String?,
      techniqueOk: json['technique_ok'] as bool?,
      painReported: json['pain_reported'] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'exercise_id': exerciseId,
      'weight_kg': weightKg,
      'reps': reps,
      'estimated_1rm_kg': estimated1rmKg,
      'is_pr': isPr,
      'rir': rir,
      'set_type': setType,
      'technique_ok': techniqueOk,
      'pain_reported': painReported,
    };
  }
}

/// Set payload sent to `POST /workouts` (`SetCreate` schema).
///
/// Optional ATES fields (`rir`, `setType`, `techniqueOk`, `painReported`) are
/// omitted when null so explicit user observations are never assumed.
class WorkoutSetCreate {
  const WorkoutSetCreate({
    required this.exerciseId,
    required this.weightKg,
    required this.reps,
    this.rir,
    this.setType,
    this.techniqueOk,
    this.painReported,
  });

  final int exerciseId;
  final double weightKg;
  final int reps;
  final int? rir;
  final String? setType;
  final bool? techniqueOk;
  final bool? painReported;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'exercise_id': exerciseId,
      'weight_kg': weightKg,
      'reps': reps,
      if (rir != null) 'rir': rir,
      if (setType != null) 'set_type': setType,
      if (techniqueOk != null) 'technique_ok': techniqueOk,
      if (painReported != null) 'pain_reported': painReported,
    };
  }
}

/// Workout session returned by `POST /workouts` and `GET /workouts` (`WorkoutOut`).
class Workout {
  const Workout({
    required this.id,
    required this.date,
    this.notes,
    required this.sets,
  });

  final int id;
  final String date;
  final String? notes;
  final List<WorkoutSet> sets;

  factory Workout.fromJson(Map<String, dynamic> json) {
    final rawSets = (json['sets'] as List<dynamic>? ?? const <dynamic>[]);
    return Workout(
      id: (json['id'] as num).toInt(),
      date: json['date'] as String,
      notes: json['notes'] as String?,
      sets: rawSets
          .map((item) => WorkoutSet.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'date': date,
      'notes': notes,
      'sets': sets.map((s) => s.toJson()).toList(growable: false),
    };
  }
}

/// Workout creation payload sent to `POST /workouts` (`WorkoutCreate`).
class WorkoutCreate {
  const WorkoutCreate({required this.sets, this.date, this.notes});

  final String? date;
  final String? notes;
  final List<WorkoutSetCreate> sets;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      'sets': sets.map((s) => s.toJson()).toList(growable: false),
    };
  }
}

/// One set inside [LastSession] (`LastSessionSet` schema).
class LastSessionSet {
  const LastSessionSet({required this.weightKg, required this.reps});

  final double weightKg;
  final int reps;

  factory LastSessionSet.fromJson(Map<String, dynamic> json) {
    return LastSessionSet(
      weightKg: (json['weight_kg'] as num).toDouble(),
      reps: (json['reps'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'weight_kg': weightKg, 'reps': reps};
  }
}

/// Previous session sets returned by `GET /exercises/{exercise_id}/last-session`.
class LastSession {
  const LastSession({this.date, this.sets = const <LastSessionSet>[]});

  final String? date;
  final List<LastSessionSet> sets;

  bool get hasHistory => date != null && sets.isNotEmpty;

  factory LastSession.fromJson(Map<String, dynamic> json) {
    final rawSets = (json['sets'] as List<dynamic>? ?? const <dynamic>[]);
    return LastSession(
      date: json['date'] as String?,
      sets: rawSets
          .map((item) => LastSessionSet.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'sets': sets.map((s) => s.toJson()).toList(growable: false),
    };
  }
}
