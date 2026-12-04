import 'dart:convert';

import 'stats.dart';

/// Specification for one exercise inside a starter or custom [WorkoutTemplate].
class TemplateExerciseSpec {
  const TemplateExerciseSpec({
    this.exerciseId,
    required this.searchQuery,
    required this.muscleGroup,
    this.equipment,
    required this.defaultSets,
    required this.defaultReps,
    required this.fallbackName,
    this.fallbackNameAr,
  });

  final int? exerciseId;
  final String searchQuery;
  final String muscleGroup;
  final String? equipment;
  final int defaultSets;
  final int defaultReps;
  final String fallbackName;
  final String? fallbackNameAr;

  String displayName({required bool isArabic}) =>
      (isArabic && fallbackNameAr != null && fallbackNameAr!.isNotEmpty)
      ? fallbackNameAr!
      : fallbackName;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (exerciseId != null) 'exercise_id': exerciseId,
      'search_query': searchQuery,
      'muscle_group': muscleGroup,
      if (equipment != null) 'equipment': equipment,
      'default_sets': defaultSets,
      'default_reps': defaultReps,
      'fallback_name': fallbackName,
      if (fallbackNameAr != null) 'fallback_name_ar': fallbackNameAr,
    };
  }

  factory TemplateExerciseSpec.fromJson(Map<String, dynamic> json) {
    final fallbackName =
        (json['fallback_name'] as String?)?.trim().isNotEmpty == true
        ? (json['fallback_name'] as String).trim()
        : ((json['search_query'] as String?)?.trim() ?? 'Exercise');
    final searchQuery =
        (json['search_query'] as String?)?.trim().isNotEmpty == true
        ? (json['search_query'] as String).trim()
        : fallbackName;
    final muscleGroup =
        (json['muscle_group'] as String?)?.trim().isNotEmpty == true
        ? (json['muscle_group'] as String).trim()
        : 'chest';
    final sets = ((json['default_sets'] as num?)?.toInt() ?? 3).clamp(1, 15);
    final reps = ((json['default_reps'] as num?)?.toInt() ?? 10).clamp(1, 30);

    return TemplateExerciseSpec(
      exerciseId: (json['exercise_id'] as num?)?.toInt(),
      searchQuery: searchQuery,
      muscleGroup: muscleGroup,
      equipment: (json['equipment'] as String?)?.trim(),
      defaultSets: sets,
      defaultReps: reps,
      fallbackName: fallbackName,
      fallbackNameAr: (json['fallback_name_ar'] as String?)?.trim(),
    );
  }
}

