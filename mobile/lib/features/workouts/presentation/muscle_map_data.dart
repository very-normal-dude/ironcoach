import 'dart:math' as math;

/// All 12 interactive muscle groups supported by the 3D-style anatomical map.
enum BodyMuscleGroup {
  chest,
  shoulders,
  biceps,
  triceps,
  forearms,
  abs,
  upperBack,
  lowerBack,
  quads,
  hamstrings,
  glutes,
  calves,
}

/// Major anatomical joints rendered when "Show Joints" is enabled.
enum BodyJoint {
  shoulders,
  elbows,
  wrists,
  spine,
  hips,
  knees,
  ankles,
}

/// Rich bilingual metadata & API mapping for each [BodyMuscleGroup].
class MuscleGroupInfo {
  const MuscleGroupInfo({
    required this.group,
    required this.nameEn,
    required this.nameAr,
    required this.primaryApiKey,
    required this.matchingApiKeys,
    required this.primaryMusclesEn,
    required this.primaryMusclesAr,
    required this.secondaryMusclesEn,
    required this.secondaryMusclesAr,
    required this.involvedJoints,
    required this.preferredAngleRad,
  });

  final BodyMuscleGroup group;
  final String nameEn;
  final String nameAr;
  final String primaryApiKey;
  final List<String> matchingApiKeys;
  final List<String> primaryMusclesEn;
  final List<String> primaryMusclesAr;
  final List<String> secondaryMusclesEn;
  final List<String> secondaryMusclesAr;
  final List<BodyJoint> involvedJoints;

  /// `0.0` faces Front, `math.pi` faces Back.
  final double preferredAngleRad;

  bool get isBackPrimary => preferredAngleRad > 1.5;

  String name({required bool isArabic}) => isArabic ? nameAr : nameEn;
  List<String> primaryMuscles({required bool isArabic}) =>
      isArabic ? primaryMusclesAr : primaryMusclesEn;
  List<String> secondaryMuscles({required bool isArabic}) =>
      isArabic ? secondaryMusclesAr : secondaryMusclesEn;
}

