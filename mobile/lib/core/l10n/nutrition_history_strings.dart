import 'app_strings.dart';

extension NutritionHistoryStrings on AppStrings {
  String _history(String en, String ar) => isArabic ? ar : en;

  String get mealLogCompleteness =>
      _history('Daily log status', 'حالة سجل الطعام اليومي');
  String completenessLabel(String status) => switch (status) {
    'complete' => _history('Complete', 'مكتمل'),
    'incomplete' => _history('Incomplete', 'غير مكتمل'),
    _ => _history('Unknown', 'غير محدّد'),
  };
  String get changeMealStatus => _history('Change status', 'تغيير الحالة');
  String get confirmMealsTitle =>
      _history('Confirm the full day?', 'تأكيد سجل اليوم كاملًا؟');
  String get confirmMealsBody => _history(
    'I logged all food and drinks with calories for this date. Editing the log will clear this confirmation.',
    'سجّلت كل الأطعمة والمشروبات التي تحتوي على سعرات لهذا التاريخ. تعديل السجل يلغي هذا التأكيد.',
  );
  String get confirmMeals => _history('Confirm complete', 'تأكيد الاكتمال');
  String get mealsChanged => _history(
    'The meal log changed. Review it and try again.',
    'تغيّر سجل الطعام. راجعه وحاول مجددًا.',
  );
  String get noMealData =>
      _history('No meals recorded', 'لا توجد وجبات مسجّلة');
  String get historyReadiness =>
      _history('Check history coverage', 'تحقّق من اكتمال البيانات السابقة');
  String readinessCoverage(
    int weights,
    int complete,
    int incomplete,
    int unknown,
  ) => _history(
    'Last 28 finished days\nWeight recorded: $weights days\nFood logs: $complete complete, $incomplete incomplete, $unknown unknown',
    'آخر 28 يومًا منتهية\nسُجّل الوزن في $weights يومًا\nسجلات الطعام: $complete مكتملة، $incomplete غير مكتملة، $unknown غير محدّدة',
  );
  String readinessRule(String code) => switch (code) {
    'WEIGHT_COVERAGE_REQUIRED' => _history(
      'More dated weight measurements are needed across all four weeks.',
      'نحتاج إلى قياسات وزن مؤرّخة أكثر على امتداد الأسابيع الأربعة.',
    ),
    'COMPLETE_INTAKE_COVERAGE_REQUIRED' => _history(
      'More confirmed full-day food logs are needed across all four weeks.',
      'نحتاج إلى سجلات طعام يومية مكتملة ومؤكّدة أكثر على امتداد الأسابيع الأربعة.',
    ),
    'HISTORY_COVERAGE_MET' => _history(
      'Your history meets the coverage requirements.',
      'بياناتك السابقة تستوفي متطلبات التغطية.',
    ),
    _ => _history(
      'Coverage status unavailable.',
      'حالة اكتمال البيانات غير متاحة.',
    ),
  };
  String get syncWeightHistory =>
      _history('Sync weight history', 'مزامنة سجل الوزن');
  String get syncWeightHistoryBody => _history(
    'Send weight records saved on this device to your current account?',
    'هل تريد إرسال قياسات الوزن المحفوظة على هذا الجهاز إلى حسابك الحالي؟',
  );
  String get weightSavedOnDevice => _history(
    'Saved on this device. Waiting to sync.',
    'حُفظ على هذا الجهاز بانتظار المزامنة.',
  );
  String get weightHistorySyncError => _history(
    'Weight history could not sync. Try again.',
    'تعذّرت مزامنة سجل الوزن. حاول مجددًا.',
  );
  String get editWeight => _history('Edit weight', 'تعديل الوزن');
  String get showWeightHistory =>
      _history('Show all measurements', 'عرض جميع القياسات');
  String get hideWeightHistory =>
      _history('Show recent measurements', 'عرض القياسات الأخيرة');
}
