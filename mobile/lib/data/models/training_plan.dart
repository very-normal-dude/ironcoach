import 'stats.dart';

/// Specification for one exercise inside a starter [WorkoutTemplate].
class TemplateExerciseSpec {
  const TemplateExerciseSpec({
    required this.searchQuery,
    required this.muscleGroup,
    this.equipment,
    required this.defaultSets,
    required this.defaultReps,
    required this.fallbackName,
  });

  final String searchQuery;
  final String muscleGroup;
  final String? equipment;
  final int defaultSets;
  final int defaultReps;
  final String fallbackName;
}

/// Reusable starter workout template launchable directly into [LogWorkoutScreen]
/// or assignable to a weekday in the local weekly schedule.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.subtitleEn,
    required this.subtitleAr,
    required this.exercises,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final List<TemplateExerciseSpec> exercises;

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String subtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;
}

/// Built-in IRON COACH starter workout templates mapped to `free-exercise-db`.
abstract final class StarterWorkoutTemplates {
  static const List<WorkoutTemplate> all = <WorkoutTemplate>[
    WorkoutTemplate(
      id: 'push',
      titleEn: 'Push Day',
      titleAr: 'يوم الدفع (Push)',
      subtitleEn: 'Chest, shoulders & triceps',
      subtitleAr: 'الصدر والأكتاف والترايسبس',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Incline Dumbbell',
          muscleGroup: 'chest',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Incline Dumbbell Press',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Pushdown',
          muscleGroup: 'triceps',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Triceps Pushdown',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'pull',
      titleEn: 'Pull Day',
      titleAr: 'يوم السحب (Pull)',
      subtitleEn: 'Lats, upper back & biceps',
      subtitleAr: 'الظهر واللاتس والبايسبس',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Lat Pulldown',
          muscleGroup: 'lats',
          equipment: 'cable',
          defaultSets: 4,
          defaultReps: 10,
          fallbackName: 'Wide-Grip Lat Pulldown',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Bent Over Barbell Row',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Seated Cable',
          muscleGroup: 'middle back',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Seated Cable Rows',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Curl',
          muscleGroup: 'biceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Barbell Curl',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'legs',
      titleEn: 'Legs Day',
      titleAr: 'يوم الأرجل (Legs)',
      subtitleEn: 'Quads, hamstrings & calves',
      subtitleAr: 'الفخذ الأمامي والخلفي والسمانة',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 6,
          fallbackName: 'Barbell Squat',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Romanian Deadlift',
          muscleGroup: 'hamstrings',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Romanian Deadlift',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Leg Press',
          muscleGroup: 'quadriceps',
          equipment: 'machine',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Leg Press',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Calf',
          muscleGroup: 'calves',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Standing Calf Raises',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'upper',
      titleEn: 'Upper Body',
      titleAr: 'الجزء العلوي (Upper)',
      subtitleEn: 'Upper/Lower split • Upper',
      subtitleAr: 'تقسيمة علوي/سفلي • علوي',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Lat Pulldown',
          muscleGroup: 'lats',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Wide-Grip Lat Pulldown',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Curl',
          muscleGroup: 'biceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Barbell Curl',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'lower',
      titleEn: 'Lower Body',
      titleAr: 'الجزء السفلي (Lower)',
      subtitleEn: 'Upper/Lower split • Lower',
      subtitleAr: 'تقسيمة علوي/سفلي • سفلي',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Squat',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Romanian Deadlift',
          muscleGroup: 'hamstrings',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Romanian Deadlift',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Leg Press',
          muscleGroup: 'quadriceps',
          equipment: 'machine',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Leg Press',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Crunch',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Crunches',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'full_body',
      titleEn: 'Full Body',
      titleAr: 'الجسم كامل (Full Body)',
      subtitleEn: 'Compound strength session',
      subtitleAr: 'جلسة مركبة لكامل الجسم',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Squat',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Bent Over Barbell Row',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'five_by_five',
      titleEn: '5x5 Strength',
      titleAr: 'قوة 5×5',
      subtitleEn: '5 sets × 5 reps heavy compounds',
      subtitleAr: '٥ مجموعات × ٥ تكرارات مركبة',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 5,
          defaultReps: 5,
          fallbackName: 'Barbell Squat',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 5,
          defaultReps: 5,
          fallbackName: 'Barbell Bench Press - Medium Grip',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 5,
          defaultReps: 5,
          fallbackName: 'Bent Over Barbell Row',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'home_bodyweight',
      titleEn: 'Home / No-Equipment',
      titleAr: 'تمرين منزلي بدون معدات',
      subtitleEn: 'Bodyweight strength anywhere',
      subtitleAr: 'بوزن الجسم في أي مكان',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Pushup',
          muscleGroup: 'chest',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Pushups',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Bodyweight Squat',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Lunge',
          muscleGroup: 'quadriceps',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Bodyweight Lunges',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Plank',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 1,
          fallbackName: 'Plank',
        ),
      ],
    ),
  ];

  static WorkoutTemplate? byId(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    for (final template in all) {
      if (template.id == id) return template;
    }
    return null;
  }
}