abstract final class MuscleMapCatalog {
  static const Map<BodyMuscleGroup, MuscleGroupInfo> infoByGroup =
      <BodyMuscleGroup, MuscleGroupInfo>{
        BodyMuscleGroup.chest: MuscleGroupInfo(
          group: BodyMuscleGroup.chest,
          nameEn: 'Chest',
          nameAr: 'الصدر',
          primaryApiKey: 'chest',
          matchingApiKeys: <String>['chest'],
          primaryMusclesEn: <String>['Pectoralis Major', 'Pectoralis Minor'],
          primaryMusclesAr: <String>['الصدرية الكبرى', 'الصدرية الصغرى'],
          secondaryMusclesEn: <String>['Anterior Deltoids', 'Triceps'],
          secondaryMusclesAr: <String>['الأكتاف الأمامية', 'الترايسبس'],
          involvedJoints: <BodyJoint>[BodyJoint.shoulders, BodyJoint.elbows],
          preferredAngleRad: 0.0,
        ),
        BodyMuscleGroup.shoulders: MuscleGroupInfo(
          group: BodyMuscleGroup.shoulders,
          nameEn: 'Shoulders',
          nameAr: 'الأكتاف',
          primaryApiKey: 'shoulders',
          matchingApiKeys: <String>['shoulders'],
          primaryMusclesEn: <String>[
            'Anterior Deltoid',
            'Lateral Deltoid',
            'Posterior Deltoid',
          ],
          primaryMusclesAr: <String>[
            'الكتف الأمامي',
            'الكتف الجانبي',
            'الكتف الخلفي',
          ],
          secondaryMusclesEn: <String>['Trapezius', 'Triceps'],
          secondaryMusclesAr: <String>['الترابيس', 'الترايسبس'],
          involvedJoints: <BodyJoint>[BodyJoint.shoulders, BodyJoint.elbows],
          preferredAngleRad: 0.28,
        ),
        BodyMuscleGroup.biceps: MuscleGroupInfo(
          group: BodyMuscleGroup.biceps,
          nameEn: 'Biceps',
          nameAr: 'البايسبس',
          primaryApiKey: 'biceps',
          matchingApiKeys: <String>['biceps'],
          primaryMusclesEn: <String>['Biceps Brachii', 'Brachialis'],
          primaryMusclesAr: <String>['العضلة ذات الرأسين', 'العضدية'],
          secondaryMusclesEn: <String>['Forearms', 'Anterior Deltoids'],
          secondaryMusclesAr: <String>['السواعد', 'الأكتاف الأمامية'],
          involvedJoints: <BodyJoint>[
            BodyJoint.elbows,
            BodyJoint.shoulders,
            BodyJoint.wrists,
          ],
          preferredAngleRad: 0.0,
        ),
        BodyMuscleGroup.triceps: MuscleGroupInfo(
          group: BodyMuscleGroup.triceps,
          nameEn: 'Triceps',
          nameAr: 'الترايسبس',
          primaryApiKey: 'triceps',
          matchingApiKeys: <String>['triceps'],
          primaryMusclesEn: <String>[
            'Triceps Long Head',
            'Lateral & Medial Heads',
          ],
          primaryMusclesAr: <String>[
            'الرأس الطويل للترايسبس',
            'الرأس الجانبي والإنسي',
          ],
          secondaryMusclesEn: <String>['Posterior Deltoids', 'Anconeus'],
          secondaryMusclesAr: <String>['الكتف الخلفي', 'عضلة المرفق'],
          involvedJoints: <BodyJoint>[BodyJoint.elbows, BodyJoint.shoulders],
          preferredAngleRad: math.pi,
        ),
        BodyMuscleGroup.forearms: MuscleGroupInfo(
          group: BodyMuscleGroup.forearms,
          nameEn: 'Forearms',
          nameAr: 'السواعد',
          primaryApiKey: 'forearms',
          matchingApiKeys: <String>['forearms'],
          primaryMusclesEn: <String>[
            'Brachioradialis',
            'Wrist Flexors & Extensors',
          ],
          primaryMusclesAr: <String>[
            'العضدية الكعبرية',
            'قابضات وباسطات الرسغ',
          ],
          secondaryMusclesEn: <String>['Biceps'],
          secondaryMusclesAr: <String>['البايسبس'],
          involvedJoints: <BodyJoint>[BodyJoint.wrists, BodyJoint.elbows],
          preferredAngleRad: 0.0,
        ),
        BodyMuscleGroup.abs: MuscleGroupInfo(
          group: BodyMuscleGroup.abs,
          nameEn: 'Abs & Core',
          nameAr: 'البطن والوسط',
          primaryApiKey: 'abdominals',
          matchingApiKeys: <String>['abdominals'],
          primaryMusclesEn: <String>[
            'Rectus Abdominis',
            'Obliques',
            'Transverse Abdominis',
          ],
          primaryMusclesAr: <String>[
            'عضلات البطن المستقيمة',
            'الخواصر',
            'البطن العميقة',
          ],
          secondaryMusclesEn: <String>['Hip Flexors', 'Lower Back'],
          secondaryMusclesAr: <String>['ثانيات الورك', 'أسفل الظهر'],
          involvedJoints: <BodyJoint>[BodyJoint.spine, BodyJoint.hips],
          preferredAngleRad: 0.0,
        ),
        BodyMuscleGroup.upperBack: MuscleGroupInfo(
          group: BodyMuscleGroup.upperBack,
          nameEn: 'Upper Back & Lats',
          nameAr: 'أعلى الظهر واللاتس',
          primaryApiKey: 'lats',
          matchingApiKeys: <String>['lats', 'middle back', 'traps'],
          primaryMusclesEn: <String>[
            'Latissimus Dorsi',
            'Rhomboids',
            'Trapezius',
          ],
          primaryMusclesAr: <String>['المجنص (اللاتس)', 'المعينية', 'الترابيس'],
          secondaryMusclesEn: <String>['Rear Deltoids', 'Biceps'],
          secondaryMusclesAr: <String>['الكتف الخلفي', 'البايسبس'],
          involvedJoints: <BodyJoint>[
            BodyJoint.shoulders,
            BodyJoint.elbows,
            BodyJoint.spine,
          ],
          preferredAngleRad: math.pi,
        ),
        BodyMuscleGroup.lowerBack: MuscleGroupInfo(
          group: BodyMuscleGroup.lowerBack,
          nameEn: 'Lower Back',
          nameAr: 'أسفل الظهر',
          primaryApiKey: 'lower back',
          matchingApiKeys: <String>['lower back', 'middle back'],
          primaryMusclesEn: <String>['Erector Spinae', 'Multifidus'],
          primaryMusclesAr: <String>['ناصبة الفقار', 'عضلات العمود الفقري'],
          secondaryMusclesEn: <String>['Glutes', 'Hamstrings'],
          secondaryMusclesAr: <String>['الأرداف', 'الفخذ الخلفي'],
          involvedJoints: <BodyJoint>[BodyJoint.spine, BodyJoint.hips],
          preferredAngleRad: math.pi,
        ),
        BodyMuscleGroup.quads: MuscleGroupInfo(
          group: BodyMuscleGroup.quads,
          nameEn: 'Quadriceps',
          nameAr: 'الفخذ الأمامي',
          primaryApiKey: 'quadriceps',
          matchingApiKeys: <String>['quadriceps'],
          primaryMusclesEn: <String>[
            'Rectus Femoris',
            'Vastus Lateralis',
            'Vastus Medialis',
          ],
          primaryMusclesAr: <String>[
            'المستقيمة الفخذية',
            'المتسعة الوحشية',
            'المتسعة الإنسية',
          ],
          secondaryMusclesEn: <String>['Glutes', 'Core'],
          secondaryMusclesAr: <String>['الأرداف', 'الجذع'],
          involvedJoints: <BodyJoint>[BodyJoint.knees, BodyJoint.hips],
          preferredAngleRad: 0.0,
        ),
        BodyMuscleGroup.hamstrings: MuscleGroupInfo(
          group: BodyMuscleGroup.hamstrings,
          nameEn: 'Hamstrings',
          nameAr: 'الفخذ الخلفي',
          primaryApiKey: 'hamstrings',
          matchingApiKeys: <String>['hamstrings'],
          primaryMusclesEn: <String>[
            'Biceps Femoris',
            'Semitendinosus',
            'Semimembranosus',
          ],
          primaryMusclesAr: <String>[
            'ذات الرأسين الفخذية',
            'نصف الوترية',
            'نصف الغشائية',
          ],
          secondaryMusclesEn: <String>['Glutes', 'Lower Back'],
          secondaryMusclesAr: <String>['الأرداف', 'أسفل الظهر'],
          involvedJoints: <BodyJoint>[BodyJoint.hips, BodyJoint.knees],
          preferredAngleRad: math.pi,
        ),
        BodyMuscleGroup.glutes: MuscleGroupInfo(
          group: BodyMuscleGroup.glutes,
          nameEn: 'Glutes',
          nameAr: 'الأرداف',
          primaryApiKey: 'glutes',
          matchingApiKeys: <String>['glutes'],
          primaryMusclesEn: <String>['Gluteus Maximus', 'Gluteus Medius'],
          primaryMusclesAr: <String>['الألوية الكبرى', 'الألوية الوسطى'],
          secondaryMusclesEn: <String>['Hamstrings', 'Quadriceps'],
          secondaryMusclesAr: <String>['الفخذ الخلفي', 'الفخذ الأمامي'],
          involvedJoints: <BodyJoint>[BodyJoint.hips, BodyJoint.knees],
          preferredAngleRad: math.pi,
        ),
        BodyMuscleGroup.calves: MuscleGroupInfo(
          group: BodyMuscleGroup.calves,
          nameEn: 'Calves',
          nameAr: 'السمانة',
          primaryApiKey: 'calves',
          matchingApiKeys: <String>['calves'],
          primaryMusclesEn: <String>['Gastrocnemius', 'Soleus'],
          primaryMusclesAr: <String>['الساقية (التوأمية)', 'النعلية'],
          secondaryMusclesEn: <String>['Tibialis'],
          secondaryMusclesAr: <String>['الظنبوبية'],
          involvedJoints: <BodyJoint>[BodyJoint.ankles, BodyJoint.knees],
          preferredAngleRad: math.pi,
        ),
      };

