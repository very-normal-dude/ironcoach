class MacroReading {
  const MacroReading(
    this.low,
    this.high,
    this.example,
    this.median,
    this.pattern,
  );
  final num low, high, example;
  final num? median;
  final String? pattern;
}

class MacroPreview {
  const MacroPreview(
    this.code,
    this.source,
    this.energy,
    this.historyCode,
    this.days,
    this.readings,
  );
  final String code;
  final String? source, historyCode;
  final int? energy;
  final int days;
  final Map<String, MacroReading> readings;

  factory MacroPreview.fromJson(Map<String, dynamic> json) {
    final code = json['rule_code'] as String;
    final balance = json['balance'] as Map<String, dynamic>?;
    final readings = <String, MacroReading>{};
    if (json['rule_version'] == '0.4.0' &&
        json['uncertainty'] == 'limited' &&
        const {'initial', 'adaptive'}.contains(json['source'])) {
      for (final key in ['protein_g', 'carbs_g', 'fat_g']) {
        final range = json['ranges'][key] as Map<String, dynamic>;
        final observation = balance?['nutrients'][key];
        readings[key] = MacroReading(
          range['low'] as num,
          range['high'] as num,
          range['example'] as num,
          observation?['median_g'] as num?,
          observation?['pattern'] as String?,
        );
      }
    }
    return MacroPreview(
      code,
      json['source'] as String?,
      json['energy_kcal'] as int?,
      balance?['rule_code'] as String?,
      balance?['usable_days'] as int? ?? 0,
      readings,
    );
  }
}

class SavedNutrition {
  SavedNutrition.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      savedAt = DateTime.parse(json['created_at'] as String).toLocal(),
      previewedAt = DateTime.parse(json['previewed_at'] as String).toLocal(),
      feedback = json['feedback'] as String?,
      snapshot = json['snapshot'] as Map<String, dynamic>;

  final int id;
  final DateTime savedAt, previewedAt;
  final String? feedback;
  final Map<String, dynamic> snapshot;
}

class NutritionPreview {
  const NutritionPreview({
    this.receipt,
    this.macros,
    this.period,
    this.adaptiveCode,
    this.adaptiveKcal,
    required this.status,
    required this.ruleCode,
    required this.maintenanceKcalPerDay,
    required this.modelRmseKcalPerDay,
  });

  factory NutritionPreview.fromJson(
    Map<String, dynamic> json, {
    String? receipt,
    MacroPreview? macros,
    String? period,
    String? adaptiveCode,
    int? adaptiveKcal,
  }) => NutritionPreview(
    receipt: receipt,
    macros: macros,
    period: period,
    adaptiveCode: adaptiveCode,
    adaptiveKcal: adaptiveKcal,
    status: json['status'] as String,
    ruleCode: json['rule_code'] as String,
    maintenanceKcalPerDay: json['estimated_maintenance_kcal_per_day'] as int?,
    modelRmseKcalPerDay: json['model_rmse_kcal_per_day'] as int?,
  );

  final String? receipt;
  final MacroPreview? macros;
  final String? period;
  final String? adaptiveCode;
  final int? adaptiveKcal;
  final String status;
  final String ruleCode;
  final int? maintenanceKcalPerDay;
  final int? modelRmseKcalPerDay;
}
