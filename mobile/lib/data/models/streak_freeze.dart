/// A local calendar date represented at UTC midnight so arithmetic always
/// advances by whole dates, even across daylight saving changes.
DateTime streakDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

String streakDateKey(DateTime date) => date.toIso8601String().substring(0, 10);

class StreakFreeze {
  const StreakFreeze({this.days = 1, this.start, this.history = const {}})
    : assert(days >= 1 && days <= maxDays);

  static const maxDays = 30;
  final int days;
  final DateTime? start;
  final Set<String> history;

  int remaining(DateTime date) {
    if (start == null) return 0;
    final elapsed = streakDate(date).difference(start!).inDays;
    return elapsed >= 0 && elapsed < days ? days - elapsed : 0;
  }

  Set<String> get protectedDates => {
    ...history,
    if (start != null)
      for (var i = 0; i < days; i++)
        streakDateKey(start!.add(Duration(days: i))),
  };

  // Keep completed dates within the activity window when a freeze ends or
  // is cancelled. Only today and upcoming days can lose their protection.
  StreakFreeze toggle(bool enabled, DateTime date) {
    final today = streakDate(date);
    final oldest = streakDateKey(today.subtract(const Duration(days: 365)));
    final key = streakDateKey(today);
    return StreakFreeze(
      days: days,
      start: enabled ? today : null,
      history: {
        for (final day in protectedDates)
          if (day.compareTo(oldest) >= 0 && day.compareTo(key) < 0) day,
      },
    );
  }

  StreakFreeze resize(int value, DateTime date) {
    final left = remaining(date);
    final current = left == 0 ? toggle(false, date) : this;
    return StreakFreeze(
      days: value.clamp(left == 0 ? 1 : days - left + 1, maxDays),
      start: current.start,
      history: current.history,
    );
  }

  factory StreakFreeze.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final rawStart = json['start'];
    final parsed = rawStart is String ? DateTime.tryParse(rawStart) : null;
    final history = json['history'];
    return StreakFreeze(
      days: rawDays is int ? rawDays.clamp(1, maxDays) : 1,
      start: parsed != null && streakDateKey(parsed) == rawStart
          ? streakDate(parsed)
          : null,
      history: history is List ? history.whereType<String>().toSet() : const {},
    );
  }

  Map<String, dynamic> toJson() => {
    'days': days,
    if (start != null) 'start': streakDateKey(start!),
    'history': history.toList(),
  };
}
