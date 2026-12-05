import 'app_strings.dart';

extension NutritionPreviewStrings on AppStrings {
  String _preview(String en, String ar) => isArabic ? ar : en;

  String get initialLabel =>
      _preview('Initial equation estimate', 'التقدير الأولي بالمعادلة');
  String get adaptiveLabel =>
      _preview('Preview using my logged history', 'عرض تقدير من سجلاتي');
  String get stableActivityQuestion => _preview(
    'Has your usual activity stayed similar throughout the past eight weeks?',
    'هل بقي نشاطك المعتاد متقارباً طوال الأسابيع الثمانية الماضية؟',
  );

  String adaptiveFeedback(String? code, String? kcal) => switch (code) {
    'STABLE_WEIGHT_ESTIMATE' when kcal != null => _preview(
      'Adaptive maintenance estimate: $kcal kcal/day. Confidence is limited because portions and weight can vary.',
      'تقدير الحفاظ على الوزن من سجلاتك: $kcal سعرة يومياً. الثقة محدودة بسبب تفاوت الحصص والوزن.',
    ),
    'ACTIVITY_UNCONFIRMED' => _preview(
      'Adaptive estimate unavailable. Activity changed or was unconfirmed.',
      'التقدير من السجلات غير متاح بسبب تغيّر النشاط أو عدم تأكيد استقراره.',
    ),
    'WEIGHT_COVERAGE' => _preview(
      'More dated weights are needed in the assessment period (at least three days each week).',
      'يلزم تسجيل الوزن في ثلاثة أيام على الأقل من كل أسبوع ضمن فترة التقييم.',
    ),
    'INTAKE_COVERAGE' => _preview(
      'All 28 days of the assessment period need confirmed, complete food logs.',
      'يلزم تأكيد اكتمال سجل الطعام لكل يوم من أيام فترة التقييم الثمانية والعشرين.',
    ),
    'WEIGHT_UNSTABLE' => _preview(
      'Weight was changing during the assessment period.',
      'كان الوزن يتغيّر خلال فترة التقييم.',
    ),
    'CURRENT_WEIGHT_MISMATCH' => _preview(
      'Current weight differs from the last week of the assessment period.',
      'يختلف الوزن الحالي عن الوزن خلال الأسبوع الأخير من فترة التقييم.',
    ),
    'INTAKE_INCONSISTENT' => _preview(
      'Logged intake varies too much or differs substantially from the equation estimate.',
      'يتفاوت المدخول المسجّل كثيراً أو يختلف بشكل كبير عن تقدير المعادلة.',
    ),
    _ => previewUnavailable,
  };

