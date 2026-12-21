abstract final class MetricLimits {
  static const minWeight = 25.0;
  static const maxWeight = 350.0;
  static const minHeight = 100.0;
  static const maxHeight = 250.0;

  static bool bodyWeight(double? value) =>
      value != null && value >= minWeight && value <= maxWeight;
  static bool height(double? value) =>
      value != null && value >= minHeight && value <= maxHeight;
  static bool load(double? value) =>
      value != null && value > 0 && value <= 1000;

  static bool consistentEnergy(
    double kcal,
    double protein,
    double carbs,
    double fat,
  ) {
    final expected = 4 * (protein + carbs) + 9 * fat;
    return (kcal != 0 || expected == 0) &&
        (kcal - expected).abs() <=
            (expected * 0.25).clamp(10.0, double.infinity);
  }
}
