import 'package:flutter/widgets.dart';

/// Lightweight bilingual (Arabic / English) strings and domain translations
/// for IRON COACH.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  bool get isArabic => locale.languageCode == 'ar';

  String get langCode => isArabic ? 'ar' : 'en';

  static AppStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context) ?? const Locale('ar');
    return AppStrings(locale);
  }

  static AppStrings forLocale(Locale locale) => AppStrings(locale);

  String _pick({required String ar, required String en}) => isArabic ? ar : en;

  String get waterRetry =>
      _pick(ar: 'إعادة تحميل سجل الماء', en: 'Retry water log');
  String get waterTitle => _pick(ar: 'الماء', en: 'Water');
  String get waterEditGoal =>
      _pick(ar: 'تعديل هدف الماء', en: 'Edit water goal');
  String get waterGoalField =>
      _pick(ar: 'الهدف اليومي (مل)', en: 'Daily goal (mL)');
  String get waterRemoveLast =>
      _pick(ar: 'إزالة آخر كوب', en: 'Remove last glass');
  String waterAddGlass(int amount) =>
      _pick(ar: 'أضف كوبًا ($amount مل)', en: 'Add glass ($amount mL)');
  String waterProgress(int total, int goal) =>
      _pick(ar: '$total من $goal مل', en: '$total of $goal mL');
  String waterGoalRange(int min, int max) => _pick(
    ar: 'أدخل رقمًا صحيحًا بين $min و$max مل.',
    en: 'Enter a whole number from $min to $max mL.',
  );

  // Brand & Core Shell
  String get appName => 'IRON COACH';
  String get appTagline => _pick(
    ar: 'مدربك الذكي للقوة والتغذية',
    en: 'AI-Powered Strength & Nutrition Coach',
  );
  String get foundationBadge => _pick(
    ar: 'المرحلة ١ • نظام التصميم وطبقة البيانات جاهزان',
    en: 'Phase 1 • Design System & Data Layer Ready',
  );
  String get languageLabel => _pick(ar: 'اللغة', en: 'Language');
  String get languageArabic => 'العربية';
  String get languageEnglish => 'English';
  String get switchLanguage =>
      _pick(ar: 'التبديل إلى English', en: 'Switch to العربية');

  // Navigation Sections (upcoming phases)
  String get navHome => _pick(ar: 'الرئيسية', en: 'Home');
  String get navWorkouts => _pick(ar: 'التمارين', en: 'Workouts');
  String get navNutrition => _pick(ar: 'التغذية', en: 'Nutrition');
  String get navProgress => _pick(ar: 'التقدم', en: 'Progress');
  String get navAiCoach => _pick(ar: 'المدرب الذكي', en: 'AI Coach');
  String get navProfile => _pick(ar: 'الملف الشخصي', en: 'Profile');

  // Common Actions & States
  String get loading => _pick(ar: 'جاري التحميل...', en: 'Loading...');
  String get retry => _pick(ar: 'إعادة المحاولة', en: 'Retry');
  String get cancel => _pick(ar: 'إلغاء', en: 'Cancel');
  String get save => _pick(ar: 'حفظ', en: 'Save');
  String get delete => _pick(ar: 'حذف', en: 'Delete');
  String get add => _pick(ar: 'إضافة', en: 'Add');
  String get search => _pick(ar: 'بحث', en: 'Search');
  String get close => _pick(ar: 'إغلاق', en: 'Close');
  String get demoTextBadge => _pick(ar: 'نص تجريبي (Demo)', en: 'Demo Text');
  String get mockAiNotice => _pick(
    ar: 'مزوّد الذكاء الاصطناعي غير متصل حالياً — هذا رد تجريبي وليس نصيحة حقيقية.',
    en: 'AI provider is not connected yet — this is demo text, not real advice.',
  );

  // Units
  String get unitKg => _pick(ar: 'كغ', en: 'kg');
  String get unitLbs => _pick(ar: 'رطل', en: 'lbs');
  String get unitCm => _pick(ar: 'سم', en: 'cm');
  String get unitFt => _pick(ar: 'قدم', en: 'ft');
  String get unitKgPill => _pick(ar: 'كغ', en: 'KG');
  String get unitLbsPill => _pick(ar: 'رطل', en: 'LBS');
  String get unitCmPill => _pick(ar: 'سم', en: 'CM');
  String get unitFtPill => _pick(ar: 'قدم', en: 'FT');
  String get unitGram => _pick(ar: 'غ', en: 'g');
  String get unitKcal => _pick(ar: 'سعرة', en: 'kcal');

  // Muscle Group Translations (exact keys from free-exercise-db)
  static const Map<String, String> _muscleAr = {
    'abdominals': 'البطن',
    'abductors': 'العضلات المبعدة للفخذ',
    'adductors': 'العضلات المقربة للفخذ',
    'biceps': 'البايسبس',
    'calves': 'السمانة (البطة)',
    'chest': 'الصدر',
    'forearms': 'السواعد',
    'glutes': 'الأرداف',
    'hamstrings': 'الفخذ الخلفي',
    'lats': 'الظهر العريض (اللاتس)',
    'lower back': 'أسفل الظهر',
    'middle back': 'منتصف الظهر',
    'neck': 'الرقبة',
    'quadriceps': 'الفخذ الأمامي',
    'shoulders': 'الأكتاف',
    'traps': 'الترابيس',
    'triceps': 'الترايسبس',
  };

  static const Map<String, String> _muscleEn = {
    'abdominals': 'Abdominals',
    'abductors': 'Abductors',
    'adductors': 'Adductors',
    'biceps': 'Biceps',
    'calves': 'Calves',
    'chest': 'Chest',
    'forearms': 'Forearms',
    'glutes': 'Glutes',
    'hamstrings': 'Hamstrings',
    'lats': 'Lats',
    'lower back': 'Lower Back',
    'middle back': 'Middle Back',
    'neck': 'Neck',
    'quadriceps': 'Quadriceps',
    'shoulders': 'Shoulders',
    'traps': 'Traps',
    'triceps': 'Triceps',
  };

  String translateMuscle(String? muscle) {
    if (muscle == null || muscle.trim().isEmpty) {
      return _pick(ar: 'غير محدد', en: 'Unspecified');
    }
    final normalized = muscle.trim().toLowerCase();
    return isArabic
        ? (_muscleAr[normalized] ?? muscle)
        : (_muscleEn[normalized] ?? _titleCase(muscle));
  }

  // Equipment Translations (exact keys from free-exercise-db)
  static const Map<String, String> _equipmentAr = {
    'bands': 'حبال مقاومة',
    'barbell': 'بار حديد',
    'body only': 'وزن الجسم',
    'cable': 'جهاز الكابل',
    'dumbbell': 'دمبل',
    'e-z curl bar': 'بار متعرج',
    'exercise ball': 'كرة التمرين',
    'foam roll': 'أسطوانة الفوم',
    'kettlebells': 'كيتل بل',
    'machine': 'جهاز رياضي',
    'medicine ball': 'كرة طبية',
    'other': 'أخرى',
  };

  static const Map<String, String> _equipmentEn = {
    'bands': 'Bands',
    'barbell': 'Barbell',
    'body only': 'Body Only',
    'cable': 'Cable',
    'dumbbell': 'Dumbbell',
    'e-z curl bar': 'E-Z Curl Bar',
    'exercise ball': 'Exercise Ball',
    'foam roll': 'Foam Roll',
    'kettlebells': 'Kettlebells',
    'machine': 'Machine',
    'medicine ball': 'Medicine Ball',
    'other': 'Other',
  };

  String translateEquipment(String? equipment) {
    if (equipment == null || equipment.trim().isEmpty) {
      return _pick(ar: 'غير محدد', en: 'None');
    }
    final normalized = equipment.trim().toLowerCase();
    return isArabic
        ? (_equipmentAr[normalized] ?? equipment)
        : (_equipmentEn[normalized] ?? _titleCase(equipment));
  }

  // Difficulty Level Translations
  static const Map<String, String> _levelAr = {
    'beginner': 'مبتدئ',
    'intermediate': 'متوسط',
    'expert': 'متقدم',
  };

  static const Map<String, String> _levelEn = {
    'beginner': 'Beginner',
    'intermediate': 'Intermediate',
    'expert': 'Expert',
  };

  String translateLevel(String? level) {
    if (level == null || level.trim().isEmpty) {
      return _pick(ar: 'غير محدد', en: 'Unspecified');
    }
    final normalized = level.trim().toLowerCase();
    return isArabic
        ? (_levelAr[normalized] ?? level)
        : (_levelEn[normalized] ?? _titleCase(level));
  }

  // Category Translations
  static const Map<String, String> _categoryAr = {
    'cardio': 'كارديو',
    'olympic weightlifting': 'رفع أثقال أولمبي',
    'plyometrics': 'بليومتريكس',
    'powerlifting': 'باورلفتنغ',
    'strength': 'قوة عضلية',
    'stretching': 'إطالة ومرونة',
    'strongman': 'سترونغ مان',
  };

  static const Map<String, String> _categoryEn = {
    'cardio': 'Cardio',
    'olympic weightlifting': 'Olympic Weightlifting',
    'plyometrics': 'Plyometrics',
    'powerlifting': 'Powerlifting',
    'strength': 'Strength',
    'stretching': 'Stretching',
    'strongman': 'Strongman',
  };

  String translateCategory(String? category) {
    if (category == null || category.trim().isEmpty) {
      return _pick(ar: 'عام', en: 'General');
    }
    final normalized = category.trim().toLowerCase();
    return isArabic
        ? (_categoryAr[normalized] ?? category)
        : (_categoryEn[normalized] ?? _titleCase(category));
  }

  // Meal Type Translations (enum: breakfast, lunch, dinner, snack)
  static const Map<String, String> _mealTypeAr = {
    'breakfast': 'الفطور',
    'lunch': 'الغداء',
    'dinner': 'العشاء',
    'snack': 'وجبة خفيفة',
  };

  static const Map<String, String> _mealTypeEn = {
    'breakfast': 'Breakfast',
    'lunch': 'Lunch',
    'dinner': 'Dinner',
    'snack': 'Snack',
  };

  String translateMealType(String? mealType) {
    if (mealType == null || mealType.trim().isEmpty) {
      return _pick(ar: 'وجبة', en: 'Meal');
    }
    final normalized = mealType.trim().toLowerCase();
    return isArabic
        ? (_mealTypeAr[normalized] ?? mealType)
        : (_mealTypeEn[normalized] ?? _titleCase(mealType));
  }

  // Goal Translations (common presets; falls back to raw value for free text)
  static const Map<String, String> _goalAr = {
    'build_muscle': 'بناء العضلات',
    'lose_fat': 'خسارة الدهون',
    'gain_strength': 'زيادة القوة',
    'strength': 'زيادة القوة',
    'maintain': 'الحفاظ على الوزن',
  };

  static const Map<String, String> _goalEn = {
    'build_muscle': 'Build Muscle',
    'lose_fat': 'Lose Fat',
    'gain_strength': 'Gain Strength',
    'strength': 'Gain Strength',
    'maintain': 'Maintain',
  };

  String translateGoal(String? goal) {
    if (goal == null || goal.trim().isEmpty) {
      return _pick(ar: 'غير محدد', en: 'Not set');
    }
    final normalized = goal.trim().toLowerCase();
    return isArabic
        ? (_goalAr[normalized] ?? goal)
        : (_goalEn[normalized] ?? goal);
  }

  String goalDescription(String goal) {
    switch (goal.trim().toLowerCase()) {
      case 'build_muscle':
        return _pick(
          ar: 'زيادة الكتلة العضلية والحجم التدريبي',
          en: 'Maximize hypertrophy and lean muscle mass',
        );
      case 'lose_fat':
        return _pick(
          ar: 'حرق الدهون مع الحفاظ على الكتلة العضلية',
          en: 'Drop body fat while preserving strength',
        );
      case 'gain_strength':
      case 'strength':
        return _pick(
          ar: 'رفع الأوزان وتحطيم الأرقام القياسية (1RM)',
          en: 'Build peak force and break 1RM records',
        );
      case 'maintain':
        return _pick(
          ar: 'الاستمرارية وتحسين اللياقة العامة',
          en: 'Stay consistent and maintain athletic fitness',
        );
      default:
        return '';
    }
  }

  // Welcome Screen
  String get welcomeHeadline => _pick(
    ar: 'تدرّب بذكاء.\nارفـع أقـوى.',
    en: 'TRAIN SMARTER.\nLIFT STRONGER.',
  );
  String get welcomeSubtitle => _pick(
    ar: 'تتبّع تمارينك وتغذيتك وحقّق أرقامك القياسية مع توجيه ذكي مخصص لهدفك.',
    en: 'Track your lifts, fuel your nutrition, and break PRs with adaptive AI coaching.',
  );
  String get getStarted => _pick(ar: 'ابدأ الآن', en: 'Get Started');
  String get alreadyHaveAccount =>
      _pick(ar: 'لدي حساب بالفعل', en: 'I already have an account');
  String get welcomeHighlightExercises =>
      _pick(ar: '+876 تمرين', en: '876+ Exercises');
  String get welcomeHighlightFoods =>
      _pick(ar: '8,061 غذاء', en: '8,061 Foods');
  String get welcomeHighlightCoach =>
      _pick(ar: 'مدرب ذكي و1RM', en: 'AI Coach & 1RM');

  // Auth Forms (Login & Register)
  String get loginTitle => _pick(ar: 'تسجيل الدخول', en: 'Sign In');
  String get loginSubtitle => _pick(
    ar: 'أهلاً بعودتك إلى IRON COACH',
    en: 'Welcome back to IRON COACH',
  );
  String get registerTitle =>
      _pick(ar: 'إنشاء حساب جديد', en: 'Create Account');
  String get registerSubtitle => _pick(
    ar: 'ابدأ رحلتك في التدريب والتغذية',
    en: 'Start your strength & nutrition journey',
  );
  String get emailLabel => _pick(ar: 'البريد الإلكتروني', en: 'Email');
  String get emailHint => 'athlete@example.com';
  String get passwordLabel => _pick(ar: 'كلمة المرور', en: 'Password');
  String get passwordHint =>
      _pick(ar: '٨ إلى ٦٤ حرفاً', en: '8 to 64 characters');
  String get noAccountPrompt => _pick(
    ar: 'ليس لديك حساب؟ أنشئ حساباً',
    en: 'Don\'t have an account? Get started',
  );
  String get haveAccountPrompt => _pick(
    ar: 'لديك حساب بالفعل؟ سجّل الدخول',
    en: 'Already have an account? Sign in',
  );
  String get emailRequired =>
      _pick(ar: 'يرجى إدخال البريد الإلكتروني', en: 'Please enter your email');
  String get emailInvalid => _pick(
    ar: 'صيغة البريد الإلكتروني غير صحيحة',
    en: 'Please enter a valid email address',
  );
  String get passwordRequired =>
      _pick(ar: 'يرجى إدخال كلمة المرور', en: 'Please enter your password');
  String get passwordLengthError => _pick(
    ar: 'كلمة المرور يجب أن تكون بين ٨ و ٦٤ حرفاً',
    en: 'Password must be 8 to 64 characters',
  );

  // 3-Step Onboarding
  String onboardingStepOf(int step, int total) =>
      _pick(ar: 'الخطوة $step من $total', en: 'Step $step of $total');
  String get next => _pick(ar: 'التالي', en: 'Next');
  String get back => _pick(ar: 'السابق', en: 'Back');
  String get finishSetup => _pick(ar: 'ابدأ التدريب', en: 'Start Training');
  String get stepNameTitle =>
      _pick(ar: 'ما اسمك؟', en: 'What should we call you?');
  String get stepNameSubtitle => _pick(
    ar: 'يُحفظ اسمك محلياً على جهازك للترحيب بك في لوحة التحكم.',
    en: 'Saved locally on your device to personalize your dashboard.',
  );
  String get displayNameLabel => _pick(ar: 'الاسم', en: 'Display Name');
  String get displayNameHint => _pick(ar: 'مثال: نواف', en: 'e.g. Alex');
  String get displayNameRequired => _pick(
    ar: 'يرجى إدخال اسمك للمتابعة',
    en: 'Please enter your display name',
  );
  String get stepGoalTitle =>
      _pick(ar: 'ما هدفك الأساسي؟', en: 'What is your main goal?');
  String get stepGoalSubtitle => _pick(
    ar: 'اختر الهدف الذي يوجّه تمارينك ونصائح المدرب.',
    en: 'Choose the focus that guides your training and coach.',
  );
  String get goalRequired => _pick(
    ar: 'يرجى اختيار هدف للمتابعة',
    en: 'Please select a goal to continue',
  );
  String get stepMetricsTitle =>
      _pick(ar: 'بياناتك الجسدية', en: 'Your Body Metrics');
  String get stepMetricsSubtitle => _pick(
    ar: 'تساعدنا هذه الأرقام على تخصيص إحصائياتك وسياق المدرب الذكي.',
    en: 'Used to tailor your stats and AI coaching context.',
  );
  String get ageLabel => _pick(ar: 'العمر', en: 'Age');
  String get ageUnit => _pick(ar: 'سنة', en: 'yrs');
  String get heightLabel => _pick(ar: 'الطول', en: 'Height');
  String get weightLabel => _pick(ar: 'الوزن', en: 'Weight');
  String get rulerDragHint =>
      _pick(ar: 'اسحب أفقياً للضبط', en: 'Slide horizontally to adjust');
  String get ageValidationError => _pick(
    ar: 'العمر يجب أن يكون بين ١٨ و١٠٠ سنة',
    en: 'Age must be between 18 and 100',
  );
  String get highRepWarning => _pick(
    ar: 'تقدير أقصى وزن أقل دقة عند تجاوز ١٠ تكرارات.',
    en: 'The estimated one-rep max is less reliable above 10 reps.',
  );
  String get inconsistentEnergy => _pick(
    ar: 'السعرات لا تتوافق مع كميات البروتين والكربوهيدرات والدهون. راجع القيم.',
    en: 'Check the calories against the protein, carbs and fat amounts.',
  );
  String get heightValidationError => _pick(
    ar: 'أدخل طولاً صحيحاً بالسنتيمتر (١٠٠ - ٢٥٠)',
    en: 'Enter a valid height in cm (100–250)',
  );
  String get weightValidationError => _pick(
    ar: 'أدخل وزناً صحيحاً بالكيلوغرام (٢٥ - ٣٥٠)',
    en: 'Enter a valid weight in kg (25–350)',
  );

  // Home Dashboard
  String welcomeBackUser(String? name) {
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _pick(ar: 'أهلاً بك', en: 'Welcome back');
    }
    return _pick(ar: 'أهلاً بك، $trimmed', en: 'Welcome back, $trimmed');
  }

  String get todayNutritionTitle =>
      _pick(ar: 'تغذية اليوم', en: 'Today\'s Nutrition');
  String get caloriesLabel => _pick(ar: 'السعرات', en: 'Calories');
  String get proteinLabel => _pick(ar: 'بروتين', en: 'Protein');
  String get carbsLabel => _pick(ar: 'كربوهيدرات', en: 'Carbs');
  String get fatLabel => _pick(ar: 'دهون', en: 'Fat');
  String mealsLoggedCount(int count) => _pick(
    ar: count == 1 ? 'وجبة واحدة مسجلة اليوم' : '$count وجبات مسجلة اليوم',
    en: count == 1 ? '1 meal logged today' : '$count meals logged today',
  );
  String get noMealsToday =>
      _pick(ar: 'لم تُسجّل وجبات اليوم بعد', en: 'No meals logged today yet');
  String get weeklyActivityTitle =>
      _pick(ar: 'نشاط آخر ٧ أيام', en: 'Last 7 Days Activity');
  String get workoutsCountLabel => _pick(ar: 'التمارين', en: 'Workouts');
  String get activeDaysLabel => _pick(ar: 'أيام النشاط', en: 'Active Days');
  String get totalSetsLabel => _pick(ar: 'المجموعات', en: 'Sets');
  String get totalVolumeLabel => _pick(ar: 'الحجم', en: 'Volume');
  String get recentWorkoutsTitle =>
      _pick(ar: 'أحدث التمارين', en: 'Recent Workouts');
  String get noWorkoutsYet =>
      _pick(ar: 'لا توجد تمارين مسجلة بعد', en: 'No workouts logged yet');
  String setsCount(int count) => _pick(
    ar: count == 1 ? 'مجموعة واحدة' : '$count مجموعات',
    en: count == 1 ? '1 set' : '$count sets',
  );
  String get prBadge => _pick(ar: 'رقم قياسي', en: 'PR');
  String get quickActionsTitle => _pick(ar: 'الأقسام الرئيسية', en: 'Sections');
  String get quickWorkoutsSubtitle => _pick(
    ar: 'تصفح التمارين وسجّل الجلسات',
    en: 'Browse exercises & log lifts',
  );
  String get quickNutritionSubtitle =>
      _pick(ar: 'سجّل الوجبات وتابع الماكروز', en: 'Log meals & daily macros');
  String get quickProgressSubtitle =>
      _pick(ar: 'خريطة النشاط وتطور 1RM', en: 'Activity heatmap & 1RM trends');
  String get quickCoachSubtitle =>
      _pick(ar: 'توصيات ذكية ومحادثة فورية', en: 'Smart advice & coach chat');
  String get homeCoachLiveBadge => _pick(ar: 'نشط الآن', en: 'ACTIVE');
  String get homeCoachHeroSubtitle => _pick(
    ar: 'تحليلات فورية، توصيات مخصصة، ومحادثة ذكية بناءً على بياناتك.',
    en: 'Live insights, tailored recommendations, and smart coaching from your logs.',
  );
  String get firstMealAction =>
      _pick(ar: 'سجّل أول وجبة اليوم', en: 'Log today’s first meal');
  String get firstWorkoutAction =>
      _pick(ar: 'سجّل أول تمرين', en: 'Log your first workout');
  String get hideCoachDetails =>
      _pick(ar: 'إخفاء التفاصيل', en: 'Hide details');
  String get targetPrefix => _pick(ar: 'الهدف', en: 'Goal');
  String proteinLeft(int grams) => _pick(
    ar: 'البروتين المتبقي اليوم: $grams غ',
    en: 'Protein remaining today: $grams g',
  );
  String get homeCoachOpenCta => _pick(ar: 'تحدث مع المدرب', en: 'Ask Coach');
  String get homeRecommendationsTitle =>
      _pick(ar: 'توصيات ذكية لك', en: 'Smart Recommendations');
  String get homeRecTrainingLabel => _pick(ar: 'التمرين', en: 'Training');
  String get homeRecNutritionLabel => _pick(ar: 'التغذية', en: 'Nutrition');
  String get homeRecCoachInsightLabel =>
      _pick(ar: 'نصيحة المدرب', en: 'Coach Insight');
  String get homeRecWorkoutDone => _pick(
    ar: 'تم تسجيل تمرين اليوم! ركّز على الاستشفاء والترطيب واستيفاء البروتين.',
    en: 'Today’s session is logged! Prioritize recovery, hydration, and protein.',
  );
  String homeRecWorkoutToday(String templateName) => _pick(
    ar: 'خطة اليوم: $templateName — ابدأ جلستك للحفاظ على الزخم.',
    en: 'Today’s focus: $templateName — start your session to keep momentum.',
  );
  String homeRecWorkoutNext(String templateName) => _pick(
    ar: 'التمرين القادم: $templateName — استعد بتسجيل وجباتك وشرب الماء.',
    en: 'Next up: $templateName — fuel up and stay hydrated for your next lift.',
  );
  String get homeRecWorkoutStart => _pick(
    ar: 'ابدأ أول جلسة تدريب هذا الأسبوع لبناء وتيرة ثابتة.',
    en: 'Log your first session this week to lock in steady training momentum.',
  );
  String get homeRecNutritionGuest => _pick(
    ar: 'سجّل الدخول لتفعيل أهداف السعرات والماكروز وتوصيات المدرب الذكي.',
    en: 'Sign in to unlock tailored calorie targets, macro tracking, and AI chat.',
  );
  String homeRecNutritionOver(int overKcal) => _pick(
    ar: 'تجاوزت الهدف اليومي بـ $overKcal سعرة — اجعل وجبتك القادمة خفيفة وغنية بالبروتين.',
    en: 'Over target by $overKcal kcal — keep your next meal light and high-protein.',
  );
  String homeRecNutritionProtein(
    int remainingKcal,
    int proteinTargetG,
  ) => _pick(
    ar: 'متبقٍ $remainingKcal سعرة اليوم — ركّز على البروتين للوصول إلى $proteinTargetG جم.',
    en: '$remainingKcal kcal left today — prioritize lean protein toward your ${proteinTargetG}g goal.',
  );
  String homeRecNutritionOnTrack(int remainingKcal) => _pick(
    ar: 'توزيعك الغذائي ممتاز اليوم، والمتبقي $remainingKcal سعرة ضمن هدفك.',
    en: 'Nutrition is on track today with $remainingKcal kcal remaining in your target.',
  );
  String get homeRecNutritionEmpty => _pick(
    ar: 'سجّل وجبتك الأولى اليوم لمزامنة السعرات وتوصيات التغذية الذكية.',
    en: 'Log your first meal today to calibrate real-time calorie & macro guidance.',
  );
  String get dashboardLoadError => _pick(
    ar: 'تعذّر تحميل بيانات لوحة التحكم',
    en: 'Unable to load dashboard data',
  );

  // Placeholders (Phases 4-5)
  String get comingSoonBadge => _pick(ar: 'قريباً', en: 'Coming Soon');
  String get nutritionPlaceholderDesc => _pick(
    ar: 'تسجيل الوجبات والبحث في الأطعمة وتتبّع الماكروز سيتم بناؤه في المرحلة ٤.',
    en: 'Meal logging, food search, and macro tracking will be built in Phase 4.',
  );
  String get progressPlaceholderDesc => _pick(
    ar: 'خريطة النشاط وتطوّر 1RM وحجم العضلات سيتم بناؤه في المرحلة ٥.',
    en: 'Activity heatmap, 1RM curves, and muscle volume will be built in Phase 5.',
  );
  String get coachPlaceholderDesc => _pick(
    ar: 'المدرب الذكي وتقييم الأداء والدردشة الفورية سيتم بناؤه في المرحلة ٥.',
    en: 'AI Coach advice, performance insights, and chat will be built in Phase 5.',
  );

  // Phase 3: Workouts Hub, History, Exercise Library, 1RM & Logger
  String get workoutsHubSubtitle => _pick(
    ar: 'السجل التدريبي، مكتبة التمارين، وحاسبة القوة القصوى',
    en: 'Training log, exercise library & 1RM calculator',
  );
  String get logWorkoutCta => _pick(ar: 'تسجيل تمرين', en: 'Log Workout');
  String get workoutsTabHistory => _pick(ar: 'السجل', en: 'History');
  String get workoutsTabExercises =>
      _pick(ar: 'مكتبة التمارين', en: 'Exercises');
  String get workoutsTabOneRm => _pick(ar: 'حاسبة 1RM', en: '1RM Tool');

  // Workout History Tab
  String get historyEmptyTitle =>
      _pick(ar: 'سجلك التدريبي فارغ حالياً', en: 'No workouts logged yet');
  String get historyEmptySubtitle => _pick(
    ar: 'ابدأ بتسجيل أول جلسة تمرين لمتابعة الأوزان والأرقام القياسية.',
    en: 'Log your first session to track sets, volume, and PRs.',
  );
  String get deleteWorkoutTooltip =>
      _pick(ar: 'حذف التمرين', en: 'Delete workout');
  String get deleteWorkoutTitle =>
      _pick(ar: 'حذف جلسة التمرين؟', en: 'Delete Workout Session?');
  String deleteWorkoutConfirmBody(String date) => _pick(
    ar: 'هل أنت متأكد من حذف تمرين يوم $date؟ لا يمكن التراجع عن هذا الإجراء.',
    en: 'Are you sure you want to delete the workout on $date? This cannot be undone.',
  );
  String get workoutDeletedMessage =>
      _pick(ar: 'تم حذف جلسة التمرين', en: 'Workout deleted');
  String exerciseFallbackName(int exerciseId) =>
      _pick(ar: 'تمرين #$exerciseId', en: 'Exercise #$exerciseId');
  String prCountBadge(int count) => _pick(
    ar: count == 1 ? '١ رقم قياسي' : '$count أرقام قياسية',
    en: count == 1 ? '1 PR' : '$count PRs',
  );

  // Exercise Library Tab
  String get searchExercisesHint =>
      _pick(ar: 'ابحث عن تمرين بالاسم...', en: 'Search exercises by name...');
  String get allMusclesFilter => _pick(ar: 'كل العضلات', en: 'All Muscles');
  String get allEquipmentFilter => _pick(ar: 'كل المعدات', en: 'All Equipment');
  String get muscleFilterLabel => _pick(ar: 'العضلة', en: 'Muscle');
  String get equipmentFilterLabel => _pick(ar: 'المعدة', en: 'Equipment');
  String get clearFilters => _pick(ar: 'مسح الفلاتر', en: 'Clear Filters');
  String get noExercisesFoundTitle =>
      _pick(ar: 'لم يتم العثور على تمارين', en: 'No exercises found');
  String get noExercisesFoundSubtitle => _pick(
    ar: 'جرّب تعديل كلمات البحث أو إزالة الفلاتر المختارة.',
    en: 'Try adjusting your search or clearing the active filters.',
  );

  // 1RM Calculator Tab
  String get oneRmCalculatorTitle => _pick(
    ar: 'حاسبة أقصى تكرار واحد (1RM)',
    en: 'One-Rep Max (1RM) Calculator',
  );
  String get oneRmCalculatorSubtitle => _pick(
    ar: 'احسب أقصى وزن تقديري لرفعة واحدة باستخدام معادلات موثوقة.',
    en: 'Estimate your max single-rep lift using proven strength formulas.',
  );
  String get weightKgInputLabel => _pick(ar: 'الوزن (كغ)', en: 'Weight (kg)');
  String get repsInputLabel => _pick(ar: 'التكرارات', en: 'Reps');
  String get formulaLabel => _pick(ar: 'المعادلة', en: 'Formula');
  String get formulaEpley => _pick(ar: 'إيبلي (Epley)', en: 'Epley');
  String get formulaBrzycki => _pick(ar: 'برزيكي (Brzycki)', en: 'Brzycki');
  String get calculateOneRmButton => _pick(ar: 'احسب 1RM', en: 'Calculate 1RM');
  String get estimatedOneRmLabel =>
      _pick(ar: 'الـ 1RM التقديري', en: 'Estimated 1RM');
  String get weightRangeError => _pick(
    ar: 'أدخل وزناً أكبر من صفر وحتى 1000 كغ',
    en: 'Enter a weight above 0 and up to 1000 kg',
  );
  String get repsRangeError => _pick(
    ar: 'التكرارات يجب أن تكون من 1 إلى 30',
    en: 'Reps must be between 1 and 30',
  );
  String get formulaGuideChip =>
      _pick(ar: 'دليل المعادلات', en: 'Formula Guide');
  String get formulaGuideTitle =>
      _pick(ar: 'إيبلي مقابل بريزيكي', en: 'Epley vs. Brzycki');
  String get formulaGuideEpleyTitle =>
      _pick(ar: 'معادلة إيبلي (Epley)', en: 'Epley');
  String get formulaGuideEpleyRange =>
      _pick(ar: '6–12+ تكراراً', en: '6–12+ reps');
  String get formulaGuideEpleyDesc => _pick(
    ar: 'تقدّم تقديراً سلساً وثابتاً لأقصى وزن لتكرار واحد (1RM)، وتعمل بشكل ممتاز مع التكرارات المتوسطة إلى العالية (مثل 6 إلى 12+ تكراراً).',
    en: 'Provides a smooth, steady 1RM estimate and works well across moderate-to-higher rep ranges (e.g., 6–12+ reps).',
  );
  String get formulaGuideBrzyckiTitle =>
      _pick(ar: 'معادلة بريزيكي (Brzycki)', en: 'Brzycki');
  String get formulaGuideBrzyckiRange =>
      _pick(ar: 'حتى ~10 تكرارات', en: 'Up to ~10 reps');
  String get formulaGuideBrzyckiDesc => _pick(
    ar: 'شائعة في تمارين القوة وللتكرارات المنخفضة إلى المتوسطة (عادةً حتى ~10 تكرارات)، وتستجيب بشكل أوضح لتغيّر عدد التكرارات.',
    en: 'Widely used for strength training and lower-to-moderate rep ranges (typically up to ~10 reps), shifting more noticeably as reps change.',
  );
  String get formulaGuideWhichTitle =>
      _pick(ar: 'أي معادلة أختار؟', en: 'Which should I use?');
  String get formulaGuideWhichDesc => _pick(
    ar: 'عند نحو 10 تكرارات تبدو النتائج متقاربة جداً، بينما تختلف قليلاً عند التكرارات الأقل أو الأعلى. اختر معادلة واحدة والتزم بها باستمرار لتتبّع تطورك بدقة.',
    en: 'Results look nearly identical around 10 reps while differing slightly at lower or higher reps. Stick to one formula consistently to track your personal progress accurately.',
  );

  // Exercise Detail Screen
  String get exerciseDetailsTitle =>
      _pick(ar: 'تفاصيل التمرين', en: 'Exercise Details');
  String get primaryMusclesLabel =>
      _pick(ar: 'العضلات الأساسية', en: 'Primary Muscles');
  String get secondaryMusclesLabel =>
      _pick(ar: 'العضلات المساعدة', en: 'Secondary Muscles');
  String get levelLabel => _pick(ar: 'المستوى', en: 'Level');
  String get categoryLabel => _pick(ar: 'الفئة', en: 'Category');
  String get instructionsLabel => _pick(ar: 'خطوات الأداء', en: 'Instructions');
  String get noInstructionsAvailable => _pick(
    ar: 'لا توجد تعليمات مفصلة لهذا التمرين.',
    en: 'No detailed instructions available for this exercise.',
  );
  String get oneRmProgressChartTitle =>
      _pick(ar: 'تطور 1RM التقديري', en: 'Estimated 1RM Progress');
  String get logWithThisExerciseCta =>
      _pick(ar: 'تمرّن بهذا التمرين', en: 'Log with this Exercise');

  // Log Workout Screen
  String get logWorkoutTitle =>
      _pick(ar: 'تسجيل جلسة تمرين', en: 'Log Workout Session');
  String get workoutDateLabel => _pick(ar: 'تاريخ التمرين', en: 'Workout Date');
  String get workoutNotesLabel =>
      _pick(ar: 'ملاحظات الجلسة (اختياري)', en: 'Session Notes (Optional)');
  String get workoutNotesHint => _pick(
    ar: 'مثال: تمرين صدر قوي مع تركيز على النزول البطيء',
    en: 'e.g. Heavy upper push, controlled eccentric',
  );
  String get addExerciseButton => _pick(ar: 'إضافة تمرين', en: 'Add Exercise');
  String get pickExerciseModalTitle =>
      _pick(ar: 'اختر تمريناً', en: 'Select Exercise');
  String get noExercisesAddedTitle => _pick(
    ar: 'أضف تمريناً لبدء التسجيل',
    en: 'Add an exercise to start logging',
  );
  String get noExercisesAddedSubtitle => _pick(
    ar: 'اختر تمارين من المكتبة وأدخل الوزن والتكرارات لكل مجموعة.',
    en: 'Pick exercises from the library and log weight and reps for each set.',
  );
  String lastSessionDateHint(String date) =>
      _pick(ar: 'آخر جلسة: $date', en: 'Last session: $date');
  String get prefillLastSessionAction =>
      _pick(ar: 'تعبئة من آخر جلسة', en: 'Pre-fill last session');
  String get loadingLastSession =>
      _pick(ar: 'جاري جلب آخر جلسة...', en: 'Checking last session...');
  String get noPreviousSessionHint => _pick(
    ar: 'لا توجد جلسة سابقة مسجلة لهذا التمرين',
    en: 'No previous session recorded for this exercise',
  );
  String get setColumnLabel => _pick(ar: 'مجموعة', en: 'Set');
  String get addSetButton => _pick(ar: 'إضافة مجموعة', en: 'Add Set');
  String get saveWorkoutButton => _pick(ar: 'حفظ التمرين', en: 'Save Workout');
  String get workoutSavedMessage =>
      _pick(ar: 'تم حفظ التمرين بنجاح', en: 'Workout saved successfully');
  String get workoutNeedsAtLeastOneSetError => _pick(
    ar: 'أضف تمريناً واحداً ومجموعة صالحة واحدة على الأقل قبل الحفظ.',
    en: 'Add at least one exercise with one valid set before saving.',
  );
  String get fixSetValidationErrors => _pick(
    ar: 'تحقق من قيم الوزن (0.1 - 1000) والتكرارات (1 - 30) في جميع المجموعات.',
    en: 'Check weight (0.1–1000 kg) and reps (1–30) on all sets.',
  );
  String get newPrCelebrationTitle =>
      _pick(ar: 'رقم قياسي جديد!', en: 'New Personal Record!');
  String get newPrCelebrationSubtitle => _pick(
    ar: 'أداء استثنائي! لقد تجاوزت أفضل 1RM تقديري سابق لك في:',
    en: 'Strong lift! You beat your previous best estimated 1RM on:',
  );
  String get prContinueButton => _pick(ar: 'ممتاز!', en: 'Awesome!');
  String get removeExerciseTooltip =>
      _pick(ar: 'إزالة التمرين', en: 'Remove exercise');
  String get removeSetTooltip => _pick(ar: 'حذف المجموعة', en: 'Remove set');

  // Phase 4: Nutrition Hub, Food Explorer & Meal Logging
  String get nutritionHubSubtitle => _pick(
    ar: 'الوجبات اليومية، البحث في الأطعمة، وملخص السعرات',
    en: 'Daily meals, food search & macro tracking',
  );
  String get logMealCta => _pick(ar: 'إضافة وجبة', en: 'Log Meal');
  String get browseFoodsCta => _pick(ar: 'تصفح الأطعمة', en: 'Browse Foods');
  String get todayLabel => _pick(ar: 'اليوم', en: 'Today');
  String get yesterdayLabel => _pick(ar: 'أمس', en: 'Yesterday');
  String get previousDayTooltip =>
      _pick(ar: 'اليوم السابق', en: 'Previous day');
  String get nextDayTooltip => _pick(ar: 'اليوم التالي', en: 'Next day');
  String get selectDateTooltip => _pick(ar: 'اختر التاريخ', en: 'Select date');
  String get dailySummaryTitle => _pick(ar: 'ملخص اليوم', en: 'Daily Summary');
  String get loggedMealsTitle =>
      _pick(ar: 'الوجبات المسجلة', en: 'Logged Meals');
  String get noMealsForDateTitle => _pick(
    ar: 'لا توجد وجبات مسجلة لهذا اليوم',
    en: 'No meals logged for this date',
  );
  String get noMealsForDateSubtitle => _pick(
    ar: 'سجّل وجبتك الأولى لمتابعة السعرات والماكروز بدقة.',
    en: 'Log your first meal to track calories and macros.',
  );
  String mealsCountLabel(int count) => _pick(
    ar: count == 1 ? 'وجبة واحدة' : '$count وجبات',
    en: count == 1 ? '1 meal' : '$count meals',
  );
  String get mealTypeUnset => _pick(ar: 'غير مصنفة', en: 'Uncategorized');
  String get mealTypeAnyNone => _pick(ar: 'بدون تحديد', en: 'None');
  String get deleteMealTooltip => _pick(ar: 'حذف الوجبة', en: 'Delete meal');
  String get deleteMealTitle => _pick(ar: 'حذف الوجبة؟', en: 'Delete Meal?');
  String deleteMealConfirmBody(String foodName) => _pick(
    ar: 'هل أنت متأكد من حذف "$foodName" من سجل هذا اليوم؟',
    en: 'Are you sure you want to remove "$foodName" from this day\'s log?',
  );
  String get mealDeletedMessage =>
      _pick(ar: 'تم حذف الوجبة', en: 'Meal deleted');
  String get nutrition7DayChartTitle =>
      _pick(ar: 'ملخص آخر ٧ أيام', en: '7-Day Nutrition Overview');
  String get nutrition7DayEmptyHint => _pick(
    ar: 'سجّل وجباتك لتظهر إحصائيات آخر ٧ أيام هنا.',
    en: 'Log meals to see your 7-day nutrition overview here.',
  );
  String avgDailyCaloriesLabel(int kcal) =>
      _pick(ar: 'المتوسط اليومي: $kcal سعرة', en: 'Daily avg: $kcal kcal');
  String get per100gLabel => _pick(ar: 'لكل ١٠٠ غ', en: 'per 100 g');

  // Food Explorer & Detail
  String get foodsExplorerTitle =>
      _pick(ar: 'دليل الأطعمة', en: 'Food Explorer');
  String get searchFoodsHint => _pick(
    ar: 'ابحث بالعربية أو الإنجليزية...',
    en: 'Search foods in Arabic or English...',
  );
  String get foodFilterAllFrequent =>
      _pick(ar: 'الأكثر استخداماً والكل', en: 'Frequent & All');
  String get foodFilterMineOnly => _pick(ar: 'أطعمتي فقط', en: 'My Foods');
  String get noFoodsFoundTitle =>
      _pick(ar: 'لم يتم العثور على أطعمة', en: 'No foods found');
  String get noFoodsFoundSubtitle => _pick(
    ar: 'جرّب كلمة بحث أخرى بالعربية أو الإنجليزية أو أزِل الفلتر.',
    en: 'Try another Arabic or English search term or clear filters.',
  );
  String get foodDetailsTitle => _pick(ar: 'تفاصيل الطعام', en: 'Food Details');
  String get nutritionPer100gTitle =>
      _pick(ar: 'القيم الغذائية لكل ١٠٠ غ', en: 'Nutrition per 100 g');
  String get sourceLabel => _pick(ar: 'المصدر', en: 'Source');
  String get logWithThisFoodCta =>
      _pick(ar: 'إضافة وجبة بهذا الطعام', en: 'Log Meal with This Food');
  String get loadMoreLabel => _pick(ar: 'تحميل المزيد', en: 'Load more');

  String translateFoodSource(String source) {
    final normalized = source.trim().toLowerCase();
    switch (normalized) {
      case 'user':
        return _pick(ar: 'طعامي', en: 'My Food');
      case 'custom':
      case 'team':
        return _pick(ar: 'طعام محلي', en: 'Local Dish');
      case 'usda_foundation':
        return _pick(ar: 'الزراعة الأمريكية · أساسي', en: 'USDA Foundation');
      case 'usda_sr_legacy':
        return _pick(ar: 'الزراعة الأمريكية · مرجعي', en: 'USDA SR Legacy');
      default:
        return normalized.isEmpty
            ? _pick(ar: 'غير محدد', en: 'Unknown')
            : _titleCase(source.replaceAll('_', ' '));
    }
  }

  // Log Meal Screen
  String get logMealTitle => _pick(ar: 'تسجيل وجبة', en: 'Log Meal');
  String get selectedFoodLabel =>
      _pick(ar: 'الطعام المختار', en: 'Selected Food');
  String get chooseFoodPlaceholder => _pick(
    ar: 'اختر طعاماً من القائمة أو البحث',
    en: 'Choose a food from search or frequent list',
  );
  String get changeFoodAction => _pick(ar: 'تغيير', en: 'Change');
  String get pickFoodModalTitle => _pick(ar: 'اختر طعاماً', en: 'Select Food');
  String get quantityGramsLabel =>
      _pick(ar: 'الكمية (غرام)', en: 'Quantity (g)');
  String get quantityGramsHint => _pick(ar: 'مثال: 150', en: 'e.g. 150');
  String get mealTypeLabel =>
      _pick(ar: 'نوع الوجبة (اختياري)', en: 'Meal Type (Optional)');
  String get mealDateLabel => _pick(ar: 'التاريخ', en: 'Date');
  String get saveMealButton => _pick(ar: 'حفظ الوجبة', en: 'Save Meal');
  String get mealSavedMessage =>
      _pick(ar: 'تم تسجيل الوجبة بنجاح', en: 'Meal logged successfully');
  String get foodRequiredError => _pick(
    ar: 'يرجى اختيار طعام قبل الحفظ.',
    en: 'Please select a food before saving.',
  );
  String get quantityRangeError => _pick(
    ar: 'أدخل كمية أكبر من صفر وحتى 5000 غرام.',
    en: 'Enter a quantity above 0 and up to 5000 g.',
  );

  // Phase 5: Progress & Statistics
  String get progressSubtitle => _pick(
    ar: 'الاستمرارية، حجم العضلات، وتطور القوة',
    en: 'Consistency, muscle volume & 1RM trends',
  );
  String get activityConsistencyTitle =>
      _pick(ar: 'النشاط والاستمرارية', en: 'Activity & Consistency');
  String daysWindowLabel(int days) => _pick(ar: '$days يوم', en: '${days}d');
  String get activityLessLabel => _pick(ar: 'أقل', en: 'Less');
  String get activityMoreLabel => _pick(ar: 'أكثر', en: 'More');
  String get frozenDayLabel => _pick(ar: 'يوم مجمّد', en: 'Frozen day');
  String get frozenWorkoutLabel =>
      _pick(ar: 'تمرين أثناء التجميد', en: 'Workout during freeze');
  String get activityEmptyTitle => _pick(
    ar: 'لا يوجد نشاط مسجل في هذه الفترة',
    en: 'No training activity in this window',
  );
  String get activityEmptySubtitle => _pick(
    ar: 'تظهر الأيام التي لا تحتوي على تمارين بصفر نشاط. سجّل جلسة لتبدأ السلسلة.',
    en: 'Days without workouts count as 0. Log a session to build your streak.',
  );
  String activeDaysOfWindow(int active, int total) => '$active/$total';
  String get muscleVolumeTitle =>
      _pick(ar: 'حجم التدريب حسب العضلة', en: 'Muscle Volume');
  String get muscleVolumeEmptyTitle => _pick(
    ar: 'لا توجد بيانات حجم عضلي لهذه الفترة',
    en: 'No muscle volume logged for this period',
  );
  String get muscleVolumeEmptySubtitle => _pick(
    ar: 'أكمل تمريناً واحداً على الأقل لعرض توزيع المجموعات والحجم.',
    en: 'Log a workout to view sets and volume per muscle group.',
  );
  String get exerciseProgressTitle =>
      _pick(ar: 'تطور 1RM للتمرين', en: 'Exercise 1RM Progress');
  String get selectExerciseButton =>
      _pick(ar: 'اختر تمريناً', en: 'Select Exercise');
  String get changeExerciseButton =>
      _pick(ar: 'تغيير التمرين', en: 'Change Exercise');
  String get exerciseProgressEmptyPrompt => _pick(
    ar: 'اختر تمريناً من جلساتك أو المكتبة لعرض منحنى تطور الـ 1RM التقديري.',
    en: 'Choose a logged or library exercise to inspect its estimated 1RM curve.',
  );
  String get exerciseProgressNoPoints => _pick(
    ar: 'لا توجد بيانات 1RM مسجلة لهذا التمرين بعد.',
    en: 'No 1RM progression history recorded for this exercise yet.',
  );
  String get recentExercisesLabel =>
      _pick(ar: 'تمارينك الأخيرة', en: 'Recent Exercises');

  // Phase 5: AI Coach
  String get coachSubtitle => _pick(
    ar: 'توصيات مبنية على بياناتك ومحادثة فورية',
    en: 'Data-driven advice & interactive coaching chat',
  );
  String get coachTabAdvice => _pick(ar: 'التوصية', en: 'Advice');
  String get coachTabChat => _pick(ar: 'المحادثة', en: 'Chat');
  String get chatPersonalContext => _pick(
    ar: 'تخصيص الإجابات باستخدام بياناتي',
    en: 'Personalize replies with my data',
  );
  String get chatPersonalContextDisclosure => _pick(
    ar: 'عند التفعيل، أوافق على مشاركة العمر والطول والوزن والهدف والمستوى وملخصات التمارين والتغذية والماء والتقديرات المحفوظة مع مزوّد الذكاء الاصطناعي في المحادثات. قد يحتفظ بها. يمكنك الإيقاف في أي وقت. استخدم بيانات محاكاة.',
    en: 'While enabled, share age, height, weight, goal, experience, training, nutrition, water and saved estimate summaries with the AI provider in chats. It may retain them. Turn off at any time. Use simulated data.',
  );
  String get chatCalculateNutrition => _pick(
    ar: 'احسب سعرات الحفاظ لهذه المحادثة',
    en: 'Calculate maintenance for this chat',
  );
  String get chatNutritionAttached => _pick(
    ar: 'تم إرفاق تقدير التغذية لهذه الرسالة',
    en: 'Nutrition estimate attached for this message',
  );
  String get chatNutritionConsent => _pick(
    ar: 'أوافق على مشاركة تقدير الحفاظ ونطاقات المغذيات مع مزوّد الذكاء الاصطناعي لهذه الرسالة. قد يحتفظ بها.',
    en: 'I agree to share this maintenance estimate and nutrient ranges with the AI provider for this message. It may retain them.',
  );
  String get chatAttachNutrition =>
      _pick(ar: 'أرفق التقدير بالمحادثة', en: 'Attach estimate to chat');
  String get personalAdviceTitle =>
      _pick(ar: 'التوصية الشخصية الأسبوعية', en: 'Personal Coaching Advice');
  String get personalAdviceDescription => _pick(
    ar: 'يراجع المدرب سجلّ تمارينك ويحسب احتياجاتك الغذائية تلقائياً بعد إعداد التغذية.',
    en: 'The coach reviews your training and automatically calculates nutrition needs after setup.',
  );
  String get planConsent => _pick(
    ar: 'أوافق على حفظ إعدادات الحساب على هذا الجهاز وإعادة حساب التغذية عند طلب التوصية. أوافق على مشاركة التقدير ونطاقات المغذيات المتاحة مع مزوّد الذكاء الاصطناعي، الذي قد يحتفظ بها. يمكنني إيقاف ذلك من الإعدادات. لن تُرسل إجابات الأهلية أو سجلّات الوجبات للمزوّد.',
    en: 'I agree to save this setup on this device and recalculate nutrition when I request advice. I agree to share estimates and available nutrient ranges with the AI provider, which may retain them. I can disable this in Settings. Screening answers and meal logs stay private from the provider.',
  );
  String get weeklyNutritionSetup =>
      _pick(ar: 'إعداد التغذية التلقائي', en: 'Automatic nutrition setup');
  String get weeklyNutritionSetupIntro => _pick(
    ar: 'أكمل بياناتك مرة واحدة لإضافة تقدير غذائي جديد عند كل طلب توصية. حدّث الإعداد من الإعدادات إذا تغيّر نشاطك أو وضعك الصحي.',
    en: 'Complete your setup once to include a fresh nutrition estimate with each request. Update your setup in Settings if your activity or health changes.',
  );
  String get weeklyTrainingOnly =>
      _pick(ar: 'التدريب فقط', en: 'Training only');
  String get weeklyNutritionEnabled => _pick(
    ar: 'يُحسب تقدير التغذية تلقائياً عند طلب التوصية.',
    en: 'Nutrition is recalculated automatically when you request advice.',
  );
  String get weeklyNutritionDisabled => _pick(
    ar: 'أكمل الإعداد لإضافة التغذية إلى توصياتك.',
    en: 'Complete setup to include nutrition in your advice.',
  );
  String get weeklyNutritionDisable => _pick(
    ar: 'إيقاف وإعادة إعداد التغذية',
    en: 'Disable and reset nutrition setup',
  );
  String get combinedPlan =>
      _pick(ar: 'أنشئ توصية التدريب والتغذية', en: 'Create combined plan');
  String get rulesOnlyPlan => _pick(
    ar: 'النتائج من الأنظمة الخبيرة. لم يتوفر ترتيب المدرب الذكي للخطوات.',
    en: 'Expert system results are shown. AI prioritisation was unavailable.',
  );
  String get generateAdviceButton =>
      _pick(ar: 'احصل على التوصية', en: 'Get Advice');
  String get refreshAdviceButton =>
      _pick(ar: 'تحديث التوصية', en: 'Refresh Advice');
  String get adviceSummaryTitle =>
      _pick(ar: 'ملخص البيانات المعتمد', en: 'Data Summary Used');
  String get coachChatTitle => _pick(ar: 'محادثة المدرب', en: 'Coach Chat');
  String get clearChatTooltip => _pick(ar: 'مسح المحادثة', en: 'Clear chat');
  String get clearChatDialogTitle =>
      _pick(ar: 'مسح سجل المحادثة؟', en: 'Clear Chat History?');
  String get clearChatDialogBody => _pick(
    ar: 'سيتم حذف المحادثة المحفوظة محلياً على هذا الجهاز.',
    en: 'This will remove the locally saved conversation on this device.',
  );
  String get chatEmptyTitle =>
      _pick(ar: 'اسأل مدربك الذكي', en: 'Ask Your AI Coach');
  String get chatEmptySubtitle => _pick(
    ar: 'اطرح أسئلة عن تمارينك أو أهدافك الغذائية أو توزيع الماكروز (حتى ١٠٠٠ حرف للرسالة).',
    en: 'Ask about your training split, recovery, or daily nutrition (up to 1000 chars per message).',
  );
  String get chatInputHint =>
      _pick(ar: 'اكتب سؤالك للمدرب...', en: 'Ask your coach...');
  String get sendMessageTooltip => _pick(ar: 'إرسال', en: 'Send');
  String get messageTooLongError => _pick(
    ar: 'الحد الأقصى للرسالة هو ١٠٠٠ حرف.',
    en: 'Messages cannot exceed 1000 characters.',
  );
  String chatCharCount(int count, int max) => '$count / $max';
  String get coachTypingIndicator =>
      _pick(ar: 'المدرب يكتب...', en: 'Coach is thinking...');
  String get newChatLabel => _pick(ar: 'محادثة جديدة', en: 'New Chat');
  String get chatHistoryTitle => _pick(ar: 'سجل المحادثات', en: 'Chat History');
  String get noChatHistoryTitle =>
      _pick(ar: 'لا توجد محادثات محفوظة بعد', en: 'No saved conversations yet');
  String get noChatHistorySubtitle => _pick(
    ar: 'ابدأ محادثة مع المدرب الذكي وسيتم حفظها تلقائياً هنا.',
    en: 'Start chatting with your AI Coach and your sessions will be saved here.',
  );
  String get deleteChatSessionTooltip =>
      _pick(ar: 'حذف المحادثة', en: 'Delete conversation');
  String get activeChatBadge => _pick(ar: 'الحالية', en: 'Active');
  String messagesCountLabel(int count) => _pick(
    ar: count == 1 ? 'رسالة واحدة' : '$count رسائل',
    en: count == 1 ? '1 message' : '$count messages',
  );
  String get untitledChatTitle =>
      _pick(ar: 'محادثة مع المدرب', en: 'Coach Conversation');

  String translateAdviceSummaryKey(String key) {
    final normalized = key.trim().toLowerCase();
    switch (normalized) {
      case 'days':
        return _pick(ar: 'الأيام', en: 'Days');
      case 'workouts_completed':
      case 'workouts':
        return _pick(ar: 'التمارين', en: 'Workouts');
      case 'total_sets':
      case 'sets':
        return _pick(ar: 'المجموعات', en: 'Sets');
      case 'total_volume_kg':
      case 'volume_kg':
        return _pick(ar: 'الحجم (كغ)', en: 'Volume (kg)');
      case 'meals_logged':
      case 'meals':
        return _pick(ar: 'الوجبات', en: 'Meals');
      case 'avg_daily_calories':
      case 'avg_calories':
        return _pick(ar: 'متوسط السعرات', en: 'Avg Calories');
      case 'avg_protein_g':
      case 'protein_g':
        return _pick(ar: 'متوسط البروتين (غ)', en: 'Avg Protein (g)');
      case 'goal':
        return _pick(ar: 'الهدف', en: 'Goal');
      case 'age':
        return _pick(ar: 'العمر', en: 'Age');
      case 'weight_kg':
      case 'weight':
        return _pick(ar: 'الوزن (كغ)', en: 'Weight (kg)');
      case 'height_cm':
      case 'height':
        return _pick(ar: 'الطول (سم)', en: 'Height (cm)');
      case 'period_days':
        return _pick(ar: 'أيام الفترة', en: 'Period Days');
      case 'days_with_meals_logged':
      case 'meal_days':
        return _pick(ar: 'أيام تسجيل الوجبات', en: 'Days With Meals Logged');
      case 'days_with_workouts':
      case 'active_days':
        return _pick(ar: 'أيام التمرين', en: 'Active Training Days');
      case 'prs_hit':
      case 'pr_count':
      case 'prs':
        return _pick(ar: 'الأرقام القياسية', en: 'PRs Hit');
      case 'top_muscle':
      case 'top_muscle_group':
      case 'primary_muscle':
        return _pick(ar: 'العضلة الأكثر تدريباً', en: 'Top Muscle');
      case 'muscle_group':
        return _pick(ar: 'المجموعة العضلية', en: 'Muscle Group');
      case 'avg_carbs_g':
      case 'carbs_g':
        return _pick(ar: 'متوسط الكربوهيدرات (غ)', en: 'Avg Carbs (g)');
      case 'avg_fat_g':
      case 'fat_g':
        return _pick(ar: 'متوسط الدهون (غ)', en: 'Avg Fat (g)');
      case 'total_meals':
        return _pick(ar: 'إجمالي الوجبات', en: 'Total Meals');
      case 'total_calories':
        return _pick(ar: 'إجمالي السعرات', en: 'Total Calories');
      case 'consistency':
      case 'consistency_pct':
        return _pick(ar: 'نسبة الالتزام', en: 'Consistency');
      default:
        return _titleCase(key.replaceAll('_', ' '));
    }
  }

  // Profile & Settings
  String get profileTitle =>
      _pick(ar: 'الملف الشخصي والإعدادات', en: 'Profile & Settings');
  String get accountSectionTitle =>
      _pick(ar: 'الملف الجسدي والهدف', en: 'Body Profile & Goal');
  String get preferencesSectionTitle =>
      _pick(ar: 'التفضيلات والمساعدة', en: 'Preferences & Tour');
  String get profileSaved => _pick(
    ar: 'تم حفظ الملف الشخصي بنجاح',
    en: 'Profile updated successfully',
  );
  String get profilePhotoLabel =>
      _pick(ar: 'الصورة الشخصية', en: 'Profile Photo');
  String get addPhotoAction => _pick(ar: 'إضافة صورة', en: 'Add Photo');
  String get changePhotoAction => _pick(ar: 'تغيير الصورة', en: 'Change Photo');
  String get removePhotoAction => _pick(ar: 'إزالة الصورة', en: 'Remove Photo');
  String get photoUpdatedMessage =>
      _pick(ar: 'تم تحديث الصورة الشخصية', en: 'Profile photo updated');
  String get photoRemovedMessage =>
      _pick(ar: 'تمت إزالة الصورة الشخصية', en: 'Profile photo removed');
  String get photoPickErrorMessage => _pick(
    ar: 'تعذّر قراءة الصورة المختارة. جرّب صورة أخرى.',
    en: 'Could not load the selected image. Try another photo.',
  );
  String get photoTooLargeError => _pick(
    ar: 'حجم الصورة كبير جداً. اختر صورة أصغر.',
    en: 'Selected image is too large. Please choose a smaller photo.',
  );
  String get serverUrlLabel =>
      _pick(ar: 'عنوان الخادم (Base URL)', en: 'Server Base URL');
  String get serverUrlHint => 'http://127.0.0.1:8000';
  String get usbPhone => _pick(ar: 'هاتف عبر USB', en: 'USB phone');
  String get androidEmulator =>
      _pick(ar: 'محاكي أندرويد', en: 'Android emulator');
  String get serverUrlHelper => _pick(
    ar: 'استخدم 127.0.0.1 مع تحويل المنفذ عبر USB، أو 10.0.2.2 للمحاكي، أو عنوان الكمبيوتر المحلي عبر Wi-Fi.',
    en: 'Use 127.0.0.1 with USB port forwarding, 10.0.2.2 on the emulator, or your computer’s LAN IP over Wi-Fi.',
  );
  String get applyUrl => _pick(ar: 'حفظ العنوان', en: 'Apply URL');
  String get resetUrl => _pick(ar: 'استعادة الافتراضي', en: 'Reset Default');
  String get serverUrlSaved =>
      _pick(ar: 'تم تحديث عنوان الخادم', en: 'Server base URL updated');
  String get serverUrlReset => _pick(
    ar: 'تمت استعادة عنوان الخادم الافتراضي',
    en: 'Server base URL reset to default',
  );
  String get serverUrlInvalid => _pick(
    ar: 'يجب أن يبدأ العنوان بـ http:// أو https://',
    en: 'URL must start with http:// or https://',
  );
  String get logout => _pick(ar: 'تسجيل الخروج', en: 'Log Out');
  String get signOut => _pick(ar: 'تسجيل خروج', en: 'Sign Out');
  String get signOutSubtitle => _pick(
    ar: 'إنهاء الجلسة الحالية مع حفظ بياناتك المحلية للعودة لاحقاً',
    en: 'End your active session while preserving your local data',
  );
  String get signOutConfirmTitle =>
      _pick(ar: 'تأكيد تسجيل الخروج', en: 'Sign Out?');
  String get signOutConfirmBody => _pick(
    ar: 'سيتم إنهاء جلستك الحالية والعودة إلى شاشة الترحيب. ستبقى بياناتك المحلية محفوظة لحسابك عند تسجيل الدخول مجدداً.',
    en: 'You will be signed out to the welcome screen. Your per-account local data will stay preserved when you sign back in.',
  );
  String get switchAccount => _pick(ar: 'تبديل الحساب', en: 'Switch Account');
  String get switchAccountSubtitle => _pick(
    ar: 'الخروج من الحساب الحالي وتسجيل الدخول بحساب آخر',
    en: 'Exit the current session and sign in with another account',
  );
  String get switchAccountConfirmTitle =>
      _pick(ar: 'تبديل الحساب', en: 'Switch Account?');
  String get switchAccountConfirmBody => _pick(
    ar: 'سيتم إنهاء الجلسة الحالية وفتح شاشة تسجيل الدخول لاختيار حساب آخر، مع الحفاظ على بيانات حسابك الحالي.',
    en: 'This will end your current session and open the login screen so you can sign into another account.',
  );
  String get accountControlsSectionTitle =>
      _pick(ar: 'التحكم بالحساب', en: 'Account Controls');
  String get replayAppTour =>
      _pick(ar: 'إعادة الجولة التعريفية', en: 'Replay App Tour');
  String get replayAppTourSubtitle => _pick(
    ar: 'استعرض الجولة التفاعلية للتعرّف على أقسام التطبيق خطوة بخطوة',
    en: 'Take the interactive step-by-step tour of every section again',
  );
  String get appVersionLabel => _pick(ar: 'إصدار التطبيق', en: 'App Version');
  String get appVersionValue => 'v1.0.0 (1)';
  String get developerOptionsTitle =>
      _pick(ar: 'خيارات المطوّر', en: 'Developer Options');
  String get developerOptionsUnlocked =>
      _pick(ar: 'تم تفعيل خيارات المطوّر', en: 'Developer options unlocked');
  String get developerOptionsHide => _pick(ar: 'إخفاء', en: 'Hide');

  // Phase 7B: Dedicated Settings Screen
  String get settingsTitle => _pick(ar: 'الإعدادات', en: 'Settings');
  String get settingsLanguageDisplaySection =>
      _pick(ar: 'اللغة', en: 'Language');
  String get settingsWorkoutWeightsSection =>
      _pick(ar: 'التمارين والأوزان', en: 'Workout & Weights');
  String get weightPrecisionLabel =>
      _pick(ar: 'دقة الوزن', en: 'Weight Precision');
  String get weightStepLabel =>
      _pick(ar: 'خطوة زيادة الوزن', en: 'Weight Step');
  String get settingsSoundFeedbackSection =>
      _pick(ar: 'الصوت والتفاعل', en: 'Sound & Feedback');
  String get soundEffectsLabel =>
      _pick(ar: 'المؤثرات الصوتية', en: 'Sound Effects');
  String get soundEffectsSubtitle => _pick(
    ar: 'أصوات النقرات والمسطرة والتنبيهات داخل التطبيق',
    en: 'UI taps, ruler ticks, timer & workout chimes',
  );
  String get typingSoundLabel => _pick(ar: 'صوت الكتابة', en: 'Typing sound');
  String get typingSoundSubtitle => _pick(
    ar: 'نقرة خفيفة في حقول البريد الإلكتروني وكلمة المرور فقط',
    en: 'Soft clicks in email and password fields only',
  );
  String get settingsRestTimerSection =>
      _pick(ar: 'تنبيهات مؤقت الراحة', en: 'Rest Timer Alerts');
  String get restVibrationLabel =>
      _pick(ar: 'الاهتزاز عند الانتهاء', en: 'Vibration on Finish');
  String get restFlashLabel =>
      _pick(ar: 'وميض الشاشة عند الانتهاء', en: 'Screen Flash on Finish');
  String get restSoundCueLabel => _pick(
    ar: 'صوت العدّ التنازلي وانتهاء الراحة',
    en: 'Countdown and finish sounds',
  );
  String get settingsStreakFreezeSection =>
      _pick(ar: 'حماية السلسلة', en: 'Streak protection');
  String get streakFreezeEnableLabel =>
      _pick(ar: 'تجميد السلسلة', en: 'Freeze streak');
  String get streakFreezeEnableSubtitle => _pick(
    ar: 'تبدأ الحماية اليوم. أيام التجميد لا تُحسب كتمارين.',
    en: 'Protection starts today. Frozen days don’t count as workouts.',
  );
  String get streakFreezeDuration => _pick(
    ar: 'مدة التجميد من 1 إلى 30 يومًا',
    en: 'Freeze duration in days (1–30)',
  );
  String get streakFreezeAddDay => _pick(ar: 'إضافة يوم', en: 'Add one day');
  String get streakFreezeRemoveDay =>
      _pick(ar: 'إنقاص يوم', en: 'Remove one day');
  String streakFreezeThrough(String date, int left) => _pick(
    ar: 'الحماية حتى $date\nالأيام المتبقية بما فيها اليوم: $left',
    en: 'Protected through $date\nDays left including today: $left',
  );
  String get aboutAppTitle => _pick(ar: 'حول التطبيق', en: 'About App');

  // Phase 7B: Home Weekly Strip, Templates, Schedule & Streak
  String get weeklyPlanTitle => _pick(ar: 'خطة الأسبوع', en: 'Weekly Plan');
  String get todayRestDayTitle =>
      _pick(ar: 'اليوم: يوم راحة', en: 'Today: Rest Day');
  String get todayRestDaySubtitle => _pick(
    ar: 'يوم استشفاء — أو ابدأ تمريناً مختلفاً إذا أردت التدريب اليوم.',
    en: 'Recovery day — or choose a workout if you want to lift today.',
  );
  String todayPlannedLabel(String name) =>
      _pick(ar: 'اليوم: $name', en: 'Today: $name');
  String get chooseDifferentWorkout =>
      _pick(ar: 'اختر تمريناً آخر', en: 'Choose different workout');
  String get startPlannedWorkout =>
      _pick(ar: 'بدء التمرين', en: 'Start Workout');
  String get starterTemplatesTitle =>
      _pick(ar: 'قوالب التمارين', en: 'Starter Templates');
  String get weeklyScheduleTitle =>
      _pick(ar: 'الجدول الأسبوعي', en: 'Weekly Schedule');
  String get restDayLabel => _pick(ar: 'يوم راحة', en: 'Rest Day');
  String get tapDayToScheduleHint => _pick(
    ar: 'اضغط على أي يوم لتعيين قالب تمرين أو يوم راحة',
    en: 'Tap any day to assign a template or rest day',
  );
  String assignDayTitle(String dayName) =>
      _pick(ar: 'تعيين $dayName', en: 'Schedule $dayName');
  String get streakCardTitle =>
      _pick(ar: 'سلسلة الالتزام', en: 'Workout Streak');
  String get consecutiveWeeksLabel =>
      _pick(ar: 'أسابيع متتالية', en: 'Week Streak');
  String get consecutiveDaysLabel =>
      _pick(ar: 'أيام متتالية', en: 'Day Streak');
  String get thisWeekLabel => _pick(ar: 'هذا الأسبوع', en: 'This Week');
  String get totalWorkoutsLabel => _pick(ar: 'الإجمالي', en: 'Total');
  String get streakFreezeActiveBadge =>
      _pick(ar: 'الحماية مفعّلة', en: 'Freeze On');
  String exercisesCountShort(int count) =>
      _pick(ar: '$count تمارين', en: '$count exercises');

  String weekdayShort(int weekday) {
    const arDays = ['إث', 'ثل', 'أر', 'خم', 'جم', 'سب', 'أح'];
    const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final idx = (weekday - 1).clamp(0, 6);
    return isArabic ? arDays[idx] : enDays[idx];
  }

  String weekdayFull(int weekday) {
    const arDays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const enDays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final idx = (weekday - 1).clamp(0, 6);
    return isArabic ? arDays[idx] : enDays[idx];
  }

  // Phase 7B: Progress 3-Tab Upgrade (Overview, Body, Lifts)
  String get progressTabOverview => _pick(ar: 'نظرة عامة', en: 'Overview');
  String get progressTabBody => _pick(ar: 'الجسم', en: 'Body');
  String get progressTabLifts => _pick(ar: 'الرفعات', en: 'Lifts');
  String get heatmapMetricWorkouts => _pick(ar: 'التمارين', en: 'Workouts');
  String get heatmapMetricSets => _pick(ar: 'المجموعات', en: 'Sets');
  String get heatmapMetricVolume => _pick(ar: 'الحجم كغ', en: 'Volume kg');
  String get bodyWeightLogTitle =>
      _pick(ar: 'سجل وزن الجسم', en: 'Body Weight Log');
  String get logWeightButton => _pick(ar: 'تسجيل الوزن', en: 'Log Weight');
  String get bodyWeightEmptyTitle => _pick(
    ar: 'لا توجد قياسات وزن مسجلة بعد',
    en: 'No body weight entries yet',
  );
  String get bodyWeightEmptySubtitle => _pick(
    ar: 'سجّل وزنك بانتظام لمتابعة منحنى التطور مع تمارينك.',
    en: 'Log your weight periodically to track your trend alongside lifts.',
  );
  String get latestWeightLabel => _pick(ar: 'آخر وزن', en: 'Latest');
  String get weightSavedMessage =>
      _pick(ar: 'تم حفظ قياس الوزن', en: 'Body weight entry saved');
  String get fitnessCalculatorsTitle =>
      _pick(ar: 'الحاسبات الرياضية', en: 'Fitness Calculators');
  String get bmiCalculatorTitle =>
      _pick(ar: 'مؤشر كتلة الجسم (BMI)', en: 'Body Mass Index (BMI)');
  String get bmiUnderweight => _pick(ar: 'نقص وزن', en: 'Underweight');
  String get bmiNormal => _pick(ar: 'وزن طبيعي', en: 'Normal');
  String get bmiOverweight => _pick(ar: 'وزن زائد', en: 'Overweight');
  String get bmiObese => _pick(ar: 'سمنة', en: 'Obese');
  String get baselineCaloriesTitle =>
      _pick(ar: 'تقدير السعرات الأساسية', en: 'Estimated Baseline Calories');
  String get baselineCaloriesSubtitle => _pick(
    ar: 'تقدير تقريبي بناءً على بيانات ملفك الشخصي ومستوى النشاط.',
    en: 'Approximate estimate from your profile metrics and activity level.',
  );
  String get bmrLabel => _pick(ar: 'الأيض الأساسي', en: 'Base (BMR)');
  String get maintenanceCaloriesLabel =>
      _pick(ar: 'سعرات الثبات', en: 'Maintenance');
  String get goalCaloriesLabel => _pick(ar: 'حسب الهدف', en: 'Goal Target');
  String get activitySedentary => _pick(ar: 'قليل الحركة', en: 'Sedentary');
  String get activityModerate => _pick(ar: 'نشاط متوسط', en: 'Moderate');
  String get activityActive => _pick(ar: 'نشاط عالي', en: 'Active');
  String get completeProfileForEstimate => _pick(
    ar: 'أدخل الوزن والطول والعمر في الملف الشخصي لعرض التقدير.',
    en: 'Add weight, height, and age in Profile to calculate estimates.',
  );

  // Phase 7C Polish: Avatar Cropper, Chat Rename, Heatmap Dates
  String get cropAvatarTitle =>
      _pick(ar: 'تأطير الصورة الشخصية', en: 'Frame Profile Photo');
  String get cropAvatarHint => _pick(
    ar: 'اسحب للتحريك وقرّب أو مرّر للتكبير',
    en: 'Drag to move and pinch or scroll to zoom',
  );
  String get confirmAction => _pick(ar: 'اعتماد', en: 'Confirm');
  String get zoomInTooltip => _pick(ar: 'تكبير', en: 'Zoom in');
  String get zoomOutTooltip => _pick(ar: 'تصغير', en: 'Zoom out');
  String get resetCropTooltip => _pick(ar: 'إعادة ضبط', en: 'Reset');
  String get renameChatTooltip =>
      _pick(ar: 'إعادة تسمية المحادثة', en: 'Rename conversation');
  String get renameChatDialogTitle =>
      _pick(ar: 'إعادة تسمية المحادثة', en: 'Rename Conversation');
  String get chatTitleLabel =>
      _pick(ar: 'عنوان المحادثة', en: 'Conversation Title');
  String get chatTitleHint => _pick(
    ar: 'مثال: خطة التضخيم الأسبوعية',
    en: 'e.g. Weekly Hypertrophy Plan',
  );
  String get chatRenamedMessage =>
      _pick(ar: 'تم تحديث اسم المحادثة', en: 'Conversation renamed');
  String get tapDayForDetailsHint => _pick(
    ar: 'اضغط على أي يوم لعرض التفاصيل',
    en: 'Tap any day to inspect details',
  );

  String monthShort(int month) {
    const arMonths = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final idx = (month - 1).clamp(0, 11);
    return isArabic ? arMonths[idx] : enMonths[idx];
  }

  /// Translates known muscle/goal strings inside AI Coach summary cards.
  String translateSummaryValueIfKnown(String key, String value) {
    final normalizedKey = key.trim().toLowerCase();
    final normalizedVal = value.trim().toLowerCase();
    if (normalizedKey == 'goal') {
      return translateGoal(value);
    }
    if (_muscleAr.containsKey(normalizedVal)) {
      return translateMuscle(value);
    }
    if (_goalAr.containsKey(normalizedVal)) {
      return translateGoal(value);
    }
    return value;
  }

  // Phase 6: Rest Timer (Workout Session)
  String get restTimerTitle => _pick(ar: 'مؤقت الراحة', en: 'Rest Timer');
  String restSecondsShort(int seconds) =>
      _pick(ar: '$seconds ث', en: '${seconds}s');
  String get restAdjustMinus15 => _pick(ar: '-15 ث', en: '-15s');
  String get restAdjustPlus15 => _pick(ar: '+15 ث', en: '+15s');
  String get restStart => _pick(ar: 'ابدأ', en: 'Start');
  String get restPause => _pick(ar: 'إيقاف مؤقت', en: 'Pause');
  String get restResume => _pick(ar: 'استئناف', en: 'Resume');
  String get restReset => _pick(ar: 'إعادة', en: 'Reset');
  String get restSkip => _pick(ar: 'تخطي', en: 'Skip');
  String get restStatusReady =>
      _pick(ar: 'جاهز بين المجموعات', en: 'Ready between sets');
  String get restStatusRunning => _pick(ar: 'وقت الراحة...', en: 'Resting...');
  String get restStatusPaused => _pick(ar: 'متوقف مؤقتاً', en: 'Paused');
  String get restStatusFinished => _pick(
    ar: 'انتهى وقت الراحة — جاهز للمجموعة التالية!',
    en: 'Rest complete — ready for your next set!',
  );

  // Phase 6 & Interactive Post-Login Guided Walkthrough
  String get tourSkip => _pick(ar: 'تخطي', en: 'Skip');
  String get tourSkipAll => _pick(ar: 'تخطي الكل', en: 'Skip All');
  String get tourPrevious => _pick(ar: 'السابق', en: 'Previous');
  String get tourDone => _pick(ar: 'تم', en: 'Done');
  String tourStepCounter(int current, int total) => '$current / $total';
  String get tourWelcomeBadge => _pick(ar: 'جولة سريعة', en: 'QUICK TOUR');
  String get tourWelcomeTitle =>
      _pick(ar: 'مرحباً بك في IRON COACH', en: 'Welcome to IRON COACH');
  String get tourWelcomeSubtitle => _pick(
    ar: 'سنأخذك في جولة سريعة خطوة بخطوة لنوضح لك كيفية استخدام أقسام التمارين والتغذية والتقدم والمدرب الذكي والإعدادات.',
    en: 'Take a quick step-by-step tour to see how to use Workouts, Nutrition, Progress, AI Coach, and Profile & Settings.',
  );
  String get tourWelcomeHint => _pick(
    ar: 'اضغط «التالي» للانتقال إلى كل قسم تلقائياً، أو «تخطي الكل» للبدء فوراً.',
    en: 'Tap Next to navigate through each section automatically, or Skip All to jump straight in.',
  );
  String get tourNutritionTitle => _pick(ar: 'التغذية', en: 'Nutrition');
  String get tourNutritionBody => _pick(
    ar: 'سجّل وجباتك اليومية وتابع السعرات والبروتين والكربوهيدرات والدهون، مع تصفح الأطعمة والوجبات المخصصة.',
    en: 'Log daily meals, browse foods, save custom meals, and track calories, protein, carbs, and fats.',
  );
  String get tourWorkoutsTitle => _pick(ar: 'التمارين', en: 'Workouts');
  String get tourWorkoutsBody => _pick(
    ar: 'تصفح مكتبة التمارين وسجّل جلساتك ومجموعاتك مع حساب الـ 1RM التلقائي ومؤقت الراحة.',
    en: 'Browse exercises, start or log workout sessions, track sets with auto 1RM, and use the rest timer.',
  );
  String get tourProgressTitle => _pick(ar: 'التقدم', en: 'Progress');
  String get tourProgressBody => _pick(
    ar: 'راقب إحصائياتك عبر خريطة الالتزام وتطور أوزانك وحجم العضلات وتتبع وزن الجسم.',
    en: 'Track your stats, consistency heatmap, muscle volume, body weight history, and 1RM trends.',
  );
  String get tourCoachTitle => _pick(ar: 'المدرب الذكي', en: 'AI Coach');
  String get tourCoachBody => _pick(
    ar: 'احصل على نصائح أسبوعية مخصصة وابدأ محادثة ذكية مع مدربك بناءً على تمارينك وتغذيتك.',
    en: 'Get personalized weekly advice and chat with your smart AI coach based on your training logs.',
  );
  String get tourProfileTitle =>
      _pick(ar: 'الملف الشخصي والإعدادات', en: 'Profile & Settings');
  String get tourProfileBody => _pick(
    ar: 'حدّث هدفك وبياناتك الجسدية، واضبط اللغة والتفضيلات، وتحكم في تسجيل الخروج أو تبديل الحساب وإعادة الجولة.',
    en: 'Manage your profile metrics, app preferences, replay this tour, or sign out and switch accounts.',
  );
  String get startupConnectionError => _pick(
    ar: 'تعذّر التحقق من الجلسة الحالية. تأكد من تشغيل الخادم واتصال الشبكة.',
    en: 'Could not verify your session. Check that the backend server is reachable.',
  );
  String get signOutAndSwitch =>
      _pick(ar: 'تسجيل الخروج والعودة', en: 'Sign Out & Return');

  // API Error Messages
  String errorForStatus(int? statusCode, {String? serverDetail}) {
    final trimmedDetail = serverDetail?.trim();
    switch (statusCode) {
      case 401:
        if (trimmedDetail != null &&
            trimmedDetail.toLowerCase().contains('incorrect')) {
          return _pick(
            ar: 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
            en: 'Incorrect email or password.',
          );
        }
        return _pick(
          ar: 'انتهت الجلسة أو يلزم تسجيل الدخول للمتابعة.',
          en: 'Your session expired or you need to sign in.',
        );
      case 404:
        return _pick(
          ar: 'العنصر المطلوب غير موجود.',
          en: 'The requested item was not found.',
        );
      case 409:
        return _pick(
          ar: 'هذا البريد الإلكتروني مسجل مسبقاً. يرجى تسجيل الدخول.',
          en: 'This email is already registered. Please sign in.',
        );
      case 422:
        if (trimmedDetail != null && trimmedDetail.isNotEmpty) {
          return _pick(
            ar: 'بيانات غير صالحة: $trimmedDetail',
            en: 'Invalid input: $trimmedDetail',
          );
        }
        return _pick(
          ar: 'البيانات المدخلة غير صالحة. تحقق من الحقول وأعد المحاولة.',
          en: 'Invalid input. Please check the fields and try again.',
        );
      case 429:
        return _pick(
          ar: trimmedDetail != null && trimmedDetail.isNotEmpty
              ? 'تم بلوغ الحد اليومي للذكاء الاصطناعي ($trimmedDetail). يمكنك متابعة التمرين والتغذية بشكل طبيعي.'
              : 'تم بلوغ الحد اليومي لاستخدام الذكاء الاصطناعي. حاول مجدداً لاحقاً.',
          en: trimmedDetail != null && trimmedDetail.isNotEmpty
              ? trimmedDetail
              : 'Daily AI allowance reached. Please try again tomorrow.',
        );
      case 502:
        if (trimmedDetail == 'The AI provider returned an error (HTTP 503).') {
          return _pick(
            ar: 'مزوّد الذكاء الاصطناعي غير متاح مؤقتاً. حاول بعد قليل.',
            en: 'The AI provider is temporarily unavailable. Try again shortly.',
          );
        }
        final hasCustom502 =
            trimmedDetail != null &&
            trimmedDetail.isNotEmpty &&
            trimmedDetail != 'AI provider error';
        return _pick(
          ar: hasCustom502
              ? 'تعذّر الاتصال بمزوّد الذكاء الاصطناعي ($trimmedDetail). حاول مرة أخرى.'
              : 'تعذّر الاتصال بمزوّد الذكاء الاصطناعي حالياً. حاول مرة أخرى.',
          en: hasCustom502
              ? trimmedDetail
              : 'AI provider returned an error. Please retry shortly.',
        );
      case 504:
        final hasCustom504 =
            trimmedDetail != null &&
            trimmedDetail.isNotEmpty &&
            trimmedDetail != 'AI provider timeout';
        return _pick(
          ar: hasCustom504
              ? 'استغرق مزوّد الذكاء الاصطناعي وقتاً طويلاً ($trimmedDetail). حاول مجدداً.'
              : 'استغرق مزوّد الذكاء الاصطناعي وقتاً طويلاً للرد. حاول مجدداً.',
          en: hasCustom504
              ? trimmedDetail
              : 'AI provider timed out. Please try again.',
        );
      default:
        if (trimmedDetail != null && trimmedDetail.isNotEmpty) {
          return trimmedDetail;
        }
        return _pick(
          ar: 'حدث خطأ غير متوقع. يرجى المحاولة مجدداً.',
          en: 'An unexpected error occurred. Please try again.',
        );
    }
  }

  String get networkError => _pick(
    ar: 'تعذّر الاتصال بالخادم. تحقق من الشبكة وعنوان الخادم.',
    en: 'Unable to reach the server. Check your network and server URL.',
  );

  String get timeoutError => _pick(
    ar: 'انتهت مهلة الاتصال بالخادم. يرجى المحاولة مرة أخرى.',
    en: 'Connection timed out. Please try again.',
  );

  // Guest Mode
  String get continueAsGuest =>
      _pick(ar: 'المتابعة كزائر', en: 'Continue as Guest');
  String get guestModeBadge => _pick(ar: 'وضع الزائر', en: 'Guest Mode');
  String get guestDisplayName => _pick(ar: 'زائر', en: 'Guest');
  String get guestGreeting =>
      _pick(ar: 'أهلاً بك في وضع الزائر', en: 'Exploring as Guest');
  String get signInOrCreateAccount =>
      _pick(ar: 'تسجيل الدخول / إنشاء حساب', en: 'Sign In / Create Account');
  String get guestGateTitle => _pick(
    ar: 'سجّل الدخول لفتح جميع الميزات',
    en: 'Sign in to unlock full access',
  );
  String get guestGateSubtitle => _pick(
    ar: 'أنشئ حساباً أو سجّل الدخول لحفظ تمارينك، متابعة تغذيتك، والتحدث مع المدرب الذكي.',
    en: 'Create an account or sign in to save your workouts, track nutrition, and chat with your AI Coach.',
  );
  String get continueBrowsingAsGuest =>
      _pick(ar: 'متابعة التصفح كزائر', en: 'Continue Browsing as Guest');
  String get guestProfileBannerSubtitle => _pick(
    ar: 'أنت تتصفح بوضع الزائر. سجّل الدخول لحفظ ملفك الشخصي وبياناتك.',
    en: 'Browsing in read-only mode. Sign in to save your profile, goals, and logs.',
  );
  String get guestAccountLockedHint => _pick(
    ar: 'سجّل الدخول لتعديل الاسم، الهدف، الصورة الشخصية، والقياسات الجسدية.',
    en: 'Sign in to edit your name, avatar, fitness goal, and body metrics.',
  );
  String get guestWorkoutsLockedTitle => _pick(
    ar: 'سجل التمارين للحسابات المسجلة',
    en: 'Workout History Requires an Account',
  );
  String get guestWorkoutsLockedSubtitle => _pick(
    ar: 'يمكنك تصفح مكتبة التمارين وحاسبة 1RM مجاناً، أو تسجيل الدخول لحفظ جلساتك وأرقامك القياسية.',
    en: 'Browse the exercise library and 1RM calculator freely, or sign in to save sessions and PRs.',
  );
  String get guestBrowseExercisesCta =>
      _pick(ar: 'تصفح مكتبة التمارين', en: 'Browse Exercises');
  String get guestNutritionLockedTitle => _pick(
    ar: 'تتبّع الوجبات اليومي للحسابات المسجلة',
    en: 'Meal Tracking Requires an Account',
  );
  String get guestNutritionLockedSubtitle => _pick(
    ar: 'يمكنك البحث في قاعدة الأطعمة وعرض القيم الغذائية، أو تسجيل الدخول لحفظ وجباتك.',
    en: 'Search the nutrition database freely, or sign in to log meals and track daily macros.',
  );
  String get guestBrowseFoodsCta =>
      _pick(ar: 'تصفح قاعدة الأطعمة', en: 'Search Foods Database');
  String get guestProgressLockedTitle =>
      _pick(ar: 'السجلات والتطور الشخصي', en: 'Saved Progress & Activity Logs');
  String get guestProgressLockedSubtitle => _pick(
    ar: 'استخدم الحاسبات الرياضية في تبويب الجسم، أو سجّل الدخول لعرض خريطة النشاط وتطور الرفعات.',
    en: 'Use the Body tab calculators freely, or sign in to view your activity heatmap and 1RM trends.',
  );
  String get guestOpenCalculatorsCta =>
      _pick(ar: 'فتح الحاسبات الرياضية', en: 'Open Fitness Calculators');
  String get guestCoachBannerSubtitle => _pick(
    ar: 'سجّل الدخول للحصول على توصيات أسبوعية مخصصة والدردشة مع المدرب الذكي.',
    en: 'Sign in to unlock personalized weekly advice and interactive AI Coach sessions.',
  );
  String get guestReadOnlyDatabaseNotice => _pick(
    ar: 'تصفح محلي بوضع الزائر • للقراءة فقط',
    en: 'Guest Mode • Read-only preview catalog',
  );

  // Task 1: Session Expiry, Forgot Password, Legal & Account Deletion
  String get sessionExpiredNotice => _pick(
    ar: 'انتهت صلاحية جلستك. يرجى تسجيل الدخول مجدداً.',
    en: 'Your session has expired. Please sign in again.',
  );
  String get forgotPasswordButton =>
      _pick(ar: 'نسيت كلمة المرور؟', en: 'Forgot Password?');
  String get forgotPasswordTitle =>
      _pick(ar: 'نسيت كلمة المرور', en: 'Forgot Password');
  String get forgotPasswordSubtitle => _pick(
    ar: 'أدخل بريد حسابك لطلب رمز إعادة التعيين.',
    en: 'Enter your account email to request a reset code.',
  );
  String get forgotPasswordSubmit => _pick(ar: 'إرسال الرمز', en: 'Send code');
  String get resetPasswordTitle =>
      _pick(ar: 'إعادة تعيين كلمة المرور', en: 'Reset Password');
  String get resetPasswordInstructions => _pick(
    ar: 'إذا كان البريد مرتبطاً بحساب، فسيصلك رمز من 6 أرقام صالح لمدة 10 دقائق.',
    en: 'If this email belongs to an account, you’ll receive a six-digit code valid for 10 minutes.',
  );
  String get resetCodeLabel => _pick(ar: 'رمز التحقق', en: 'Verification code');
  String get resetCodeInvalid =>
      _pick(ar: 'أدخل رمزاً من 6 أرقام.', en: 'Enter a six-digit code.');
  String get resetCodeRejected => _pick(
    ar: 'الرمز غير صالح أو انتهت صلاحيته. تحقق منه أو اطلب رمزاً جديداً.',
    en: 'The code is invalid or expired. Check it or request a new one.',
  );
  String get resetResend => _pick(ar: 'إعادة إرسال الرمز', en: 'Resend code');
  String resetResendWait(int seconds) =>
      _pick(ar: 'إعادة الإرسال بعد $seconds ث', en: 'Resend in ${seconds}s');
  String get changePassword =>
      _pick(ar: 'تغيير كلمة المرور', en: 'Change password');
  String get currentPassword =>
      _pick(ar: 'كلمة المرور الحالية', en: 'Current password');
  String get confirmNewPassword =>
      _pick(ar: 'تأكيد كلمة المرور الجديدة', en: 'Confirm new password');
  String get incorrectPassword => _pick(
    ar: 'كلمة المرور الحالية غير صحيحة. حاول مجدداً.',
    en: 'Incorrect current password. Try again.',
  );
  String get differentPassword => _pick(
    ar: 'اختر كلمة مرور مختلفة عن الحالية.',
    en: 'Choose a different password.',
  );
  String get passwordChanged =>
      _pick(ar: 'تم تغيير كلمة المرور.', en: 'Password changed.');
  String get otherSessions => _pick(
    ar: 'بعد التغيير، سيُسجّل خروجك من الأجهزة الأخرى.',
    en: 'Changing your password signs you out on other devices.',
  );
  String get resetNewPassword =>
      _pick(ar: 'كلمة المرور الجديدة', en: 'New password');
  String get resetConfirmPassword =>
      _pick(ar: 'تأكيد كلمة المرور', en: 'Confirm password');
  String get resetPasswordMismatch =>
      _pick(ar: 'كلمتا المرور غير متطابقتين.', en: 'Passwords do not match.');
  String get resetPasswordLength => _pick(
    ar: 'استخدم من 8 إلى 64 حرفاً وبحد أقصى 72 بايت بترميز UTF-8.',
    en: 'Use 8–64 characters and at most 72 UTF-8 bytes.',
  );
  String get resetPasswordSuccess => _pick(
    ar: 'تم تغيير كلمة المرور. سجّل الدخول بكلمة المرور الجديدة.',
    en: 'Password changed. Sign in with your new password.',
  );
  String get resetChangeEmail =>
      _pick(ar: 'تغيير البريد الإلكتروني', en: 'Change email');
  String get settingsLegalSection =>
      _pick(ar: 'الشروط والخصوصية', en: 'Legal & Policies');
  String get privacyPolicyTitle =>
      _pick(ar: 'سياسة الخصوصية', en: 'Privacy Policy');
  String get privacyPolicySubtitle => _pick(
    ar: 'البيانات التي نحفظها وكيف تطلب حذفها',
    en: 'Stored data and how to request deletion',
  );
  String get termsOfServiceTitle =>
      _pick(ar: 'شروط الخدمة', en: 'Terms of Service');
  String get termsOfServiceSubtitle => _pick(
    ar: 'أهلية الاستخدام وحدود التوصيات',
    en: 'Eligibility and limits of recommendations',
  );
  String get acceptanceLabel => _pick(
    ar: 'قرأت سياسة الخصوصية وشروط الخدمة وأوافق عليهما.',
    en: 'I have read and agree to the Privacy Policy and Terms of Service.',
  );
  String get acceptanceRequired => _pick(
    ar: 'يجب الموافقة على الوثيقتين لإنشاء الحساب.',
    en: 'Accept both documents to create an account.',
  );
  String get legalVersion =>
      _pick(ar: '١٧ كانون الأول ٢٠٢٦', en: '17 December 2026');
  String get legalOperator => _pick(
    ar: 'يدير فريق تطوير IronCoach، نور الدين القليح ومدين شنينة، هذا التطبيق ضمن مشروع تخرّج للاستخدام الأكاديمي فقط.',
    en: 'The IronCoach development team (نور الدين القليح and مدين شنينة) operates this graduation project for academic use only.',
  );
  List<({String heading, String body})> get privacySections => [
    (
      heading: _pick(
        ar: 'بيانات الحساب والنشاط',
        en: 'Account and activity data',
      ),
      body: _pick(
        ar: 'يحفظ الخادم بريدك وبصمة كلمة المرور واسم العرض والعمر والطول والوزن والهدف لإدارة حسابك. نستخدم سجلات التدريب والوجبات والمياه والوزن لعرض التقدم وحساب التوصيات. يحتفظ الخادم أيضاً بالمحادثات والتوصيات التي تحفظها وملاحظاتك عليها.',
        en: 'The server stores your email, password hash, display name, age, height, weight and goal to manage your account. Workout, food, water and weight logs power progress reports and recommendations. Saved conversations, recommendations and feedback remain on the server.',
      ),
    ),
    (
      heading: _pick(ar: 'التخزين على جهازك', en: 'Device storage'),
      body: _pick(
        ar: 'يحتفظ التطبيق ببيانات الجلسة والصورة الشخصية والخطة الأسبوعية ومسودات التمرين على جهازك. قد تبقى التفضيلات واللغة بعد مسح البيانات المحلية.',
        en: 'Session data, your avatar, weekly plan and workout drafts are stored locally. Language and preferences may remain after local data is cleared.',
      ),
    ),
    (
      heading: _pick(ar: 'المدرب الذكي', en: 'AI coach'),
      body: _pick(
        ar: 'عند طلب نصيحة أو محادثة، قد نرسل إلى Gemini ملخص التدريب وسؤالك وسياق المحادثة والتوصية المختارة. عند تفعيل تخصيص الإجابات من الإعدادات، تشارك بموافقتك العمر والطول والوزن والهدف والمستوى وملخصات التمارين والتغذية والماء والتقديرات المحفوظة أثناء المحادثات. يتيح إعداد التغذية التلقائي إرسال تقدير حديث مع كل توصية أسبوعية بعد موافقتك. يمكنك إيقاف الخيارين من الإعدادات. تستبعد الملخصات اسمك وبريدك وإجابات الأهلية وسجلات الوجبات الفردية. يتطلب إرفاق تقدير غذائي حديث بالمحادثة موافقة منفصلة. قد تستخدم Google المدخلات والردود لتحسين خدماتها المجانية وقد يراجعها أشخاص. استخدم بيانات محاكاة ولا ترسل معلومات شخصية أو صحية حساسة.',
        en: 'Advice and chat may send a training summary, your message, prior context and the selected recommendation to Gemini. By enabling personalized replies in Settings, you consent to sharing age, height, weight, goal, experience, training, nutrition, water and saved estimate summaries in chats. Automatic nutrition setup lets us share a fresh estimate with each weekly advice request after your consent. You can disable either option in Settings. Summaries exclude your name, email, screening answers and individual meal logs. Attaching a fresh nutrition estimate to chat requires separate consent. Google may use inputs and responses to improve its free services and human reviewers may see them. Use simulated data and avoid personal or sensitive health information.',
      ),
    ),
    (
      heading: _pick(ar: 'خدمات أخرى', en: 'Other services'),
      body: _pick(
        ar: 'تُحمّل صور التمارين من مصدر خارجي وقد يستخدم المشروع مزوّد بريد لإرسال رموز الاستعادة. تخضع البيانات لدى هذه الخدمات لسياساتها.',
        en: 'Exercise images load from an external host and a mail provider may deliver reset codes. External providers apply their own data policies.',
      ),
    ),
    (
      heading: _pick(ar: 'الاحتفاظ والحذف', en: 'Retention and deletion'),
      body: _pick(
        ar: 'نحتفظ ببيانات الحساب على الخادم حتى تطلب حذفها. أرسل طلب حذف الحساب وسجلاته إلى الفريق بالبريد أدناه. مسح البيانات المحلية أو تسجيل الخروج لا يحذف بيانات الخادم.',
        en: 'We retain account data on the server until you request deletion. Email the team below to request removal of your account and records. Clearing local data or signing out does not delete server records.',
      ),
    ),
    _legalContact,
  ];
  List<({String heading, String body})> get termsSections => [
    (
      heading: _pick(
        ar: 'من يمكنه استخدام التطبيق؟',
        en: 'Who can use the app?',
      ),
      body: _pick(
        ar: 'يقتصر الاستخدام، بما فيه وضع الزائر، على من أتمّوا 18 عاماً لأغراض المشروع الأكاديمي. يتطلب تقدير الطاقة في نظام ANES إتمام 19 عاماً واستيفاء شروط التقييم.',
        en: 'All users, including guests, must be at least 18 and use the app for this academic project. ANES energy estimates require age 19 or older and eligibility screening.',
      ),
    ),
    (
      heading: _pick(ar: 'مسؤولية المستخدم', en: 'Your responsibilities'),
      body: _pick(
        ar: 'أدخل عمرك الصحيح واحمِ بيانات الدخول. استخدم سجلات محاكاة للعرض الأكاديمي. لا ترفع بيانات أشخاص آخرين أو تحاول الوصول إلى حساباتهم أو تعطيل الخدمة.',
        en: 'Provide your correct age and protect your login details. Use simulated records for demonstrations. Do not upload data about others, access their accounts or disrupt the service.',
      ),
    ),
    (
      heading: _pick(ar: 'حدود التوصيات', en: 'Limits of recommendations'),
      body: _pick(
        ar: 'تعتمد تقديرات التدريب والتغذية على مدخلاتك وقد تخطئ ردود المدرب الذكي. تهدف النتائج إلى توضيح عمل المشروع ولا تغني عن تقييم مختص. راجع التوصية قبل تطبيقها. قبولها لا يغير أوزانك أو أهدافك تلقائياً.',
        en: 'Training and nutrition estimates depend on your inputs. AI replies can be wrong. Results demonstrate the project and cannot replace professional assessment. Review recommendations before acting. Accepting one does not automatically change your loads or targets.',
      ),
    ),
    (
      heading: _pick(
        ar: 'توافر الخدمة والتحديثات',
        en: 'Availability and changes',
      ),
      body: _pick(
        ar: 'قد تتوقف بعض الميزات بسبب الصيانة أو حدود الخدمات الخارجية. قد تتغير الميزات خلال المشروع، ويظهر تاريخ تحديث الشروط أعلى الصفحة.',
        en: 'Maintenance or external service limits may interrupt features. Features may change during the project. The date above identifies this version of the terms.',
      ),
    ),
    _legalContact,
  ];
  ({String heading, String body}) get _legalContact => (
    heading: _pick(ar: 'التواصل مع الفريق', en: 'Contact the team'),
    body: _pick(
      ar: 'للدعم أو تصحيح البيانات أو حذف الحساب راسلنا من بريدك المسجّل. لا ترسل كلمة المرور أو رمز الاستعادة.\n\nnouralqllih@gmail.com',
      en: 'For support, corrections or account deletion, use your registered email. Never send your password or reset code.\n\nnouralqllih@gmail.com',
    ),
  );
  String get settingsAccountDataSection =>
      _pick(ar: 'الحساب والبيانات', en: 'Account & Data');
  String get deleteAccountTitle =>
      _pick(ar: 'حذف الحساب والبيانات', en: 'Delete Account & Data');
  String get deleteAccountSubtitle => _pick(
    ar: 'مسح بيانات الحساب المحلية من هذا الجهاز',
    en: 'Clear local account & session data from this device',
  );
  String get deleteAccountConfirmBody => _pick(
    ar: 'حذف الحساب من الخادم غير متاح حالياً لأن واجهة الخادم لا توفّر نقطة نهاية لحذف الحساب بعد.\n\nسيؤدي التأكيد إلى مسح رمز الجلسة المحلي، الاسم، الصورة الشخصية، سجل الوزن، الخطة الأسبوعية، وسجل محادثات المدرب من هذا الجهاز والعودة إلى تسجيل الدخول، مع الإبقاء على لغة التطبيق وتفضيلاته.',
    en: 'Remote server account deletion is currently unavailable because the backend API does not support account deletion yet.\n\nConfirming will clear your local session token, profile name, avatar, body-weight log, workout plan, and AI chat history on this device and return you to Sign In, while keeping app language and preferences intact.',
  );
  String get deleteAccountConfirmAction => _pick(
    ar: 'مسح البيانات المحلية والخروج',
    en: 'Clear Local Data & Sign Out',
  );
  String get deleteAccountLocalClearedNotice => _pick(
    ar: 'تم مسح بيانات الحساب المحلية. حذف الحساب من الخادم غير متاح حالياً.',
    en: 'Local account data cleared. Remote server account deletion is unavailable.',
  );

  // Task 2: Reactive Home Dashboard & Custom Meal Management
  String get calorieTargetLabel => _pick(ar: 'الهدف', en: 'Target');
  String get consumedLabel => _pick(ar: 'المستهلك', en: 'Consumed');
  String get remainingLabel => _pick(ar: 'المتبقي', en: 'Remaining');
  String get overTargetLabel => _pick(ar: 'تجاوز الهدف', en: 'Over Target');
  String caloriesRemainingValue(int kcal) =>
      _pick(ar: '$kcal سعرة متبقية', en: '$kcal kcal left');
  String caloriesOverValue(int kcal) =>
      _pick(ar: '+$kcal سعرة زيادة', en: '+$kcal kcal over');
  String macroOfTarget(String consumed, String target, String unit) =>
      '$consumed / $target $unit';
  String get todayCompletedBadge =>
      _pick(ar: 'مكتمل اليوم', en: 'Completed Today');
  String todayWorkoutsLoggedCount(int count) => _pick(
    ar: count == 1 ? 'تم تسجيل جلسة اليوم' : 'تم تسجيل $count جلسات اليوم',
    en: count == 1
        ? '1 workout completed today'
        : '$count workouts completed today',
  );
  String nextWorkoutLabel(String dayName, String templateTitle) => _pick(
    ar: 'التالي: $dayName • $templateTitle',
    en: 'Next: $dayName • $templateTitle',
  );
  String get noUpcomingWorkoutHint => _pick(
    ar: 'لا توجد تمارين مجدولة بعد',
    en: 'No upcoming scheduled workouts',
  );
  String get goalProgressTitle =>
      _pick(ar: 'التقدم نحو الهدف', en: 'Goal Progress');
  String get weeklyWorkoutsProgressLabel =>
      _pick(ar: 'تمارين الأسبوع', en: 'Weekly Workouts');
  String get dailyProteinTargetLabel =>
      _pick(ar: 'هدف البروتين', en: 'Protein Target');
  String get currentWeightLabel =>
      _pick(ar: 'الوزن الحالي', en: 'Current Weight');
  String goalProgressRatio(int done, int total) => '$done / $total';
  String goalProgressPercent(int pct) => '$pct%';
  String get completeMetricsForTargetsHint => _pick(
    ar: 'أكمل الوزن والطول والعمر في الملف الشخصي لحساب أهداف السعرات.',
    en: 'Complete weight, height, and age in Profile to calculate daily targets.',
  );

  // Custom Meals
  String get customMealsTitle =>
      _pick(ar: 'الوجبات المخصصة', en: 'Custom Meals');
  String get customMealsSubtitle => _pick(
    ar: 'وجبات محفوظة للتسجيل السريع دون تعديل السجلات السابقة',
    en: 'Saved templates for quick logging without altering past logs',
  );
  String get createCustomMealCta => _pick(ar: 'إنشاء وجبة', en: 'Create Meal');
  String get newCustomMealTitle =>
      _pick(ar: 'وجبة مخصصة جديدة', en: 'New Custom Meal');
  String get editCustomMealTitle =>
      _pick(ar: 'تعديل الوجبة المخصصة', en: 'Edit Custom Meal');
  String get customMealsEmptyTitle =>
      _pick(ar: 'لا توجد وجبات مخصصة محفوظة', en: 'No saved custom meals yet');
  String get customMealsEmptySubtitle => _pick(
    ar: 'احفظ وجبتك المفضلة مع السعرات والماكروز لتسجيلها في اليومية بضغطة واحدة.',
    en: 'Save your favorite meals with calories and macros for one-tap diary logging.',
  );
  String get customMealNameLabel => _pick(ar: 'اسم الوجبة', en: 'Meal Name');
  String get customMealNameHint => _pick(
    ar: 'مثال: دجاج وأرز بعد التمرين',
    en: 'e.g. Post-Workout Chicken & Rice',
  );
  String get customMealNameRequired =>
      _pick(ar: 'يرجى إدخال اسم الوجبة.', en: 'Please enter a meal name.');
  String get customMealCaloriesRangeError => _pick(
    ar: 'أدخل سعرات صالحة (0 – 5000).',
    en: 'Enter valid calories (0–5000).',
  );
  String get customMealMacroRangeError => _pick(
    ar: 'أدخل قيمة صالحة بالغرام (0 – 500).',
    en: 'Enter a valid amount in grams (0–500).',
  );
  String get customMealAtLeastOneValueError => _pick(
    ar: 'أدخل قيمة أكبر من صفر للسعرات أو الماكروز.',
    en: 'Enter at least one non-zero calorie or macro value.',
  );
  String get saveCustomMealButton =>
      _pick(ar: 'حفظ الوجبة المخصصة', en: 'Save Custom Meal');
  String get updateCustomMealButton =>
      _pick(ar: 'حفظ التعديلات', en: 'Save Changes');
  String get customMealSavedMessage =>
      _pick(ar: 'تم حفظ الوجبة المخصصة', en: 'Custom meal saved');
  String get customMealUpdatedMessage =>
      _pick(ar: 'تم تحديث الوجبة المخصصة', en: 'Custom meal updated');
  String get customMealDeletedMessage =>
      _pick(ar: 'تم حذف الوجبة المخصصة', en: 'Custom meal deleted');
  String get deleteCustomMealTitle =>
      _pick(ar: 'حذف الوجبة المخصصة؟', en: 'Delete Custom Meal?');
  String deleteCustomMealConfirmBody(String name) => _pick(
    ar: 'سيتم حذف "$name" من وجباتك المحفوظة فقط ولن تتأثر السجلات اليومية السابقة.',
    en: 'Remove "$name" from your saved meals? Previously logged diary entries will not be affected.',
  );
  String get logCustomMealTitle =>
      _pick(ar: 'تسجيل الوجبة في اليومية', en: 'Log to Daily Diary');
  String get logCustomMealButton => _pick(ar: 'تسجيل', en: 'Log');
  String get editAction => _pick(ar: 'تعديل', en: 'Edit');
  String get servingsLabel => _pick(ar: 'عدد الحصص', en: 'Servings');
  String get servingsRangeError => _pick(
    ar: 'أدخل عدد حصص صالح (0.1 – 20).',
    en: 'Enter a valid serving count (0.1–20).',
  );
  String get customMealLoggedMessage => _pick(
    ar: 'تم تسجيل الوجبة في السجل اليومي',
    en: 'Custom meal logged to diary',
  );
  String get customMealSeparateNotice => _pick(
    ar: 'تعديل أو حذف الوجبة هنا لا يغيّر الوجبات المسجلة سابقاً في السجل اليومي.',
    en: 'Editing or deleting saved templates never alters past diary entries.',
  );
  String get customMealDetailsTitle =>
      _pick(ar: 'تفاصيل الوجبة المخصصة', en: 'Custom Meal Details');
  String get perServingLabel => _pick(ar: 'لكل حصة', en: 'per serving');

  // Task 3: Exercise Favorites, Pause/Resume & In-Session Editing
  String get favoritesFilterLabel => _pick(ar: 'المفضلة', en: 'Favorites');
  String favoritesFilterCountLabel(int count) =>
      _pick(ar: 'المفضلة ($count)', en: 'Favorites ($count)');
  String get toggleFavoriteTooltip =>
      _pick(ar: 'إضافة أو إزالة من المفضلة', en: 'Toggle favorite');
  String get addedToFavoritesMessage =>
      _pick(ar: 'تمت الإضافة إلى المفضلة', en: 'Added to favorites');
  String get removedFromFavoritesMessage =>
      _pick(ar: 'تمت الإزالة من المفضلة', en: 'Removed from favorites');
  String get favoritesEmptyTitle =>
      _pick(ar: 'لا توجد تمارين مفضلة بعد', en: 'No favorite exercises yet');
  String get favoritesEmptySubtitle => _pick(
    ar: 'اضغط على أيقونة القلب بجانب أي تمرين لحفظه هنا والوصول إليه فوراً.',
    en: 'Tap the heart icon on any exercise to save it here for quick access.',
  );

  String get sessionTimerTitle =>
      _pick(ar: 'جلسة التمرين النشطة', en: 'Active Session');
  String get sessionStatusRunning => _pick(ar: 'نشطة', en: 'Active');
  String get sessionStatusPaused => _pick(ar: 'متوقفة مؤقتاً', en: 'Paused');
  String get pauseSessionButton => _pick(ar: 'إيقاف مؤقت', en: 'Pause');
  String get resumeSessionButton => _pick(ar: 'استئناف', en: 'Resume');
  String pausedDurationLabel(String duration) =>
      _pick(ar: 'مدة التوقف: $duration', en: 'Paused: $duration');
  String get discardSessionButton => _pick(ar: 'إلغاء الجلسة', en: 'Discard');
  String get discardSessionTitle =>
      _pick(ar: 'إلغاء الجلسة النشطة؟', en: 'Discard Active Session?');
  String get discardSessionConfirmBody => _pick(
    ar: 'سيتم حذف جميع التمارين والمجموعات المسجلة في هذه الجلسة النشطة.',
    en: 'This will discard all exercises, sets, and recorded progress in this active session.',
  );
  String get activeSessionBannerTitle =>
      _pick(ar: 'جلسة تمرين جارية', en: 'Workout Session in Progress');
  String get activeSessionPausedBannerTitle =>
      _pick(ar: 'جلسة تمرين متوقفة مؤقتاً', en: 'Workout Session Paused');
  String get resumeActiveSessionCta =>
      _pick(ar: 'متابعة الجلسة', en: 'Resume Session');
  String get activeSessionConflictTitle =>
      _pick(ar: 'توجد جلسة نشطة بالفعل', en: 'Active Session in Progress');
  String get activeSessionConflictBody => _pick(
    ar: 'لديك جلسة تمرين جارية حالياً. اختر متابعتها أو إضافة التمرين إليها أو بدء جلسة جديدة.',
    en: 'You already have an active workout session. Resume it, add to it, or start a fresh session?',
  );
  String get addToCurrentSession =>
      _pick(ar: 'إضافة للجلسة الحالية', en: 'Add to Current');
  String get startFreshSession =>
      _pick(ar: 'بدء جلسة جديدة', en: 'Start New Session');

  String get sessionSummaryCompletedSets =>
      _pick(ar: 'المكتملة', en: 'Completed');
  String get sessionSummaryVolume =>
      _pick(ar: 'الحجم المكتمل', en: 'Completed Vol');
  String get sessionSummaryPlannedLabel => _pick(ar: 'المخطط', en: 'Planned');
  String get replaceExerciseTooltip =>
      _pick(ar: 'استبدال التمرين', en: 'Replace exercise');
  String get replaceExerciseConfirmTitle =>
      _pick(ar: 'استبدال التمرين؟', en: 'Replace Exercise?');
  String replaceExerciseConfirmBody(String oldName, String newName) => _pick(
    ar: 'سيتم استبدال "$oldName" بـ "$newName". يمكنك الاحتفاظ بالمجموعات والتقدم المكتمل أو إعادة ضبطها.',
    en: 'Replace "$oldName" with "$newName"? Keep your recorded sets and completed progress, or reset sets.',
  );
  String get replaceKeepProgressAction =>
      _pick(ar: 'حفظ التقدم', en: 'Keep Progress');
  String get replaceResetSetsAction =>
      _pick(ar: 'إعادة ضبط المجموعات', en: 'Reset Sets');
  String get removeExerciseConfirmTitle =>
      _pick(ar: 'حذف التمرين من الجلسة؟', en: 'Remove Exercise?');
  String removeExerciseConfirmBody(String name) => _pick(
    ar: 'يحتوي "$name" على مجموعات مسجلة أو مكتملة. هل تريد حذفه من الجلسة؟',
    en: '"$name" has recorded or completed sets. Remove it from this session?',
  );
  String get removeSetConfirmTitle =>
      _pick(ar: 'حذف المجموعة؟', en: 'Remove Set?');
  String get removeSetConfirmBody => _pick(
    ar: 'تحتوي هذه المجموعة على بيانات مسجلة أو مكتملة. هل تريد حذفها؟',
    en: 'This set has recorded or completed progress. Remove it?',
  );
  String get prefillOverwriteConfirmTitle =>
      _pick(ar: 'تطبيق بيانات آخر جلسة؟', en: 'Apply Last Session?');
  String get prefillOverwriteConfirmBody => _pick(
    ar: 'سيتم الحفاظ على المجموعات المكتملة وتعبئة المجموعات المتبقية من آخر جلسة.',
    en: 'Completed sets will be preserved while remaining pending sets are filled from your last session.',
  );
  String get markSetCompletedTooltip =>
      _pick(ar: 'تحديد المجموعة كمكتملة', en: 'Mark set completed');
  String plannedTargetLabel(String target) =>
      _pick(ar: 'المخطط: $target', en: 'Target: $target');
  String get editTargetDialogTitle =>
      _pick(ar: 'تعديل الهدف المخطط للمجموعة', en: 'Edit Planned Set Target');
  String get targetRepsLabel =>
      _pick(ar: 'التكرارات المستهدفة (1 – 30)', en: 'Target Reps (1–30)');
  String get targetWeightOptionalLabel => _pick(
    ar: 'الوزن المستهدف (كغ، اختياري)',
    en: 'Target Weight (kg, optional)',
  );
  String get completedBadgeLabel => _pick(ar: 'مكتمل', en: 'Done');
  String get plannedBadgeLabel => _pick(ar: 'مخطط', en: 'Planned');
  String get incompleteSetsConfirmTitle =>
      _pick(ar: 'حفظ المجموعات المكتملة؟', en: 'Save Completed Sets?');
  String incompleteSetsConfirmBody(int completed, int total) => _pick(
    ar: 'أكملت $completed من $total مجموعات. سيتم حفظ المجموعات المكتملة الصالحة فقط.',
    en: 'You completed $completed of $total sets. Only valid completed sets will be saved.',
  );

  // Task 4 Polish, AI Coach Reliability, Confirmations & Feedback
  String get emptyAiResponseError => _pick(
    ar: 'لم يُرجع المدرب الذكي رداً صالحاً. يرجى المحاولة مرة أخرى.',
    en: 'The AI Coach returned an empty response. Please try again.',
  );
  String get chatClearedMessage =>
      _pick(ar: 'تم مسح المحادثة الحالية', en: 'Conversation cleared');
  String get chatSessionDeletedMessage =>
      _pick(ar: 'تم حذف المحادثة', en: 'Conversation deleted');
  String get deleteChatSessionTitle =>
      _pick(ar: 'حذف المحادثة المحفوظة؟', en: 'Delete Saved Conversation?');
  String deleteChatSessionBody(String title) => _pick(
    ar: 'هل تريد حذف "$title"؟ لا يمكن التراجع عن هذا الإجراء.',
    en: 'Delete "$title"? This cannot be undone.',
  );
  String get deleteWeightTitle =>
      _pick(ar: 'حذف قراءة الوزن؟', en: 'Delete Weight Entry?');
  String deleteWeightConfirmBody(String date, String weight) => _pick(
    ar: 'هل تريد حذف قراءة $weight كغ المسجلة في $date؟',
    en: 'Remove the $weight kg weight entry logged on $date?',
  );
  String get weightDeletedMessage =>
      _pick(ar: 'تم حذف قراءة الوزن', en: 'Weight entry removed');
  String get removePhotoConfirmTitle =>
      _pick(ar: 'إزالة الصورة الشخصية؟', en: 'Remove Profile Photo?');
  String get removePhotoConfirmBody => _pick(
    ar: 'هل تريد إزالة صورتك الشخصية الحالية؟',
    en: 'Remove your current profile photo?',
  );
  String get scheduleUpdatedMessage =>
      _pick(ar: 'تم تحديث جدول الأسبوع', en: 'Weekly schedule updated');
  String get sessionStatusReady => _pick(ar: 'جاهز', en: 'Ready');
  String get startSessionButton => _pick(ar: 'بدء', en: 'Start');
  String get activeSessionReadyBannerTitle =>
      _pick(ar: 'جلسة تمرين جاهزة', en: 'Workout Session Ready');
  String get templateExercisesTitle =>
      _pick(ar: 'تمارين القالب', en: 'Template Exercises');
  String get startTemplateWorkoutButton =>
      _pick(ar: 'ابدأ التمرين', en: 'Start Workout');
  String get templateLoadError => _pick(
    ar: 'تعذّر تحميل تمارين القالب. حاول مرة أخرى.',
    en: 'Could not load template exercises. Please try again.',
  );

  String templateMissingExercises(String names) => _pick(
    ar: 'تمارين غير متوفرة في المكتبة: $names',
    en: 'Exercises missing from the library: $names',
  );

  String templateSetsRepsLabel(int sets, int reps) =>
      _pick(ar: '$sets مجموعات × $reps تكرار', en: '$sets sets × $reps reps');
  String get foodCategoryAll => _pick(ar: 'الكل', en: 'All');
  String get foodCategoryHighProtein =>
      _pick(ar: 'عالي البروتين', en: 'High Protein');
  String get foodCategoryHighCarb =>
      _pick(ar: 'عالي الكربوهيدرات', en: 'High Carb');
  String get foodCategoryHealthyFats =>
      _pick(ar: 'دهون صحية', en: 'Healthy Fats');
  String get foodCategoryLowCalorie =>
      _pick(ar: 'قليل السعرات', en: 'Low Calorie');

  // Experience Level (Onboarding, Profile & Settings)
  String get stepExperienceTitle =>
      _pick(ar: 'مستوى الخبرة التدريبية', en: 'Training Experience');
  String get stepExperienceSubtitle => _pick(
    ar: 'اختر مستواك الحالي لنخصّص لك الشدة والتوصيات التدريبية.',
    en: 'Select your current level so we can tailor training volume and guidance.',
  );
  String get experienceLevelLabel =>
      _pick(ar: 'مستوى الخبرة', en: 'Experience Level');
  String get experienceBeginnerTitle => _pick(ar: 'مبتدئ', en: 'Beginner');
  String get experienceBeginnerSubtitle => _pick(
    ar: 'جديد على تمارين القوة أو عائد بعد انقطاع.',
    en: 'New to strength training or returning after a break.',
  );
  String get experienceIntermediateTitle =>
      _pick(ar: 'متوسط', en: 'Intermediate');
  String get experienceIntermediateSubtitle => _pick(
    ar: 'تدريب منتظم لأكثر من 6 أشهر مع أداء صحيح.',
    en: 'Consistent training for 6+ months with solid form.',
  );
  String get experienceAdvancedTitle =>
      _pick(ar: 'محترف', en: 'Advanced / Pro');
  String get experienceAdvancedSubtitle => _pick(
    ar: 'متمرس يركّز على تحسين الحجم التدريبي والشدة.',
    en: 'Experienced lifter optimizing volume and intensity.',
  );

  // Interactive 3D Muscle Map
  String get workoutsTabMuscleMap => _pick(ar: 'العضلات', en: 'Muscles');
  String get muscleMapFrontLabel => _pick(ar: 'أمام', en: 'Front');
  String get muscleMapBackLabel => _pick(ar: 'خلف', en: 'Back');
  String get showJointsLabel => _pick(ar: 'إظهار المفاصل', en: 'Show Joints');
  String get muscleMapRotateHint => _pick(
    ar: 'اضغط على أي عضلة على الجسم • بدّل بين أمام وخلف',
    en: 'Tap any muscle on the diagram • Flip Front / Back',
  );
  String get involvedJointsLabel =>
      _pick(ar: 'المفاصل المشاركة', en: 'Involved Joints');
  String get muscleHistoryTitle =>
      _pick(ar: 'سجل تدريب هذه العضلة', en: 'Training History');
  String get notTrainedYetLabel =>
      _pick(ar: 'لم يتم تدريبه بعد', en: 'Not trained yet');
  String get matchingExercisesTitle =>
      _pick(ar: 'تمارين تستهدف هذه العضلة', en: 'Matching Exercises');
  String get trainNowShort => _pick(ar: 'تمرّن', en: 'Train');
  String muscleLastTrainedLabel(String date) =>
      _pick(ar: 'آخر تمرين: $date', en: 'Last trained: $date');
  String muscleSessionsSetsSummary(int sessions, int sets) => _pick(
    ar: '$sessions جلسات • $sets مجموعات',
    en: '$sessions sessions • $sets sets',
  );

  // Workout Completed Summary Screen
  String get workoutCompletedTitle =>
      _pick(ar: 'اكتمل التمرين!', en: 'Workout Completed!');
  String get workoutSummaryCloseTooltip =>
      _pick(ar: 'إغلاق الملخص', en: 'Close summary');
  String get workoutSummaryDurationLabel => _pick(ar: 'المدة', en: 'Duration');
  String get workoutSummaryTotalVolumeLabel =>
      _pick(ar: 'حجم التدريب', en: 'Total Volume');
  String get workoutSummarySetsLabel => _pick(ar: 'المجموعات', en: 'Sets');
  String get workoutSummaryPrsLabel =>
      _pick(ar: 'الأرقام القياسية', en: 'Personal Records');
  String newPrItemPrefix(String exerciseName) =>
      _pick(ar: 'رقم قياسي جديد: $exerciseName', en: 'New PR: $exerciseName');
  String get workoutSummaryAwesomeButton => _pick(ar: 'رائع!', en: 'Awesome!');
  String get shareButtonLabel => _pick(ar: 'مشاركة', en: 'Share');
  String get workoutSummaryCopiedMessage => _pick(
    ar: 'تم نسخ ملخص التمرين إلى الحافظة',
    en: 'Workout summary copied to clipboard',
  );
  String get musclesWorkedTitle =>
      _pick(ar: 'العضلات التي مرنتها', en: 'Muscles Worked');
  String get musclesWorkedPrimaryLegend => _pick(ar: 'أساسية', en: 'Primary');
  String get musclesWorkedSecondaryLegend =>
      _pick(ar: 'مساعدة', en: 'Secondary');
  String get noMusclesMappedLabel => _pick(
    ar: 'لم يتم تحديد مجموعات عضلية لهذه الجلسة',
    en: 'No muscle groups mapped for this session',
  );
  String get lastTimeNextTimeTitle =>
      _pick(ar: 'المرة السابقة والمرة القادمة', en: 'Last Time & Next Time');
  String get firstTimeBadge => _pick(ar: 'أول مرة', en: 'First Time');
  String get improvedBadge => _pick(ar: 'تقدّم', en: 'Improved');
  String get matchedBadge => _pick(ar: 'مطابق', en: 'Matched');
  String get lighterBadge => _pick(ar: 'أخف', en: 'Lighter');
  String get lastTimeRowLabel => _pick(ar: 'المرة السابقة', en: 'Last Time');
  String get todayRowLabel => _pick(ar: 'اليوم', en: 'Today');
  String get nextTimeRowLabel => _pick(ar: 'في المرة القادمة', en: 'Next Time');
  String get increaseTargetBadge => _pick(ar: 'زيادة', en: 'Increase');
  String repsShortCount(int count) =>
      _pick(ar: '$count تكرار', en: '$count reps');
  String repsDeltaShort(int minDelta, int maxDelta) =>
      _pick(ar: '+$minDelta–$maxDelta تكرار', en: '+$minDelta–$maxDelta reps');
  String get workoutSummaryShareHeader => _pick(
    ar: 'IRON COACH — اكتمل التمرين!',
    en: 'IRON COACH — Workout Completed!',
  );
  String get workoutSummaryShareNotesLabel => _pick(ar: 'ملاحظات', en: 'Notes');
  String get workoutSummarySharePrsHeader =>
      _pick(ar: 'الأرقام القياسية الجديدة', en: 'New Personal Records');
  String get workoutSummaryShareExercisesHeader =>
      _pick(ar: 'التمارين', en: 'Exercises');

  // Weekly Workout Plan & Schedule Manager
  String get workoutsTabPlan => _pick(ar: 'الخطة', en: 'Plan');
  String get scheduleModeFixedWeek =>
      _pick(ar: 'الأسبوع الثابت', en: 'Fixed Week');
  String get scheduleModeRotation => _pick(ar: 'التناوب', en: 'Rotation');
  String get scheduleModeFixedHelper => _pick(
    ar: 'كل تمرين مرتبط بيوم محدد من الأسبوع (الاثنين–الأحد).',
    en: 'Each routine stays anchored to its fixed weekday (Mon–Sun).',
  );
  String get scheduleModeRotationHelper => _pick(
    ar: 'تدور الحصص بالترتيب يوماً بعد يوم بغض النظر عن اسم اليوم.',
    en: 'Workouts cycle in order session-by-session regardless of weekday.',
  );
  String get tapToPlanLabel => _pick(ar: 'اضغط لتخطيط شيء', en: 'Tap to plan');
  String get startWorkoutShort =>
      _pick(ar: 'ابدأ التمرين', en: 'Start Workout');
  String planExercisesCount(int count) => _pick(
    ar: count == 1 ? 'تمرين واحد' : '$count تمارين',
    en: count == 1 ? '1 exercise' : '$count exercises',
  );
  String get programsButtonLabel => _pick(ar: 'البرامج', en: 'Programs');
  String get planOptionsButtonLabel =>
      _pick(ar: 'خيارات الخطة', en: 'Plan Options');
  String get programsSheetTitle =>
      _pick(ar: 'برامج أسبوعية جاهزة', en: 'Ready-Made Weekly Programs');
  String get programsSheetSubtitle => _pick(
    ar: 'اختر برنامجاً لتعبئة جدول الأسبوع بضغطة واحدة، ويمكنك تعديله بحرية بعدها.',
    en: 'Pick a program to auto-fill all 7 days in one tap. Every day stays editable.',
  );
  String programDaysPerWeekBadge(int days) =>
      _pick(ar: '$days أيام/أسبوع', en: '$days days/wk');
  String programAppliedMessage(String title) =>
      _pick(ar: 'تم تطبيق برنامج "$title"', en: 'Applied "$title"');
  String get assignRoutineTitle =>
      _pick(ar: 'تعيين روتين لليوم', en: 'Assign Routine');
  String get customRoutinesSectionTitle =>
      _pick(ar: 'روتيناتي المخصصة', en: 'My Custom Routines');
  String get starterRoutinesSectionTitle =>
      _pick(ar: 'روتينات جاهزة', en: 'Starter Routines');
  String get swapWithDayAction =>
      _pick(ar: 'تبديل مع يوم آخر', en: 'Swap with another day');
  String get swapDayPickerTitle =>
      _pick(ar: 'اختر اليوم للتبديل معه', en: 'Swap with which day?');
  String daysSwappedMessage(String dayA, String dayB) =>
      _pick(ar: 'تم تبديل $dayA مع $dayB', en: 'Swapped $dayA & $dayB');
  String get markAsRestDayAction =>
      _pick(ar: 'تعيين كيوم راحة', en: 'Mark as Rest Day');
  String get printPdfOptionTitle =>
      _pick(ar: 'طباعة / حفظ كملف PDF', en: 'Print / Save as PDF');
  String get printPdfOptionSubtitle => _pick(
    ar: 'توليد ملخص PDF منسق للجدول الأسبوعي والتمارين',
    en: 'Generate a formatted PDF of your weekly schedule & exercises',
  );
  String get pdfExportErrorMessage => _pick(
    ar: 'تعذّر إنشاء ملف PDF حالياً. حاول مرة أخرى.',
    en: 'Could not generate PDF right now. Please try again.',
  );
  String get routineFromWorkoutOptionTitle =>
      _pick(ar: 'روتين من تمرين سابق', en: 'Routine from Previous Workout');
  String get routineFromWorkoutOptionSubtitle => _pick(
    ar: 'حوّل أي جلسة من سجلك إلى روتين قابل للتعيين في الأسبوع',
    en: 'Turn any past session from your history into a reusable routine',
  );
  String get pickPastWorkoutTitle =>
      _pick(ar: 'اختر تمريناً سابقاً', en: 'Select a Past Workout');
  String get noPastWorkoutsForRoutine => _pick(
    ar: 'لا توجد تمارين مسجلة في السجل بعد لتحويلها إلى روتين.',
    en: 'No past workouts found in your history yet.',
  );
  String get routineNameInputLabel =>
      _pick(ar: 'اسم الروتين الجديد', en: 'New Routine Name');
  String get routineNameInputHint =>
      _pick(ar: 'مثال: يوم الصدر والذراعين', en: 'e.g. Heavy Push Custom');
  String get routineNameRequiredError =>
      _pick(ar: 'يرجى إدخال اسم الروتين.', en: 'Please enter a routine name.');
  String get saveRoutineAction => _pick(ar: 'حفظ الروتين', en: 'Save Routine');
  String routineSavedMessage(String name) =>
      _pick(ar: 'تم حفظ الروتين "$name"', en: 'Saved routine "$name"');
  String get customBadgeLabel => _pick(ar: 'مخصص', en: 'Custom');
  String get deleteCustomRoutineTooltip =>
      _pick(ar: 'حذف الروتين المخصص', en: 'Delete custom routine');

  // Coach Server History & Daily Rules Recommendation
  String get loadOlderMessagesLabel =>
      _pick(ar: 'تحميل الرسائل الأقدم', en: 'Load older messages');
  String get localChatBadgeLabel => _pick(ar: 'محلي', en: 'Local');
  String get savedOnServerBadgeLabel => _pick(ar: 'محفوظ', en: 'Synced');
  String get refreshChatHistoryTooltip =>
      _pick(ar: 'تحديث المحادثات', en: 'Refresh conversations');
  String get loadingConversationLabel =>
      _pick(ar: 'جاري تحميل المحادثة...', en: 'Loading conversation...');
  String get conversationUnavailableError => _pick(
    ar: 'لم تعد هذه المحادثة متاحة على الخادم.',
    en: 'This conversation is no longer available.',
  );
  String get atesLinkedChatBadge =>
      _pick(ar: 'مرتبط بقرار ATES', en: 'ATES Decision');
  String get dailyCoachBadgeLabel =>
      _pick(ar: 'توصية اليوم', en: 'Daily Coach');
  String get dailyRecActionGetStarted =>
      _pick(ar: 'ابدأ التسجيل', en: 'Start Logging');
  String get dailyRecActionLogWorkout =>
      _pick(ar: 'سجّل تمرينك', en: 'Log Workout');
  String get dailyRecActionLogMeal => _pick(ar: 'سجّل وجبتك', en: 'Log Meal');
  String get dailyRecActionReviewDay =>
      _pick(ar: 'راجع اليوم', en: 'Review Today');

  static String _titleCase(String value) {
    return value
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}