  static MuscleGroupInfo info(BodyMuscleGroup group) => infoByGroup[group]!;

  static String jointLabel(BodyJoint joint, {required bool isArabic}) {
    return switch (joint) {
      BodyJoint.shoulders => isArabic ? 'الكتفان' : 'Shoulders',
      BodyJoint.elbows => isArabic ? 'المرفقان' : 'Elbows',
      BodyJoint.wrists => isArabic ? 'الرسغان' : 'Wrists',
      BodyJoint.spine => isArabic ? 'العمود الفقري' : 'Spine / Lumbar',
      BodyJoint.hips => isArabic ? 'الوركان' : 'Hips',
      BodyJoint.knees => isArabic ? 'الركبتان' : 'Knees',
      BodyJoint.ankles => isArabic ? 'الكاحلان' : 'Ankles',
    };
  }

  /// Maps an API/DB muscle string (e.g. `quadriceps`, `lats`, `chest`) to
  /// matching [BodyMuscleGroup] entries for anatomical SVG highlighting.
  static Set<BodyMuscleGroup> groupsForApiMuscle(String raw) {
    final key = raw.trim().toLowerCase();
    if (key.isEmpty) return const <BodyMuscleGroup>{};

    return switch (key) {
      'chest' ||
      'pectoralis major' ||
      'pectoralis minor' => const <BodyMuscleGroup>{BodyMuscleGroup.chest},
      'shoulders' ||
      'anterior deltoid' ||
      'anterior deltoids' ||
      'lateral deltoid' ||
      'posterior deltoid' ||
      'posterior deltoids' ||
      'rear deltoids' ||
      'deltoids' => const <BodyMuscleGroup>{BodyMuscleGroup.shoulders},
      'biceps' ||
      'biceps brachii' ||
      'brachialis' => const <BodyMuscleGroup>{BodyMuscleGroup.biceps},
      'triceps' ||
      'triceps long head' ||
      'lateral & medial heads' ||
      'anconeus' => const <BodyMuscleGroup>{BodyMuscleGroup.triceps},
      'forearms' ||
      'brachioradialis' ||
      'wrist flexors & extensors' => const <BodyMuscleGroup>{
        BodyMuscleGroup.forearms,
      },
      'abdominals' ||
      'abs' ||
      'core' ||
      'rectus abdominis' ||
      'obliques' ||
      'transverse abdominis' => const <BodyMuscleGroup>{BodyMuscleGroup.abs},
      'lats' ||
      'latissimus dorsi' ||
      'middle back' ||
      'rhomboids' ||
      'traps' ||
      'trapezius' ||
      'neck' => const <BodyMuscleGroup>{BodyMuscleGroup.upperBack},
      'lower back' ||
      'erector spinae' ||
      'multifidus' => const <BodyMuscleGroup>{BodyMuscleGroup.lowerBack},
      'quadriceps' ||
      'quads' ||
      'adductors' ||
      'rectus femoris' ||
      'vastus lateralis' ||
      'vastus medialis' => const <BodyMuscleGroup>{BodyMuscleGroup.quads},
      'hamstrings' ||
      'biceps femoris' ||
      'semitendinosus' ||
      'semimembranosus' => const <BodyMuscleGroup>{BodyMuscleGroup.hamstrings},
      'glutes' ||
      'abductors' ||
      'gluteus maximus' ||
      'gluteus medius' ||
      'hip flexors' => const <BodyMuscleGroup>{BodyMuscleGroup.glutes},
      'calves' ||
      'gastrocnemius' ||
      'soleus' ||
      'tibialis' => const <BodyMuscleGroup>{BodyMuscleGroup.calves},
      _ => _fuzzyMuscleLookup(key),
    };
  }

