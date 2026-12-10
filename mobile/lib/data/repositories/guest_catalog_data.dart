import '../models/exercise.dart';
import '../models/nutrition.dart';
import '../models/stats.dart';

/// Read-only local catalog & deterministic fitness math for Guest Mode so guests
/// can browse exercises, search nutrition data, and compute 1RM without any
/// unauthenticated backend errors.
abstract final class GuestCatalogData {
  /// Deterministic 1RM calculation matching backend `/tools/1rm` (`epley` / `brzycki`).
  static OneRMResult calculateOneRm({
    required double weightKg,
    required int reps,
    String formula = 'epley',
  }) {
    final normalized = formula.trim().toLowerCase() == 'brzycki'
        ? 'brzycki'
        : 'epley';
    final double raw;
    if (reps <= 1) {
      raw = weightKg;
    } else if (normalized == 'brzycki') {
      raw = weightKg * (36.0 / (37.0 - reps));
    } else {
      raw = weightKg * (1.0 + reps / 30.0);
    }
    final rounded = (raw * 10).roundToDouble() / 10.0;
    return OneRMResult(
      weightKg: weightKg,
      reps: reps,
      formula: normalized,
      estimated1rmKg: rounded,
    );
  }

  /// Curated bilingual USDA & regional food entries (values per 100 g).
  static const List<Food> foods = <Food>[
    Food(
      id: 9001,
      name: 'Chicken, broilers or fryers, breast, skinless, cooked',
      nameAr: 'صدر دجاج مشوي بدون جلد',
      calories: 165,
      proteinG: 31.0,
      carbsG: 0.0,
      fatG: 3.6,
      source: 'usda_foundation',
    ),
    Food(
      id: 9002,
      name: 'Oats, rolled, dry',
      nameAr: 'شوفان كامل',
      calories: 389,
      proteinG: 16.9,
      carbsG: 66.3,
      fatG: 6.9,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9003,
      name: 'Egg, whole, cooked, boiled',
      nameAr: 'بيض مسلوق كامل',
      calories: 155,
      proteinG: 12.6,
      carbsG: 1.1,
      fatG: 10.6,
      source: 'usda_foundation',
    ),
    Food(
      id: 9004,
      name: 'Egg, white, raw',
      nameAr: 'بياض البيض',
      calories: 52,
      proteinG: 10.9,
      carbsG: 0.7,
      fatG: 0.2,
      source: 'usda_foundation',
    ),
    Food(
      id: 9005,
      name: 'Rice, white, long-grain, cooked',
      nameAr: 'أرز أبيض مطبوخ',
      calories: 130,
      proteinG: 2.7,
      carbsG: 28.2,
      fatG: 0.3,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9006,
      name: 'Rice, brown, cooked',
      nameAr: 'أرز بني مطبوخ',
      calories: 112,
      proteinG: 2.3,
      carbsG: 23.5,
      fatG: 0.8,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9007,
      name: 'Beef, top sirloin, lean, grilled',
      nameAr: 'لحم بقري مشوي قليل الدهن',
      calories: 183,
      proteinG: 29.7,
      carbsG: 0.0,
      fatG: 6.3,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9008,
      name: 'Fish, salmon, Atlantic, cooked',
      nameAr: 'سمك سلمون مطبوخ',
      calories: 206,
      proteinG: 22.1,
      carbsG: 0.0,
      fatG: 12.4,
      source: 'usda_foundation',
    ),
    Food(
      id: 9009,
      name: 'Fish, tuna, light, canned in water',
      nameAr: 'تونة بالماء مصفاة',
      calories: 116,
      proteinG: 25.5,
      carbsG: 0.0,
      fatG: 0.8,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9010,
      name: 'Yogurt, Greek, plain, nonfat',
      nameAr: 'زبادي يوناني خالي الدسم',
      calories: 59,
      proteinG: 10.2,
      carbsG: 3.6,
      fatG: 0.4,
      source: 'usda_foundation',
    ),
    Food(
      id: 9011,
      name: 'Banana, raw',
      nameAr: 'موز طازج',
      calories: 89,
      proteinG: 1.1,
      carbsG: 22.8,
      fatG: 0.3,
      source: 'usda_foundation',
    ),
    Food(
      id: 9012,
      name: 'Sweet potato, baked',
      nameAr: 'بطاطا حلوة مشوية',
      calories: 90,
      proteinG: 2.0,
      carbsG: 20.7,
      fatG: 0.2,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9013,
      name: 'Potato, boiled',
      nameAr: 'بطاطس مسلوقة',
      calories: 87,
      proteinG: 1.9,
      carbsG: 20.1,
      fatG: 0.1,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9014,
      name: 'Avocado, raw',
      nameAr: 'أفوكادو طازج',
      calories: 160,
      proteinG: 2.0,
      carbsG: 8.5,
      fatG: 14.7,
      source: 'usda_foundation',
    ),
    Food(
      id: 9015,
      name: 'Oil, olive',
      nameAr: 'زيت زيتون',
      calories: 884,
      proteinG: 0.0,
      carbsG: 0.0,
      fatG: 100.0,
      source: 'usda_foundation',
    ),
    Food(
      id: 9016,
      name: 'Almonds, raw',
      nameAr: 'لوز نيء',
      calories: 579,
      proteinG: 21.2,
      carbsG: 21.6,
      fatG: 49.9,
      source: 'usda_foundation',
    ),
    Food(
      id: 9017,
      name: 'Peanut butter, smooth',
      nameAr: 'زبدة الفول السوداني',
      calories: 588,
      proteinG: 25.1,
      carbsG: 20.0,
      fatG: 50.4,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9018,
      name: 'Broccoli, steamed',
      nameAr: 'بروكلي مطهو على البخار',
      calories: 35,
      proteinG: 2.4,
      carbsG: 7.2,
      fatG: 0.4,
      source: 'usda_foundation',
    ),
    Food(
      id: 9019,
      name: 'Milk, lowfat, 1% milkfat',
      nameAr: 'حليب قليل الدسم',
      calories: 42,
      proteinG: 3.4,
      carbsG: 5.0,
      fatG: 1.0,
      source: 'usda_foundation',
    ),
    Food(
      id: 9020,
      name: 'Cheese, cottage, lowfat',
      nameAr: 'جبن قريش قليل الدسم',
      calories: 81,
      proteinG: 11.1,
      carbsG: 3.4,
      fatG: 2.3,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9021,
      name: 'Kabsa Chicken, homemade',
      nameAr: 'كبسة دجاج منزلية',
      calories: 195,
      proteinG: 14.0,
      carbsG: 22.0,
      fatG: 5.5,
      source: 'custom',
    ),
    Food(
      id: 9022,
      name: 'Hummus, commercial',
      nameAr: 'حمص بالطحينة',
      calories: 166,
      proteinG: 7.9,
      carbsG: 14.3,
      fatG: 9.6,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9023,
      name: 'Lentils, cooked',
      nameAr: 'عدس مطبوخ',
      calories: 116,
      proteinG: 9.0,
      carbsG: 20.1,
      fatG: 0.4,
      source: 'usda_sr_legacy',
    ),
    Food(
      id: 9024,
      name: 'Dates, medjool',
      nameAr: 'تمر مجهول',
      calories: 277,
      proteinG: 1.8,
      carbsG: 75.0,
      fatG: 0.2,
      source: 'usda_sr_legacy',
    ),
  ];