  String get previewTitle =>
      _preview('Maintenance calorie preview', 'تقدير سعرات الحفاظ على الوزن');
  String get previewIntro => _preview(
    'For ages 19 and up. Estimate the energy you use on a typical day. Your current target stays the same.',
    'للأعمار من 19 سنة فأكثر. قدّر الطاقة التي تستهلكها في يوم اعتيادي. يبقى هدفك الحالي كما هو.',
  );
  String get previewAge => _preview('Age (years)', 'العمر (بالسنوات)');
  String get previewHeight => _preview('Height (cm)', 'الطول (سم)');
  String get previewWeight =>
      _preview('Current weight (kg)', 'الوزن الحالي (كغ)');
  String get previewSex =>
      _preview('Sex category for the equation', 'فئة الجنس في المعادلة');
  String get previewFemale => _preview('Female', 'أنثى');
  String get previewMale => _preview('Male', 'ذكر');
  String get previewActivity =>
      _preview('Usual whole-day activity', 'مستوى النشاط المعتاد طوال اليوم');
  String get previewActivityHelp => _preview(
    'Include work, commuting, household tasks and exercise. Choose unsure if the examples do not fit your usual day.',
    'احسب العمل والتنقّل والأعمال المنزلية والتمارين. اختر غير متأكد إذا لم تناسب الأمثلة يومك المعتاد.',
  );
  String get previewInactive => _preview(
    'Inactive · mostly routine daily tasks',
    'قليل النشاط · أنشطة يومية اعتيادية غالبًا',
  );
  String get previewLowActive => _preview(
    'Low active · daily tasks plus brisk walking',
    'نشاط خفيف · مهام يومية مع مشي سريع',
  );
  String get previewActive => _preview(
    'Active · daily tasks plus sustained moderate activity',
    'نشط · مهام يومية مع نشاط متوسط متواصل',
  );
  String get previewVeryActive => _preview(
    'Very active · daily tasks plus prolonged vigorous activity',
    'نشط جدًا · مهام يومية مع نشاط شديد مطوّل',
  );
  String get previewHealthIntro => _preview(
    'Answer these questions to check whether the preview is suitable for you.',
    'أجب عن هذه الأسئلة لمعرفة مدى ملاءمة التقدير لك.',
  );
  String get previewPregnancy =>
      _preview('Are you pregnant or breastfeeding?', 'هل أنتِ حامل أو مرضعة؟');
  String get previewEatingDisorder => _preview(
    'Do you have a current or past eating disorder, or concerns about disordered eating?',
    'هل لديك اضطراب أكل حالي أو سابق، أو مخاوف بشأن سلوكيات الأكل؟',
  );
  String get previewOther => _preview(
    'Do you need individualized nutrition care, such as a prescribed diet, recent bariatric surgery, or care for unexplained weight change?',
    'هل تحتاج إلى رعاية غذائية فردية، مثل حمية موصوفة طبيًا أو رعاية بعد جراحة سمنة حديثة أو بسبب تغيّر غير مفسّر في الوزن؟',
  );
  String get previewAnswer => _preview('Answer', 'الإجابة');
  String get previewYes => _preview('Yes', 'نعم');
  String get previewNo => _preview('No', 'لا');
  String get previewUnsure => _preview('Unsure', 'غير متأكد');
  String get previewSubmit => _preview('Get estimate', 'احسب التقدير');
  String previewRange(num min, num max) => _preview(
    'Enter a number from $min to $max.',
    'أدخل رقمًا من $min إلى $max.',
  );
  String previewResult(String value) => _preview(
    'About $value kcal/day for maintenance',
    'حوالي $value سعرة حرارية يوميًا للحفاظ على الوزن',
  );
  String previewUncertainty(String value) => _preview(
    'The equation’s reported prediction error is about $value kcal/day across the study group. Your individual error may be larger.',
    'بلغ خطأ التنبؤ المبلّغ عنه للمعادلة نحو $value سعرة يوميًا في مجموعة الدراسة. وقد يكون الخطأ الفردي أكبر.',
  );
  String get previewUnavailable => _preview(
    'The maintenance preview is unavailable.',
    'تقدير سعرات الحفاظ على الوزن غير متاح.',
  );
  String previewDecline(String rule) => switch (rule) {
    'AGE_OUTSIDE_ADULT_EQUATION' => _preview(
      'This preview is available from age 19.',
      'هذا التقدير متاح من عمر 19 سنة.',
    ),
    'CONTRAINDICATION_REPORTED' => _preview(
      'The preview is unavailable based on your screening answers.',
      'التقدير غير متاح بناءً على إجاباتك.',
    ),
    'ELIGIBILITY_UNKNOWN' => _preview(
      'Confirm your age and answer the eligibility questions to continue.',
      'أكّد عمرك وأجب عن أسئلة الأهلية للمتابعة.',
    ),
    'INPUTS_REQUIRED' => _preview(
      'Confirm your measurements, equation category and activity level.',
      'أكّد قياساتك وفئة المعادلة ومستوى نشاطك.',
    ),
    'LOW_BMI_REVIEW' || 'ESTIMATE_OUTSIDE_PREVIEW_RANGE' => _preview(
      'The preview is unavailable for the information you entered.',
      'التقدير غير متاح للبيانات التي أدخلتها.',
    ),
    _ => previewUnavailable,
  };
}
