class NutritionPreview {
  const NutritionPreview({
    required this.status,
    required this.ruleCode,
    required this.maintenanceKcalPerDay,
    required this.modelRmseKcalPerDay,
  });

  factory NutritionPreview.fromJson(Map<String, dynamic> json) =>
      NutritionPreview(
        status: json['status'] as String,
        ruleCode: json['rule_code'] as String,
        maintenanceKcalPerDay:
            json['estimated_maintenance_kcal_per_day'] as int?,
        modelRmseKcalPerDay: json['model_rmse_kcal_per_day'] as int?,
      );

  final String status;
  final String ruleCode;
  final int? maintenanceKcalPerDay;
  final int? modelRmseKcalPerDay;
}
