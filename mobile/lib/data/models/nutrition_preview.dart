class NutritionPreview {
  const NutritionPreview({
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
    String? period,
    String? adaptiveCode,
    int? adaptiveKcal,
  }) => NutritionPreview(
    period: period,
    adaptiveCode: adaptiveCode,
    adaptiveKcal: adaptiveKcal,
    status: json['status'] as String,
    ruleCode: json['rule_code'] as String,
    maintenanceKcalPerDay: json['estimated_maintenance_kcal_per_day'] as int?,
    modelRmseKcalPerDay: json['model_rmse_kcal_per_day'] as int?,
  );

  final String? period;
  final String? adaptiveCode;
  final int? adaptiveKcal;
  final String status;
  final String ruleCode;
  final int? maintenanceKcalPerDay;
  final int? modelRmseKcalPerDay;
}
