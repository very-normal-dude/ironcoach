import 'package:intl/intl.dart';

import '../../data/models/nutrition_preview.dart';
import 'app_strings.dart';
import 'nutrition_preview_strings.dart';

extension NutritionSavedStrings on AppStrings {
  String _s(String en, String ar) => isArabic ? ar : en;
  String get discussNutrition =>
      _s('Discuss with AI', 'ناقش مع الذكاء الاصطناعي');
  String get authoritativeNutrition =>
      _s('Saved ANES result', 'نتيجة نظام التغذية المحفوظة');
  String get explanationLabel => _s('AI explanation', 'تفسير الذكاء الاصطناعي');
  String get explanationHelp => _s(
    'Use the saved ANES result as your reference. AI explanations can be wrong.',
    'ارجع إلى نتيجة نظام التغذية المحفوظة. قد يخطئ الذكاء الاصطناعي في تفسيرها.',
  );
  String get discussionDisclosure => _s(
    'Sending shares this saved estimate, applicable ranges, rules, versions, uncertainty and dates with the configured external AI provider, along with your question and the last exchange here. Keep identifying or medical details out of your question. The provider may retain messages after you delete the local recommendation.',
    'عند الإرسال تُشارَك مع مزوّد الذكاء الاصطناعي الخارجي بيانات هذا التقدير المحفوظ ونطاقاته وقواعده وإصداراته ودرجة الثقة والتواريخ، إضافةً إلى سؤالك وآخر سؤال وجواب هنا. تجنّب إدخال معلومات طبية أو تفاصيل تكشف هويتك. قد يحتفظ المزوّد بالرسائل بعد حذف التوصية محلياً.',
  );
  String get consentToShare => _s(
    'I agree to share for this question',
    'أوافق على المشاركة لهذا السؤال',
  );
  String get shareAndSend => _s('Share and send', 'مشاركة وإرسال');
  String get discussionQuestion => _s('Your question', 'سؤالك');
  String get discussionOffline => _s(
    'The AI explanation service is unavailable.',
    'خدمة التفسير بالذكاء الاصطناعي غير متاحة.',
  );
  String get discussionUnavailable => _s(
    'This saved recommendation is unavailable for this account.',
    'هذه التوصية المحفوظة غير متاحة لهذا الحساب.',
  );
  String get historyTitle =>
      _s('Saved nutrition previews', 'تقديرات التغذية المحفوظة');
  String get savePreview => _s('Save this preview', 'حفظ هذا التقدير');
  String get savedNotice => _s('Preview saved', 'تم حفظ التقدير');
  String get historyEmpty => _s(
    'No saved nutrition previews yet.',
    'لا توجد تقديرات تغذية محفوظة بعد.',
  );
  String get previewExpired => _s(
    'This preview expired. Get a fresh estimate to save it.',
    'انتهت صلاحية التقدير. احسب تقديراً جديداً لحفظه.',
  );
  String get historyError => _s(
    'The request could not be completed. Please retry.',
    'تعذّر إكمال الطلب. حاول مجدداً.',
  );
  String get preferenceHelp => _s(
    'Your choice records a preference. Tracking adherence or results requires separate evidence. Your targets stay the same.',
    'يُسجّل اختيارك تفضيلك فقط. يتطلب تقييم الالتزام أو النتائج بيانات أخرى. تبقى أهدافك كما هي.',
  );
  String decisionLabel(String value) => switch (value) {
    'accepted' => _s('Accepted', 'مقبول'),
    'rejected' => _s('Rejected', 'مرفوض'),
    'accept' => _s('Accept', 'قبول'),
    _ => _s('Reject', 'رفض'),
  };
  String get confirmDeletePreview => _s(
    'Delete this saved nutrition preview?',
    'هل تريد حذف تقدير التغذية المحفوظ؟',
  );

  String savedSummary(SavedNutrition record) {
    final s = record.snapshot;
    final format = NumberFormat.decimalPattern(langCode);
    final dates = DateFormat.yMMMd(langCode).add_Hm();
    final initial = format.format(s['initial_kcal']);
    final rules = s['rule_codes'] as Map;
    final adaptive = s['adaptive_kcal'];
    final ranges = s['ranges'] as Map?;
    return [
      _s(
        'Saved on ${dates.format(record.savedAt)}',
        'حُفظ في ${dates.format(record.savedAt)}',
      ),
      _s(
        'Historical preview from ${dates.format(record.previewedAt)}',
        'تقدير سابق من ${dates.format(record.previewedAt)}',
      ),
      _s(
        'Initial equation · $initial kcal/day',
        'المعادلة الأولية · $initial سعرة يومياً',
      ),
      previewUncertainty(format.format(s['initial_model_rmse_kcal'])),
      if (s['evidence_start'] != null)
        '${_s("Weight and intake period", "فترة الوزن والمدخول")}  ${s['evidence_start']} – ${s['evidence_end']}',
      if (rules['adaptive'] != null)
        adaptiveFeedback(
          rules['adaptive'],
          adaptive == null ? null : format.format(adaptive),
        ),
      if (ranges != null) ...[
        s['source'] == 'adaptive'
            ? _s(
                'Macro ranges used the adaptive estimate.',
                'استندت نطاقات المغذيات إلى التقدير التكيّفي.',
              )
            : _s(
                'Macro ranges used the initial equation.',
                'استندت نطاقات المغذيات إلى المعادلة الأولية.',
              ),
        switch (rules['macros']) {
          'STRENGTH_GOAL_RANGE' => _s(
            'Protein reflects resistance training and the strength or muscle goal.',
            'يراعي البروتين تمارين المقاومة وهدف القوة أو بناء العضلات.',
          ),
          'TRAINING_RANGE' => _s(
            'Protein reflects regular resistance training.',
            'يراعي البروتين تمارين المقاومة المنتظمة.',
          ),
          _ => _s(
            'Protein reflects the adult reference intake and bodyweight.',
            'يراعي البروتين المدخول المرجعي للبالغين ووزن الجسم.',
          ),
        },
        for (final entry in {
          'protein_g': proteinLabel,
          'carbs_g': carbsLabel,
          'fat_g': fatLabel,
        }.entries)
          '${entry.value}  ${format.format(ranges[entry.key]['low'])}–${format.format(ranges[entry.key]['high'])} ${_s("g/day", "غ/يوم")}',
        '${_s("Food log period", "فترة سجل الطعام")}  ${s['balance_start']} – ${s['balance_end']}',
      ],
      _s(
        'Confidence was limited at the time of the preview.',
        'كانت الثقة محدودة عند حساب هذا التقدير.',
      ),
    ].join('\n');
  }
}
