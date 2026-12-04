import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../data/models/training_plan.dart';

/// Cross-platform (Mobile + Chrome Web) PDF generator & print/save sheet for
/// the user's 7-day [WeeklySchedule].
abstract final class PlanPdfExporter {
  static Future<void> printOrSaveWeeklyPlan({
    required WeeklySchedule schedule,
    required AppStrings strings,
  }) async {
    pw.Font baseFont = pw.Font.helvetica();
    pw.Font boldFont = pw.Font.helveticaBold();
    var supportsArabicGlyphs = false;

    try {
      baseFont = await PdfGoogleFonts.cairoRegular();
      boldFont = await PdfGoogleFonts.cairoBold();
      supportsArabicGlyphs = true;
    } catch (_) {
      // Offline fallback: Helvetica handles English/ASCII cleanly without failing.
      supportsArabicGlyphs = false;
    }

    final useArabic = strings.isArabic && supportsArabicGlyphs;
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: baseFont, bold: boldFont),
    );

    final modeLabel = schedule.mode == ScheduleMode.rotation
        ? (useArabic ? 'التناوب (Rotation)' : 'Rotation Mode')
        : (useArabic ? 'الأسبوع الثابت (Fixed Week)' : 'Fixed Week Mode');

    final today = DateTime.now();
    final dateStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: useArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (context) => <pw.Widget>[
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#191D19'),
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: <pw.Widget>[
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    pw.Text(
                      useArabic
                          ? 'IRON COACH — الخطة التدريبية الأسبوعية'
                          : 'IRON COACH — Weekly Workout Plan',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 18,
                        color: PdfColor.fromHex('#C7FF35'),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      '$modeLabel  •  $dateStr',
                      style: pw.TextStyle(
                        font: baseFont,
                        fontSize: 10.5,
                        color: PdfColor.fromHex('#F5F7F0'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          for (var weekday = 1; weekday <= 7; weekday++) ...[
            _buildDayBlock(
              weekday: weekday,
              schedule: schedule,
              strings: strings,
              useArabic: useArabic,
              baseFont: baseFont,
              boldFont: boldFont,
            ),
            if (weekday < 7) pw.SizedBox(height: 10),
          ],
        ],
      ),
    );

    await Printing.layoutPdf(
      name: 'iron_coach_weekly_plan.pdf',
      onLayout: (_) async => doc.save(),
    );
  }

  static pw.Widget _buildDayBlock({
    required int weekday,
    required WeeklySchedule schedule,
    required AppStrings strings,
    required bool useArabic,
    required pw.Font baseFont,
    required pw.Font boldFont,
  }) {
    final template = schedule.templateForWeekday(weekday);
    final dayTitle = useArabic
        ? strings.weekdayFull(weekday)
        : _englishWeekday(weekday);

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
          color: template != null
              ? PdfColor.fromHex('#3A423A')
              : PdfColor.fromHex('#CCCCCC'),
          width: 0.9,
        ),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: <pw.Widget>[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                dayTitle,
                style: pw.TextStyle(font: boldFont, fontSize: 12.5),
              ),
              pw.Text(
                template != null
                    ? template.title(isArabic: useArabic)
                    : (useArabic ? 'يوم راحة' : 'Rest Day'),
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 11.5,
                  color: template != null
                      ? PdfColor.fromHex('#2A5C00')
                      : PdfColor.fromHex('#666666'),
                ),
              ),
            ],
          ),
          if (template != null && template.exercises.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Divider(color: PdfColor.fromHex('#E2E6DF'), height: 1),
            pw.SizedBox(height: 6),
            for (final ex in template.exercises)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: <pw.Widget>[
                    pw.Expanded(
                      child: pw.Text(
                        '• ${ex.displayName(isArabic: useArabic)}',
                        style: pw.TextStyle(font: baseFont, fontSize: 10),
                      ),
                    ),
                    pw.Text(
                      '${ex.defaultSets} × ${ex.defaultReps}',
                      style: pw.TextStyle(font: boldFont, fontSize: 10),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _englishWeekday(int weekday) {
    const names = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[(weekday - 1).clamp(0, 6)];
  }
}