  static Set<BodyMuscleGroup> _fuzzyMuscleLookup(String key) {
    final result = <BodyMuscleGroup>{};
    if (key.contains('chest') || key.contains('pec')) {
      result.add(BodyMuscleGroup.chest);
    }
    if (key.contains('delt') || key.contains('shoulder')) {
      result.add(BodyMuscleGroup.shoulders);
    }
    if (key.contains('bicep') && !key.contains('femoris')) {
      result.add(BodyMuscleGroup.biceps);
    }
    if (key.contains('tricep')) {
      result.add(BodyMuscleGroup.triceps);
    }
    if (key.contains('forearm')) {
      result.add(BodyMuscleGroup.forearms);
    }
    if (key.contains('abdom') || key.contains('core') || key.contains('obliq')) {
      result.add(BodyMuscleGroup.abs);
    }
    if (key.contains('lat') ||
        key.contains('trap') ||
        key.contains('middle back') ||
        key.contains('upper back')) {
      result.add(BodyMuscleGroup.upperBack);
    }
    if (key.contains('lower back') || key.contains('erector')) {
      result.add(BodyMuscleGroup.lowerBack);
    }
    if (key.contains('quad') || key.contains('vastus')) {
      result.add(BodyMuscleGroup.quads);
    }
    if (key.contains('hamstring') || key.contains('biceps femoris')) {
      result.add(BodyMuscleGroup.hamstrings);
    }
    if (key.contains('glute')) {
      result.add(BodyMuscleGroup.glutes);
    }
    if (key.contains('calf') || key.contains('calves') || key.contains('soleus')) {
      result.add(BodyMuscleGroup.calves);
    }
    return result;
  }

  /// Computes primary & secondary [BodyMuscleGroup] sets from a list of API
  /// muscle group keys (e.g. exercises in a routine/template).
  static ({Set<BodyMuscleGroup> primary, Set<BodyMuscleGroup> secondary})
  musclesForApiKeys(Iterable<String> primaryApiKeys) {
    final primary = <BodyMuscleGroup>{};
    final secondary = <BodyMuscleGroup>{};
    for (final raw in primaryApiKeys) {
      primary.addAll(groupsForApiMuscle(raw));
    }
    for (final group in primary) {
      for (final raw in info(group).secondaryMusclesEn) {
        secondary.addAll(groupsForApiMuscle(raw));
      }
    }
    secondary.removeAll(primary);
    return (primary: primary, secondary: secondary);
  }
}
