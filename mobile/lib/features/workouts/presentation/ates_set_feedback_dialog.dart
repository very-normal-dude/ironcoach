import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../data/models/active_workout_session.dart';

typedef AtesSetFeedback = ({
  int? rir,
  String? setType,
  bool? techniqueOk,
  bool? painReported,
});

Future<AtesSetFeedback?> showAtesSetFeedbackDialog(
  BuildContext context,
  AppStrings strings,
  ActiveSetEntry set,
) {
  String label(String en, String ar) => strings.isArabic ? ar : en;
  var type = set.setType ?? '';
  var rir = set.rir?.toString() ?? '';
  var technique = set.techniqueOk?.toString() ?? '';
  var pain = set.painReported?.toString() ?? '';
  final answers = {'true': label('Yes', 'نعم'), 'false': label('No', 'لا')};
  return showDialog<AtesSetFeedback>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        Widget choice(
          String title,
          String value,
          Map<String, String> options,
          ValueChanged<String> change,
        ) {
          return InputDecorator(
            decoration: InputDecoration(labelText: title),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(label('Unspecified', 'غير محدد')),
                  ),
                  for (final option in options.entries)
                    DropdownMenuItem(
                      value: option.key,
                      child: Text(option.value),
                    ),
                ],
                onChanged: (value) => update(() => change(value!)),
              ),
            ),
          );
        }

        bool? answer(String value) => value.isEmpty ? null : value == 'true';
        return AlertDialog(
          title: Text(label('Set feedback', 'ملاحظات المجموعة')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                choice(label('Set type', 'نوع المجموعة'), type, {
                  'working': label('Working', 'عمل'),
                  'warmup': label('Warm-up', 'إحماء'),
                }, (value) => type = value),
                choice(
                  label('Reps in reserve (RIR)', 'التكرارات المتبقية'),
                  rir,
                  {for (var i = 0; i <= 10; i++) '$i': '$i'},
                  (value) => rir = value,
                ),
                choice(
                  label('Technique was good', 'كانت التقنية جيدة'),
                  technique,
                  answers,
                  (value) => technique = value,
                ),
                choice(
                  label('Felt pain', 'شعرت بألم'),
                  pain,
                  answers,
                  (value) => pain = value,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (
                rir: int.tryParse(rir),
                setType: type.isEmpty ? null : type,
                techniqueOk: answer(technique),
                painReported: answer(pain),
              )),
              child: Text(strings.save),
            ),
          ],
        );
      },
    ),
  );
}
