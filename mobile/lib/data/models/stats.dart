/// Single point on an exercise 1RM progress chart (`GET /exercises/{id}/progress`).
class OneRMPoint {
  const OneRMPoint({required this.date, required this.bestEstimated1rmKg});

  final String date;
  final double bestEstimated1rmKg;

  factory OneRMPoint.fromJson(Map<String, dynamic> json) {
    return OneRMPoint(
      date: json['date'] as String,
      bestEstimated1rmKg: (json['best_estimated_1rm_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'best_estimated_1rm_kg': bestEstimated1rmKg,
    };
  }
}

/// 1RM calculator response returned by `GET /tools/1rm`.
class OneRMResult {
  const OneRMResult({
    required this.weightKg,
    required this.reps,
    required this.formula,
    required this.estimated1rmKg,
  });

  final double weightKg;
  final int reps;
  final String formula;
  final double estimated1rmKg;

  factory OneRMResult.fromJson(Map<String, dynamic> json) {
    return OneRMResult(
      weightKg: (json['weight_kg'] as num).toDouble(),
      reps: (json['reps'] as num).toInt(),
      formula: json['formula'] as String,
      estimated1rmKg: (json['estimated_1rm_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'weight_kg': weightKg,
      'reps': reps,
      'formula': formula,
      'estimated_1rm_kg': estimated1rmKg,
    };
  }
}

/// Training activity summary for one day (`GET /stats/activity`).
class ActivityDay {
  const ActivityDay({
    required this.date,
    required this.workouts,
    required this.sets,
    required this.volumeKg,
  });

  final String date;
  final int workouts;
  final int sets;
  final double volumeKg;

  factory ActivityDay.fromJson(Map<String, dynamic> json) {
    return ActivityDay(
      date: json['date'] as String,
      workouts: (json['workouts'] as num).toInt(),
      sets: (json['sets'] as num).toInt(),
      volumeKg: (json['volume_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'workouts': workouts,
      'sets': sets,
      'volume_kg': volumeKg,
    };
  }
}

/// Volume and sets aggregated per muscle group (`GET /stats/muscle-volume`).
class MuscleVolume {
  const MuscleVolume({
    required this.muscleGroup,
    required this.sets,
    required this.volumeKg,
  });

  final String muscleGroup;
  final int sets;
  final double volumeKg;

  factory MuscleVolume.fromJson(Map<String, dynamic> json) {
    return MuscleVolume(
      muscleGroup: json['muscle_group'] as String,
      sets: (json['sets'] as num).toInt(),
      volumeKg: (json['volume_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'muscle_group': muscleGroup,
      'sets': sets,
      'volume_kg': volumeKg,
    };
  }
}