  static List<Food> searchFoods({String? q, int limit = 30, int offset = 0}) {
    final words = (q ?? '')
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);

    final filtered = words.isEmpty
        ? foods
        : foods
              .where((food) {
                final en = food.name.toLowerCase();
                final ar = (food.nameAr ?? '').toLowerCase();
                return words.every((w) => en.contains(w) || ar.contains(w));
              })
              .toList(growable: false);

    if (offset >= filtered.length) {
      return const <Food>[];
    }
    final end = (offset + limit).clamp(0, filtered.length);
    return filtered.sublist(offset, end);
  }

  static Food? findFoodById(int id) {
    for (final food in foods) {
      if (food.id == id) return food;
    }
    return null;
  }

  /// Offline fallback exercise catalog used ONLY in Guest Mode when the backend
  /// server is unreachable.
  static const List<ExerciseDetail> exerciseDetails = <ExerciseDetail>[
    ExerciseDetail(
      id: 9001,
      name: 'Barbell Bench Press - Medium Grip',
      nameAr: 'ضغط صدر بالبار على بنش مستوٍ بقبضة متوسطة',
      muscleGroup: 'chest',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'strength',
      primaryMuscles: <String>['chest'],
      secondaryMuscles: <String>['shoulders', 'triceps'],
      instructions: <String>[
        'Lie back on a flat bench. Using a medium width grip, lift the bar from the rack and hold it straight over you with your arms locked.',
        'Breathe in and bring the bar down slowly until it touches your middle chest.',
        'After a brief pause, push the bar back to the starting position as you breathe out.',
      ],
      instructionsAr: <String>[
        'استلقِ على بنش مستوٍ. أمسك البار بقبضة متوسطة وارفعه عن الحامل، ثم ثبّته فوقك مباشرة مع فرد ذراعيك.',
        'خذ شهيقًا واخفض البار ببطء حتى يلامس منتصف صدرك.',
        'توقّف لحظة، ثم ازفر وادفع البار إلى وضع البداية.',
      ],
    ),
    ExerciseDetail(
      id: 9002,
      name: 'Barbell Squat',
      nameAr: 'سكوات بالبار',
      muscleGroup: 'quadriceps',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'strength',
      primaryMuscles: <String>['quadriceps'],
      secondaryMuscles: <String>['glutes', 'hamstrings', 'lower back'],
      instructions: <String>[
        'Rest the barbell across the top of your upper back and step away from the rack with feet shoulder-width apart.',
        'Sit back and down by bending your hips and knees until your thighs are at least parallel to the floor.',
        'Drive through your mid-foot to stand back up to the starting position.',
      ],
      instructionsAr: <String>[
        'ضع البار على أعلى ظهرك، وابتعد عن الحامل واجعل قدميك بعرض الكتفين.',
        'حرّك وركيك إلى الخلف والأسفل واثنِ الركبتين حتى يصبح الفخذان موازيين للأرض على الأقل.',
        'اضغط بمنتصف القدم للوقوف مجددًا والعودة إلى وضع البداية.',
      ],
    ),
    ExerciseDetail(
      id: 9003,
      name: 'Barbell Deadlift',
      nameAr: 'رفعة ميتة بالبار',
      muscleGroup: 'lower back',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'powerlifting',
      primaryMuscles: <String>['lower back', 'hamstrings'],
      secondaryMuscles: <String>['glutes', 'forearms', 'traps'],
      instructions: <String>[
        'Stand with your mid-foot under the barbell and grip the bar just outside your shins.',
        'Brace your core, keep your chest proud, and lift by driving your hips forward until standing tall.',
        'Lower the bar under control by hinging at the hips first.',
      ],
      instructionsAr: <String>[
        'قف بحيث يكون البار فوق منتصف قدميك، وأمسكه بيديك إلى جانبي ساقيك مباشرة.',
        'شدّ عضلات الجذع وحافظ على صدرك مرفوعًا، ثم ادفع وركيك إلى الأمام لترفع البار حتى تقف منتصبًا.',
        'اخفض البار بتحكّم، وابدأ بثني الوركين.',
      ],
    ),
    ExerciseDetail(
      id: 9004,
      name: 'Wide-Grip Lat Pulldown',
      nameAr: 'سحب علوي للظهر بقبضة واسعة',
      muscleGroup: 'lats',
      equipment: 'cable',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['lats'],
      secondaryMuscles: <String>['biceps', 'middle back'],
      instructions: <String>[
        'Sit at a pulldown station and secure your knees under the pads.',
        'Grasp the wide bar with an overhand grip and pull the bar down toward your upper chest while squeezing your shoulder blades.',
        'Return the bar slowly to the top until your lats are fully stretched.',
      ],
      instructionsAr: <String>[
        'اجلس على جهاز السحب العلوي وثبّت ركبتيك تحت الوسادات.',
        'أمسك البار العريض وراحتا يديك متجهتان إلى الأمام. اسحب البار نحو أعلى صدرك مع تقريب لوحي الكتف.',
        'أعد البار إلى الأعلى ببطء حتى تتمدّد عضلات ظهرك العريضة بالكامل.',
      ],
    ),
    ExerciseDetail(
      id: 9005,
      name: 'Seated Dumbbell Shoulder Press',
      nameAr: 'ضغط أكتاف بالدمبل جلوسًا',
      muscleGroup: 'shoulders',
      equipment: 'dumbbell',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['shoulders'],
      secondaryMuscles: <String>['triceps'],
      instructions: <String>[
        'Sit on an upright bench holding dumbbells at shoulder level with palms facing forward.',
        'Press the weights overhead until your arms are extended without locking your elbows forcefully.',
        'Lower the dumbbells smoothly back to shoulder height.',
      ],
      instructionsAr: <String>[
        'اجلس على بنش بمسند عمودي وأمسك الدمبلين عند مستوى الكتفين مع توجيه راحتي اليدين إلى الأمام.',
        'ادفع الدمبلين فوق رأسك حتى تمتد ذراعاك، وتجنّب فرد المرفقين بقوة حتى الإقفال.',
        'اخفض الدمبلين بسلاسة إلى مستوى الكتفين.',
      ],
    ),
    ExerciseDetail(
      id: 9006,
      name: 'Dumbbell Bicep Curl',
      nameAr: 'ثني المرفق بالدمبل للبايسبس',
      muscleGroup: 'biceps',
      equipment: 'dumbbell',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['biceps'],
      secondaryMuscles: <String>['forearms'],
      instructions: <String>[
        'Stand holding a dumbbell in each hand at arm\'s length with elbows close to your torso.',
        'Curl the weights up while keeping your upper arms stationary and squeeze your biceps at the top.',
        'Lower the dumbbells back down under control.',
      ],
      instructionsAr: <String>[
        'قف وذراعاك ممدودتان، وأمسك دمبلًا في كل يد مع إبقاء المرفقين قريبين من الجذع.',
        'اثنِ المرفقين لرفع الدمبلين مع تثبيت العضدين، وشدّ عضلتي البايسبس عند أعلى الحركة.',
        'اخفض الدمبلين من جديد بتحكّم.',
      ],
    ),
    ExerciseDetail(
      id: 9007,
      name: 'Triceps Pushdown',
      nameAr: 'دفع الكابل للأسفل للترايسبس',
      muscleGroup: 'triceps',
      equipment: 'cable',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['triceps'],
      secondaryMuscles: <String>[],
      instructions: <String>[
        'Attach a straight or angled bar to a high pulley and grip it with palms facing down.',
        'Keep your elbows tucked at your sides and press the bar down until your arms are fully extended.',
        'Slowly raise the bar back to chest height.',
      ],
      instructionsAr: <String>[
        'ثبّت مقبضًا مستقيمًا أو مائلًا في بكرة علوية، وأمسكه وراحتا يديك متجهتان إلى الأسفل.',
        'أبقِ مرفقيك بمحاذاة جانبيك وادفع المقبض إلى الأسفل حتى تمتد ذراعاك بالكامل.',
        'أعد المقبض ببطء إلى مستوى الصدر.',
      ],
    ),
    ExerciseDetail(
      id: 9008,
      name: 'Bent Over Barbell Row',
      nameAr: 'تجديف بالبار مع انحناء الجذع',
      muscleGroup: 'middle back',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'strength',
      primaryMuscles: <String>['middle back', 'lats'],
      secondaryMuscles: <String>['biceps', 'shoulders'],
      instructions: <String>[
        'Hinge at the hips with a slight bend in your knees and keep your back flat.',
        'Pull the barbell toward your lower ribs while squeezing your shoulder blades together.',
        'Lower the bar smoothly with full control.',
      ],
      instructionsAr: <String>[
        'اثنِ الوركين وأمل جذعك إلى الأمام مع ثني الركبتين قليلًا وإبقاء الظهر مستقيمًا.',
        'اسحب البار نحو أسفل أضلاعك مع تقريب لوحي الكتف.',
        'اخفض البار بسلاسة وتحكّم.',
      ],
    ),
    ExerciseDetail(
      id: 9009,
      name: 'Leg Press',
      nameAr: 'ضغط الأرجل على الجهاز',
      muscleGroup: 'quadriceps',
      equipment: 'machine',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['quadriceps'],
      secondaryMuscles: <String>['glutes', 'hamstrings'],
      instructions: <String>[
        'Place your feet shoulder-width apart on the sled platform and release the safety catches.',
        'Lower the platform slowly until your knees reach about a 90-degree angle.',
        'Push through your heels back to the starting position without locking your knees.',
      ],
      instructionsAr: <String>[
        'ضع قدميك على المنصّة بعرض الكتفين وحرّر أقفال الأمان.',
        'اخفض المنصّة ببطء حتى تصل ركبتاك إلى زاوية تقارب 90 درجة.',
        'ادفع بكعبيك لتعود إلى وضع البداية وتجنّب إقفال الركبتين.',
      ],
    ),
    ExerciseDetail(
      id: 9010,
      name: 'Romanian Deadlift',
      nameAr: 'رفعة ميتة رومانية',
      muscleGroup: 'hamstrings',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'strength',
      primaryMuscles: <String>['hamstrings'],
      secondaryMuscles: <String>['glutes', 'lower back'],
      instructions: <String>[
        'Hold a barbell at hip level with a slight knee bend.',
        'Push your hips straight back while lowering the bar along your thighs until you feel a stretch in your hamstrings.',
        'Drive your hips forward to return to standing.',
      ],
      instructionsAr: <String>[
        'أمسك البار عند مستوى الوركين مع ثني الركبتين قليلًا.',
        'ادفع وركيك إلى الخلف واخفض البار بمحاذاة فخذيك حتى تشعر بتمدد عضلات الفخذ الخلفية.',
        'ادفع وركيك إلى الأمام للعودة إلى الوقوف.',
      ],
    ),
    ExerciseDetail(
      id: 9011,
      name: 'Barbell Hip Thrust',
      nameAr: 'دفع الوركين بالبار',
      muscleGroup: 'glutes',
      equipment: 'barbell',
      level: 'intermediate',
      category: 'strength',
      primaryMuscles: <String>['glutes'],
      secondaryMuscles: <String>['hamstrings'],
      instructions: <String>[
        'Rest your upper back against a bench with a padded barbell across your hips.',
        'Drive through your heels to lift your hips until your torso is parallel to the floor.',
        'Pause and squeeze your glutes at the top before lowering under control.',
      ],
      instructionsAr: <String>[
        'أسند أعلى ظهرك إلى بنش وضع البار المبطن فوق وركيك.',
        'ادفع بكعبيك لرفع وركيك حتى يصبح جذعك موازيًا للأرض.',
        'توقّف عند أعلى الحركة وشدّ عضلات الأرداف، ثم انزل بتحكّم.',
      ],
    ),
    ExerciseDetail(
      id: 9012,
      name: 'Plank',
      nameAr: 'بلانك على الساعدين',
      muscleGroup: 'abdominals',
      equipment: 'body only',
      level: 'beginner',
      category: 'strength',
      primaryMuscles: <String>['abdominals'],
      secondaryMuscles: <String>['shoulders'],
      instructions: <String>[
        'Position your forearms on the floor with elbows aligned under your shoulders.',
        'Brace your core and glutes so your body forms a straight line from head to heels.',
        'Hold steadily while breathing rhythmically.',
      ],
      instructionsAr: <String>[
        'ضع ساعديك على الأرض واجعل مرفقيك مباشرة تحت كتفيك.',
        'شدّ عضلات الجذع والأرداف حتى يشكّل جسمك خطًا مستقيمًا من الرأس إلى الكعبين.',
        'اثبت في هذا الوضع وتنفس بانتظام.',
      ],
    ),
  ];

  static List<Exercise> searchExercises({
    String? q,
    String? muscle,
    String? equipment,
    int limit = 50,
    int offset = 0,
  }) {
    final query = (q ?? '').trim().toLowerCase();
    final muscleFilter = muscle?.trim().toLowerCase();
    final equipmentFilter = equipment?.trim().toLowerCase();

    final filtered = exerciseDetails
        .where((ex) {
          if (query.isNotEmpty &&
              !ex.name.toLowerCase().contains(query) &&
              !(ex.nameAr?.contains(query) ?? false)) {
            return false;
          }
          if (muscleFilter != null &&
              muscleFilter.isNotEmpty &&
              ex.muscleGroup.toLowerCase() != muscleFilter) {
            return false;
          }
          if (equipmentFilter != null &&
              equipmentFilter.isNotEmpty &&
              (ex.equipment ?? '').toLowerCase() != equipmentFilter) {
            return false;
          }
          return true;
        })
        .map(
          (d) => Exercise(
            id: d.id,
            name: d.name,
            nameAr: d.nameAr,
            muscleGroup: d.muscleGroup,
            equipment: d.equipment,
            level: d.level,
            category: d.category,
            thumbnailUrl: d.thumbnailUrl,
          ),
        )
        .toList(growable: false);

    if (offset >= filtered.length) {
      return const <Exercise>[];
    }
    final end = (offset + limit).clamp(0, filtered.length);
    return filtered.sublist(offset, end);
  }

  static ExerciseDetail? findExerciseDetailById(int id) {
    for (final detail in exerciseDetails) {
      if (detail.id == id) return detail;
    }
    return null;
  }
}