/// Mon (`1`) .. Sun (`7`) local weekly schedule mapping weekdays to a template
/// ID (`null` means Rest Day).
class WeeklySchedule {
  const WeeklySchedule({this.days = const <int, String?>{}});

  /// Keys `1` (Mon) through `7` (Sun). Values are template IDs or `null`.
  final Map<int, String?> days;

  String? templateIdForWeekday(int weekday) => days[weekday];

  WorkoutTemplate? templateForWeekday(int weekday) =>
      StarterWorkoutTemplates.byId(days[weekday]);

  WeeklySchedule copyWithDay(int weekday, String? templateId) {
    final updated = Map<int, String?>.from(days);
    if (templateId == null || templateId.trim().isEmpty) {
      updated.remove(weekday);
    } else {
      updated[weekday] = templateId;
    }
    return WeeklySchedule(days: Map<int, String?>.unmodifiable(updated));
  }

  factory WeeklySchedule.fromJson(Map<String, dynamic> json) {
    final parsed = <int, String?>{};
    for (var weekday = 1; weekday <= 7; weekday++) {
      final raw = json['$weekday'] as String?;
      if (raw != null && raw.trim().isNotEmpty) {
        parsed[weekday] = raw.trim();
      }
    }
    return WeeklySchedule(days: Map<int, String?>.unmodifiable(parsed));
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      for (final entry in days.entries)
        if (entry.value != null) '${entry.key}': entry.value,
    };
  }
}

/// Workout streak & volume summary computed from real `GET /stats/activity`
/// rows and the user's Streak Freeze setting.
class WorkoutStreakSummary {
  const WorkoutStreakSummary({
    required this.consecutiveWeeks,
    required this.consecutiveDays,
    required this.workoutsThisWeek,
    required this.totalWorkouts,
    required this.usedFreezeWeeks,
  });

  final int consecutiveWeeks;
  final int consecutiveDays;
  final int workoutsThisWeek;
  final int totalWorkouts;
  final int usedFreezeWeeks;
}

String _isoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Computes streak metrics cleanly (returning `0` everywhere when empty).
WorkoutStreakSummary computeWorkoutStreakSummary(
  List<ActivityDay> activity, {
  bool streakFreezeEnabled = false,
  int maxFreezeWeeks = 1,
  DateTime? anchorDate,
}) {
  if (activity.isEmpty) {
    return const WorkoutStreakSummary(
      consecutiveWeeks: 0,
      consecutiveDays: 0,
      workoutsThisWeek: 0,
      totalWorkouts: 0,
      usedFreezeWeeks: 0,
    );
  }

  final today = _dateOnly(anchorDate ?? DateTime.now());
  final byDate = <String, int>{};
  var totalWorkouts = 0;

  for (final day in activity) {
    if (day.workouts > 0) {
      byDate[day.date] = (byDate[day.date] ?? 0) + day.workouts;
      totalWorkouts += day.workouts;
    }
  }

  if (totalWorkouts == 0) {
    return const WorkoutStreakSummary(
      consecutiveWeeks: 0,
      consecutiveDays: 0,
      workoutsThisWeek: 0,
      totalWorkouts: 0,
      usedFreezeWeeks: 0,
    );
  }

  // Monday of current week.
  final currentMonday = today.subtract(Duration(days: today.weekday - 1));
  var workoutsThisWeek = 0;
  for (var i = 0; i < 7; i++) {
    final iso = _isoDate(currentMonday.add(Duration(days: i)));
    workoutsThisWeek += byDate[iso] ?? 0;
  }

  // Consecutive active days ending today (or yesterday if today has 0 so far).
  var consecutiveDays = 0;
  var cursor = (byDate[_isoDate(today)] ?? 0) > 0
      ? today
      : today.subtract(const Duration(days: 1));
  while ((byDate[_isoDate(cursor)] ?? 0) > 0) {
    consecutiveDays++;
    cursor = cursor.subtract(const Duration(days: 1));
  }

  // Consecutive active weeks (Mon–Sun), honoring Streak Freeze when enabled.
  final allowedFreezes = streakFreezeEnabled ? maxFreezeWeeks.clamp(1, 4) : 0;
  var weekStart = workoutsThisWeek > 0
      ? currentMonday
      : currentMonday.subtract(const Duration(days: 7));

  var consecutiveWeeks = 0;
  var usedFreezes = 0;
  for (var w = 0; w < 52; w++) {
    var weekWorkouts = 0;
    for (var i = 0; i < 7; i++) {
      final iso = _isoDate(weekStart.add(Duration(days: i)));
      weekWorkouts += byDate[iso] ?? 0;
    }
    if (weekWorkouts > 0) {
      consecutiveWeeks++;
    } else if (usedFreezes < allowedFreezes) {
      usedFreezes++;
    } else {
      break;
    }
    weekStart = weekStart.subtract(const Duration(days: 7));
  }

  return WorkoutStreakSummary(
    consecutiveWeeks: consecutiveWeeks,
    consecutiveDays: consecutiveDays,
    workoutsThisWeek: workoutsThisWeek,
    totalWorkouts: totalWorkouts,
    usedFreezeWeeks: consecutiveWeeks > 0 ? usedFreezes : 0,
  );
}