/// Reusable starter or custom workout template launchable directly into
/// [LogWorkoutScreen] or assignable to a weekday in the local weekly schedule.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.subtitleEn,
    required this.subtitleAr,
    this.descriptionEn,
    this.descriptionAr,
    this.isCustom = false,
    required this.exercises,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final bool isCustom;
  final List<TemplateExerciseSpec> exercises;

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String subtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;
  String description({required bool isArabic}) => isArabic
      ? (descriptionAr ?? subtitleAr)
      : (descriptionEn ?? subtitleEn);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title_en': titleEn,
      'title_ar': titleAr,
      'subtitle_en': subtitleEn,
      'subtitle_ar': subtitleAr,
      if (descriptionEn != null) 'description_en': descriptionEn,
      if (descriptionAr != null) 'description_ar': descriptionAr,
      'is_custom': isCustom,
      'exercises': exercises.map((e) => e.toJson()).toList(growable: false),
    };
  }

  factory WorkoutTemplate.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final titleEn =
        (json['title_en'] as String?)?.trim().isNotEmpty == true
        ? (json['title_en'] as String).trim()
        : 'Custom Routine';
    final titleAr =
        (json['title_ar'] as String?)?.trim().isNotEmpty == true
        ? (json['title_ar'] as String).trim()
        : titleEn;
    final rawExercises =
        (json['exercises'] as List<dynamic>? ?? const <dynamic>[]);
    final exercises = rawExercises
        .whereType<Map<String, dynamic>>()
        .map(TemplateExerciseSpec.fromJson)
        .toList(growable: false);

    return WorkoutTemplate(
      id: id,
      titleEn: titleEn,
      titleAr: titleAr,
      subtitleEn:
          (json['subtitle_en'] as String?)?.trim() ??
          '${exercises.length} exercises',
      subtitleAr:
          (json['subtitle_ar'] as String?)?.trim() ??
          '${exercises.length} تمارين',
      descriptionEn: (json['description_en'] as String?)?.trim(),
      descriptionAr: (json['description_ar'] as String?)?.trim(),
      isCustom: (json['is_custom'] as bool?) ?? true,
      exercises: exercises,
    );
  }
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
      descriptionEn:
          'Classic push-focused session targeting chest, anterior/lateral delts, and triceps with compound presses and isolation finishers.',
      descriptionAr:
          'جلسة دفع كلاسيكية تستهدف عضلات الصدر والأكتاف والترايسبس بتمارين مركبة وعزل فعال.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
          fallbackNameAr: 'ضغط صدر بالبار (بنش برس)',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
          fallbackNameAr: 'ضغط أكتاف بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Incline Dumbbell',
          muscleGroup: 'chest',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Incline Dumbbell Press',
          fallbackNameAr: 'ضغط صدر مائل بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Pushdown',
          muscleGroup: 'triceps',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Triceps Pushdown',
          fallbackNameAr: 'دفع ترايسبس بالكابل',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'pull',
      titleEn: 'Pull Day',
      titleAr: 'يوم السحب (Pull)',
      subtitleEn: 'Back & biceps',
      subtitleAr: 'الظهر والبايسبس',
      descriptionEn:
          'Complete pulling session building back width, mid-back thickness, and biceps strength.',
      descriptionAr:
          'جلسة سحب متكاملة لبناء عرض وكثافة الظهر وتقوية عضلات البايسبس.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Lat Pulldown',
          muscleGroup: 'lats',
          equipment: 'cable',
          defaultSets: 4,
          defaultReps: 10,
          fallbackName: 'Wide-Grip Lat Pulldown',
          fallbackNameAr: 'سحب عالي واسع للظهر',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Bent Over Barbell Row',
          fallbackNameAr: 'تجديف بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Seated Cable',
          muscleGroup: 'middle back',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Seated Cable Rows',
          fallbackNameAr: 'تجديف جالس بالكابل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Curl',
          muscleGroup: 'biceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Barbell Curl',
          fallbackNameAr: 'مرجحة بايسبس بالبار',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'legs',
      titleEn: 'Leg Day',
      titleAr: 'يوم الأرجل (Legs)',
      subtitleEn: 'Quads, hamstrings & calves',
      subtitleAr: 'الفخذ الأمامي والخلفي والسمانة',
      descriptionEn:
          'Balanced lower-body hypertrophy and strength workout covering quads, hamstrings, and calves.',
      descriptionAr:
          'تمرين متوازن لتقوية وتضخيم عضلات الفخذ الأمامي والخلفي والسمانة.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 6,
          fallbackName: 'Barbell Squat',
          fallbackNameAr: 'سكوات بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Romanian Deadlift',
          muscleGroup: 'hamstrings',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Romanian Deadlift',
          fallbackNameAr: 'ديدلفت روماني',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Leg Press',
          muscleGroup: 'quadriceps',
          equipment: 'machine',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Leg Press',
          fallbackNameAr: 'دفع أرجل بالجهاز',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Calf',
          muscleGroup: 'calves',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Standing Calf Raises',
          fallbackNameAr: 'رفع سمانة واقف',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'upper',
      titleEn: 'Upper Body Strength',
      titleAr: 'قوة الجزء العلوي',
      subtitleEn: 'Upper/Lower split • Upper',
      subtitleAr: 'تقسيمة علوي/سفلي • علوي',
      descriptionEn:
          'Heavy upper-body compound session pairing horizontal and vertical push/pull movements.',
      descriptionAr:
          'جلسة قوة للجزء العلوي تجمع بين تمارين الدفع والسحب الأفقية والرأسية.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
          fallbackNameAr: 'ضغط صدر بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Lat Pulldown',
          muscleGroup: 'lats',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Wide-Grip Lat Pulldown',
          fallbackNameAr: 'سحب عالي للظهر',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
          fallbackNameAr: 'ضغط أكتاف بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Curl',
          muscleGroup: 'biceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Barbell Curl',
          fallbackNameAr: 'مرجحة بايسبس بالبار',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'lower',
      titleEn: 'Lower Body Strength',
      titleAr: 'قوة الجزء السفلي',
      subtitleEn: 'Upper/Lower split • Lower',
      subtitleAr: 'تقسيمة علوي/سفلي • سفلي',
      descriptionEn:
          'Strength-oriented lower-body workout targeting squats, posterior chain, and core stability.',
      descriptionAr:
          'تمرين قوة للجزء السفلي يركز على السكوات والسلسلة الخلفية وثبات الجذع.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Squat',
          fallbackNameAr: 'سكوات بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Romanian Deadlift',
          muscleGroup: 'hamstrings',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Romanian Deadlift',
          fallbackNameAr: 'ديدلفت روماني',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Leg Press',
          muscleGroup: 'quadriceps',
          equipment: 'machine',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Leg Press',
          fallbackNameAr: 'دفع أرجل بالجهاز',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Crunch',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Crunches',
          fallbackNameAr: 'تمارين البطن (كرنش)',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'full_body',
      titleEn: 'Full Body Beginner',
      titleAr: 'جسم كامل للمبتدئين',
      subtitleEn: 'Compound strength session',
      subtitleAr: 'جلسة مركبة لكامل الجسم',
      descriptionEn:
          'Beginner-friendly full-body routine hitting every major muscle group with foundational movements.',
      descriptionAr:
          'برنامج متكامل للمبتدئين يستهدف جميع عضلات الجسم الأساسية بحركات مركبة.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Squat',
          fallbackNameAr: 'سكوات بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
          fallbackNameAr: 'ضغط صدر بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 3,
          defaultReps: 8,
          fallbackName: 'Bent Over Barbell Row',
          fallbackNameAr: 'تجديف بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Dumbbell Shoulder Press',
          fallbackNameAr: 'ضغط أكتاف بالدمبل',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'core_abs',
      titleEn: 'Core & Abs',
      titleAr: 'البطن والوسط (Core)',
      subtitleEn: 'Core, abs & stability',
      subtitleAr: 'عضلات البطن والثبات',
      descriptionEn:
          'Focused core conditioning session to strengthen upper/lower abs, obliques, and trunk stability.',
      descriptionAr:
          'جلسة مركزة لتقوية عضلات البطن العلوية والسفلية والخواصر وثبات الجذع.',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Crunch',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Crunches',
          fallbackNameAr: 'تمارين البطن (كرنش)',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Plank',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 1,
          fallbackName: 'Plank',
          fallbackNameAr: 'تمرين البلانك',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Leg Raise',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Flat Bench Lying Leg Raise',
          fallbackNameAr: 'رفع الأرجل للبطن',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Russian Twist',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 20,
          fallbackName: 'Russian Twist',
          fallbackNameAr: 'الالتفاف الروسي للبطن',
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
          fallbackNameAr: 'سكوات بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 5,
          defaultReps: 5,
          fallbackName: 'Barbell Bench Press - Medium Grip',
          fallbackNameAr: 'ضغط صدر بالبار بقبضة متوسطة',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 5,
          defaultReps: 5,
          fallbackName: 'Bent Over Barbell Row',
          fallbackNameAr: 'تجديف بالبار مع انحناء الجذع',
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
          fallbackNameAr: 'تمرين الضغط',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Squat',
          muscleGroup: 'quadriceps',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Bodyweight Squat',
          fallbackNameAr: 'سكوات بوزن الجسم',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Lunge',
          muscleGroup: 'quadriceps',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Bodyweight Walking Lunge',
          fallbackNameAr: 'اندفاع بوزن الجسم',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Plank',
          muscleGroup: 'abdominals',
          equipment: 'body only',
          defaultSets: 3,
          defaultReps: 1,
          fallbackName: 'Plank',
          fallbackNameAr: 'بلانك على الساعدين',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'chest_day',
      titleEn: 'Chest Focus',
      titleAr: 'يوم الصدر',
      subtitleEn: 'Chest & triceps finisher',
      subtitleAr: 'الصدر مع لمسة ترايسبس',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Bench Press',
          muscleGroup: 'chest',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 8,
          fallbackName: 'Barbell Bench Press - Medium Grip',
          fallbackNameAr: 'ضغط صدر بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Incline Dumbbell',
          muscleGroup: 'chest',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 10,
          fallbackName: 'Incline Dumbbell Press',
          fallbackNameAr: 'ضغط صدر مائل بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Dumbbell Flyes',
          muscleGroup: 'chest',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Dumbbell Flyes',
          fallbackNameAr: 'تفتيح صدر بالدمبل',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'back_day',
      titleEn: 'Back Focus',
      titleAr: 'يوم الظهر',
      subtitleEn: 'Lats, mid-back & traps',
      subtitleAr: 'اللاتس ومنتصف الظهر والترابيس',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Lat Pulldown',
          muscleGroup: 'lats',
          equipment: 'cable',
          defaultSets: 4,
          defaultReps: 10,
          fallbackName: 'Wide-Grip Lat Pulldown',
          fallbackNameAr: 'سحب عالي واسع للظهر',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Barbell Row',
          muscleGroup: 'middle back',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 8,
          fallbackName: 'Bent Over Barbell Row',
          fallbackNameAr: 'تجديف بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Seated Cable',
          muscleGroup: 'middle back',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Seated Cable Rows',
          fallbackNameAr: 'تجديف جالس بالكابل',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'shoulders_day',
      titleEn: 'Shoulders Focus',
      titleAr: 'يوم الأكتاف',
      subtitleEn: 'Anterior, lateral & rear delts',
      subtitleAr: 'الكتف الأمامي والجانبي والخلفي',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Shoulder Press',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 4,
          defaultReps: 8,
          fallbackName: 'Dumbbell Shoulder Press',
          fallbackNameAr: 'ضغط أكتاف بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Side Lateral Raise',
          muscleGroup: 'shoulders',
          equipment: 'dumbbell',
          defaultSets: 4,
          defaultReps: 12,
          fallbackName: 'Side Lateral Raise',
          fallbackNameAr: 'رفرفة جانبية بالدمبل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Face Pull',
          muscleGroup: 'shoulders',
          equipment: 'cable',
          defaultSets: 3,
          defaultReps: 15,
          fallbackName: 'Face Pull',
          fallbackNameAr: 'سحب للوجه بالكابل',
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'arms_day',
      titleEn: 'Arms Focus',
      titleAr: 'يوم الذراعين',
      subtitleEn: 'Biceps, triceps & forearms',
      subtitleAr: 'البايسبس والترايسبس والسواعد',
      exercises: [
        TemplateExerciseSpec(
          searchQuery: 'Barbell Curl',
          muscleGroup: 'biceps',
          equipment: 'barbell',
          defaultSets: 4,
          defaultReps: 10,
          fallbackName: 'Barbell Curl',
          fallbackNameAr: 'مرجحة بايسبس بالبار',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Pushdown',
          muscleGroup: 'triceps',
          equipment: 'cable',
          defaultSets: 4,
          defaultReps: 12,
          fallbackName: 'Triceps Pushdown',
          fallbackNameAr: 'دفع ترايسبس بالكابل',
        ),
        TemplateExerciseSpec(
          searchQuery: 'Hammer Curl',
          muscleGroup: 'biceps',
          equipment: 'dumbbell',
          defaultSets: 3,
          defaultReps: 12,
          fallbackName: 'Hammer Curls',
          fallbackNameAr: 'مرجحة مطرقة بالدمبل',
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

/// Schedule progression mode for the 7-day planner.
enum ScheduleMode {
  fixedWeek('fixed_week'),
  rotation('rotation');

  const ScheduleMode(this.apiValue);
  final String apiValue;

  static ScheduleMode fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return normalized == 'rotation'
        ? ScheduleMode.rotation
        : ScheduleMode.fixedWeek;
  }
}

/// Curated multi-day weekly training program for one-tap schedule auto-fill.
class WeeklyProgramPreset {
  const WeeklyProgramPreset({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.subtitleEn,
    required this.subtitleAr,
    required this.trainingDaysPerWeek,
    required this.days,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final int trainingDaysPerWeek;
  final Map<int, String?> days;

  String title({required bool isArabic}) => isArabic ? titleAr : titleEn;
  String subtitle({required bool isArabic}) =>
      isArabic ? subtitleAr : subtitleEn;
}

/// Curated ready-made weekly workout programs.
abstract final class WeeklyProgramCatalog {
  static const List<WeeklyProgramPreset> all = <WeeklyProgramPreset>[
    WeeklyProgramPreset(
      id: 'ppl_3',
      titleEn: 'Push / Pull / Legs (3 Days)',
      titleAr: 'دفع / سحب / أرجل (3 أيام)',
      subtitleEn: 'Balanced 3-day split with full recovery days between sessions',
      subtitleAr: 'تقسيمة متوازنة 3 أيام أسبوعياً مع أيام راحة كاملة للاستشفاء',
      trainingDaysPerWeek: 3,
      days: <int, String?>{1: 'push', 3: 'pull', 5: 'legs'},
    ),
    WeeklyProgramPreset(
      id: 'ppl_6',
      titleEn: 'Push / Pull / Legs (6 Days)',
      titleAr: 'دفع / سحب / أرجل (6 أيام)',
      subtitleEn: 'High-frequency hypertrophy split hitting every muscle twice weekly',
      subtitleAr: 'تقسيمة عالية التكرار تستهدف كل عضلة مرتين أسبوعياً',
      trainingDaysPerWeek: 6,
      days: <int, String?>{
        1: 'push',
        2: 'pull',
        3: 'legs',
        4: 'push',
        5: 'pull',
        6: 'legs',
      },
    ),
    WeeklyProgramPreset(
      id: 'upper_lower_4',
      titleEn: 'Upper / Lower (4 Days)',
      titleAr: 'علوي / سفلي (4 أيام)',
      subtitleEn: 'Classic 4-day strength & hypertrophy split with mid-week recovery',
      subtitleAr: 'تقسيمة كلاسيكية 4 أيام للقوة والضخامة مع راحة في منتصف الأسبوع',
      trainingDaysPerWeek: 4,
      days: <int, String?>{1: 'upper', 2: 'lower', 4: 'upper', 5: 'lower'},
    ),
    WeeklyProgramPreset(
      id: 'full_body_3',
      titleEn: 'Full Body Starter (3 Days)',
      titleAr: 'جسم كامل للمبتدئين (3 أيام)',
      subtitleEn: 'Ideal starter routine hitting major compound lifts 3× per week',
      subtitleAr: 'مثالي للبداية بتمرين جميع عضلات الجسم 3 مرات أسبوعياً',
      trainingDaysPerWeek: 3,
      days: <int, String?>{1: 'full_body', 3: 'full_body', 5: 'full_body'},
    ),
    WeeklyProgramPreset(
      id: 'bro_split_5',
      titleEn: 'Bro Split / Muscle Focus (5 Days)',
      titleAr: 'تقسيمة العضلة الواحدة (5 أيام)',
      subtitleEn: 'Dedicated daily focus: Chest, Back, Shoulders, Legs & Arms',
      subtitleAr: 'تركيز يومي مخصص: صدر، ظهر، أكتاف، أرجل، وذراعين',
      trainingDaysPerWeek: 5,
      days: <int, String?>{
        1: 'chest_day',
        2: 'back_day',
        3: 'shoulders_day',
        4: 'legs',
        5: 'arms_day',
      },
    ),
  ];
}

/// Mon (`1`) .. Sun (`7`) local weekly schedule mapping weekdays to a template
/// ID (`null` means Rest Day), plus schedule mode & custom routines.
class WeeklySchedule {
  const WeeklySchedule({
    this.days = const <int, String?>{},
    this.mode = ScheduleMode.fixedWeek,
    this.customTemplates = const <WorkoutTemplate>[],
    this.activeProgramId,
  });

  static const String exportSchemaVersion = 'iron_coach_plan_v1';

  /// Keys `1` (Mon) through `7` (Sun). Values are template IDs or `null`.
  final Map<int, String?> days;
  final ScheduleMode mode;
  final List<WorkoutTemplate> customTemplates;
  final String? activeProgramId;

  String? templateIdForWeekday(int weekday) => days[weekday];

  WorkoutTemplate? resolveTemplate(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    for (final custom in customTemplates) {
      if (custom.id == id) return custom;
    }
    return StarterWorkoutTemplates.byId(id);
  }

  WorkoutTemplate? templateForWeekday(int weekday) =>
      resolveTemplate(days[weekday]);

  List<WorkoutTemplate> get allAvailableTemplates => <WorkoutTemplate>[
    ...customTemplates,
    ...StarterWorkoutTemplates.all,
  ];

  WeeklySchedule copyWith({
    Map<int, String?>? days,
    ScheduleMode? mode,
    List<WorkoutTemplate>? customTemplates,
    String? activeProgramId,
    bool clearActiveProgram = false,
  }) {
    return WeeklySchedule(
      days: days ?? this.days,
      mode: mode ?? this.mode,
      customTemplates: customTemplates ?? this.customTemplates,
      activeProgramId: clearActiveProgram
          ? null
          : (activeProgramId ?? this.activeProgramId),
    );
  }

  WeeklySchedule copyWithDay(int weekday, String? templateId) {
    final updated = Map<int, String?>.from(days);
    if (templateId == null || templateId.trim().isEmpty) {
      updated.remove(weekday);
    } else {
      updated[weekday] = templateId;
    }
    return copyWith(days: Map<int, String?>.unmodifiable(updated));
  }

  WeeklySchedule swapDays(int weekdayA, int weekdayB) {
    if (weekdayA == weekdayB) return this;
    final updated = Map<int, String?>.from(days);
    final valueA = updated[weekdayA];
    final valueB = updated[weekdayB];
    if (valueB == null) {
      updated.remove(weekdayA);
    } else {
      updated[weekdayA] = valueB;
    }
    if (valueA == null) {
      updated.remove(weekdayB);
    } else {
      updated[weekdayB] = valueA;
    }
    return copyWith(days: Map<int, String?>.unmodifiable(updated));
  }

  WeeklySchedule applyProgram(WeeklyProgramPreset program) {
    return copyWith(
      days: Map<int, String?>.unmodifiable(program.days),
      activeProgramId: program.id,
    );
  }

  WeeklySchedule addCustomTemplate(WorkoutTemplate template) {
    final next = <WorkoutTemplate>[
      template,
      ...customTemplates.where((t) => t.id != template.id),
    ];
    return copyWith(customTemplates: List<WorkoutTemplate>.unmodifiable(next));
  }

  WeeklySchedule removeCustomTemplate(String templateId) {
    final nextCustom = customTemplates
        .where((t) => t.id != templateId)
        .toList(growable: false);
    final nextDays = Map<int, String?>.from(days)
      ..removeWhere((_, value) => value == templateId);
    return copyWith(
      days: Map<int, String?>.unmodifiable(nextDays),
      customTemplates: List<WorkoutTemplate>.unmodifiable(nextCustom),
    );
  }

  factory WeeklySchedule.fromJson(Map<String, dynamic> json) {
    final parsed = <int, String?>{};
    final daysSource = json['days'] is Map<String, dynamic>
        ? json['days'] as Map<String, dynamic>
        : json;
    for (var weekday = 1; weekday <= 7; weekday++) {
      final raw = daysSource['$weekday'] as String?;
      if (raw != null && raw.trim().isNotEmpty) {
        parsed[weekday] = raw.trim();
      }
    }

    final rawCustom =
        (json['custom_templates'] as List<dynamic>? ?? const <dynamic>[]);
    final custom = rawCustom
        .whereType<Map<String, dynamic>>()
        .map(WorkoutTemplate.fromJson)
        .where((t) => t.id.isNotEmpty)
        .toList(growable: false);

    return WeeklySchedule(
      days: Map<int, String?>.unmodifiable(parsed),
      mode: ScheduleMode.fromString(json['mode'] as String?),
      customTemplates: List<WorkoutTemplate>.unmodifiable(custom),
      activeProgramId: (json['active_program_id'] as String?)?.trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      for (final entry in days.entries)
        if (entry.value != null) '${entry.key}': entry.value,
      'mode': mode.apiValue,
      if (activeProgramId != null) 'active_program_id': activeProgramId,
      if (customTemplates.isNotEmpty)
        'custom_templates': customTemplates
            .map((t) => t.toJson())
            .toList(growable: false),
    };
  }

  /// Clean structure-only JSON string for sharing/backup (no logged weights).
  String toExportJson() {
    final payload = <String, dynamic>{
      'schema': exportSchemaVersion,
      'mode': mode.apiValue,
      if (activeProgramId != null) 'active_program_id': activeProgramId,
      'days': <String, String?>{
        for (var weekday = 1; weekday <= 7; weekday++)
          '$weekday': days[weekday],
      },
      'custom_templates': customTemplates
          .map((t) => t.toJson())
          .toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates and parses an exported Iron Coach plan JSON string.
  static WeeklySchedule? tryParseImportJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson.trim());
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['days'] is! Map<String, dynamic>) return null;
      final daysMap = decoded['days'] as Map<String, dynamic>;
      final parsedDays = <int, String?>{};

      final rawCustom =
          (decoded['custom_templates'] as List<dynamic>? ?? const <dynamic>[]);
      final custom = rawCustom
          .whereType<Map<String, dynamic>>()
          .map(WorkoutTemplate.fromJson)
          .where((t) => t.id.isNotEmpty && t.exercises.isNotEmpty)
          .toList(growable: false);
      final customIds = custom.map((t) => t.id).toSet();

      for (var weekday = 1; weekday <= 7; weekday++) {
        final val = daysMap['$weekday'];
        if (val == null) continue;
        if (val is! String) return null;
        final trimmed = val.trim();
        if (trimmed.isEmpty) continue;
        final isKnown =
            StarterWorkoutTemplates.byId(trimmed) != null ||
            customIds.contains(trimmed);
        if (isKnown) {
          parsedDays[weekday] = trimmed;
        }
      }

      return WeeklySchedule(
        days: Map<int, String?>.unmodifiable(parsedDays),
        mode: ScheduleMode.fromString(decoded['mode'] as String?),
        customTemplates: List<WorkoutTemplate>.unmodifiable(custom),
        activeProgramId: (decoded['active_program_id'] as String?)?.trim(),
      );
    } catch (_) {
      return null;
    }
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
