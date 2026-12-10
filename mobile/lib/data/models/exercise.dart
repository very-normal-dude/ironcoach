typedef ExerciseNames = ({String name, String? nameAr});

extension LocalizedExerciseNames on ExerciseNames {
  String localizedName(bool arabic) => arabic ? nameAr ?? name : name;
}

/// Short exercise model returned by `GET /exercises`.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    this.nameAr,
    required this.muscleGroup,
    this.equipment,
    this.level,
    this.category,
    this.thumbnailUrl,
  });

  final int id;
  final String name;
  final String? nameAr;

  String localizedName(bool arabic) => arabic ? nameAr ?? name : name;
  final String muscleGroup;
  final String? equipment;
  final String? level;
  final String? category;
  final String? thumbnailUrl;

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      nameAr: json['name_ar'] as String?,
      muscleGroup: json['muscle_group'] as String,
      equipment: json['equipment'] as String?,
      level: json['level'] as String?,
      category: json['category'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'name_ar': nameAr,
      'muscle_group': muscleGroup,
      'equipment': equipment,
      'level': level,
      'category': category,
      'thumbnail_url': thumbnailUrl,
    };
  }
}

/// Full exercise detail returned by `GET /exercises/{exercise_id}`.
class ExerciseDetail {
  const ExerciseDetail({
    required this.id,
    required this.name,
    this.nameAr,
    required this.muscleGroup,
    this.equipment,
    this.level,
    this.category,
    this.sourceId,
    this.primaryMuscles = const <String>[],
    this.secondaryMuscles = const <String>[],
    this.instructions = const <String>[],
    this.instructionsAr = const <String>[],
    this.thumbnailUrl,
    this.imageUrls = const <String>[],
  });

  final int id;
  final String name;
  final String? nameAr;

  String localizedName(bool arabic) => arabic ? nameAr ?? name : name;
  final String muscleGroup;
  final String? equipment;
  final String? level;
  final String? category;
  final String? sourceId;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final List<String> instructionsAr;

  bool hasLocalizedInstructions(bool arabic) =>
      arabic &&
      instructionsAr.isNotEmpty &&
      instructionsAr.length == instructions.length;
  final String? thumbnailUrl;
  final List<String> imageUrls;

  factory ExerciseDetail.fromJson(Map<String, dynamic> json) {
    return ExerciseDetail(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      nameAr: json['name_ar'] as String?,
      muscleGroup: json['muscle_group'] as String,
      equipment: json['equipment'] as String?,
      level: json['level'] as String?,
      category: json['category'] as String?,
      sourceId: json['source_id'] as String?,
      primaryMuscles: _stringList(json['primary_muscles']),
      secondaryMuscles: _stringList(json['secondary_muscles']),
      instructions: _stringList(json['instructions']),
      instructionsAr: _stringList(json['instructions_ar']),
      thumbnailUrl: json['thumbnail_url'] as String?,
      imageUrls: _stringList(json['image_urls']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'name_ar': nameAr,
      'muscle_group': muscleGroup,
      'equipment': equipment,
      'level': level,
      'category': category,
      'source_id': sourceId,
      'primary_muscles': primaryMuscles,
      'secondary_muscles': secondaryMuscles,
      'instructions': instructions,
      'instructions_ar': instructionsAr,
      'thumbnail_url': thumbnailUrl,
      'image_urls': imageUrls,
    };
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).toList(growable: false);
    }
    return const <String>[];
  }
}
