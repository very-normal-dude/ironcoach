/// Single locally stored body weight measurement (`YYYY-MM-DD`, `weight_kg`).
class BodyWeightEntry {
  const BodyWeightEntry({
    required this.id,
    required this.date,
    required this.weightKg,
  });

  final String id;
  final String date;
  final double weightKg;

  factory BodyWeightEntry.fromJson(Map<String, dynamic> json) {
    return BodyWeightEntry(
      id: (json['id'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      weightKg: (json['weight_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'id': id, 'date': date, 'weight_kg': weightKg};
  }
}
