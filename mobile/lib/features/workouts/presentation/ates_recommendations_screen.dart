import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/intelligence.dart';
import '../../../data/repositories/ai_coach_repository.dart';
import '../../../data/repositories/intelligence_repository.dart';

class AtesRecommendationsScreen extends ConsumerStatefulWidget {
  const AtesRecommendationsScreen({super.key, required this.exercise});

  final ExerciseDetail exercise;

  @override
  ConsumerState<AtesRecommendationsScreen> createState() =>
      _AtesRecommendationsScreenState();
}

class _AtesRecommendationsScreenState
    extends ConsumerState<AtesRecommendationsScreen> {
  static const _pageSize = 20;
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _increment = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _sets = TextEditingController();
  final _history = <RecommendationRecord>[];
  bool _busy = false;
  bool _hasMore = false;
  bool _loaded = false;
  bool _saveUnconfirmed = false;
  Object? _error;

  IntelligenceRepository get _repository =>
      ref.read(intelligenceRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    for (final controller in [_weight, _increment, _min, _max, _sets]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadHistory({bool more = false}) => _run(() async {
    final records = await _repository.listRecommendations(
      widget.exercise.id,
      beforeId: more ? _history.last.id : null,
      limit: _pageSize,
    );
    if (!mounted) return;
    setState(() {
      if (!more) {
        _history.clear();
        _saveUnconfirmed = false;
      }
      _history.addAll(records);
      _loaded = true;
      _hasMore = records.length == _pageSize;
    });
  });

  void _save() {
    if (!_form.currentState!.validate()) return;
    _run(() async {
      final request = RecordedProgressionRequest(
        weightKg: double.parse(_weight.text.trim()),
        incrementKg: double.parse(_increment.text.trim()),
        targetMin: int.parse(_min.text.trim()),
        targetMax: int.parse(_max.text.trim()),
        workingSets: int.parse(_sets.text.trim()),
      );
      try {
        final record = await _repository.saveRecommendation(
          widget.exercise.id,
          request,
        );
        if (mounted) setState(() => _history.insert(0, record));
      } on ApiException catch (error) {
        if (mounted && (error.statusCode == null || error.statusCode! >= 500)) {
          setState(() => _saveUnconfirmed = true);
        }
        rethrow;
      } catch (_) {
        if (mounted) setState(() => _saveUnconfirmed = true);
        rethrow;
      }
    });
  }

  void _feedback(RecommendationRecord record, RecommendationFeedback feedback) {
    _run(() async {
      final updated = await _repository.recordFeedback(record.id, feedback);
      if (mounted) {
        setState(() {
          _history[_history.indexWhere((item) => item.id == updated.id)] =
              updated;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forLocale(ref.watch(localeProvider));
    String label(String en, String ar) => strings.isArabic ? ar : en;
    final error = _error;

    Widget field(
      String title,
      TextEditingController controller,
      int upper, {
      bool decimal = false,
    }) {
      return TextFormField(
        controller: controller,
        enabled: !_busy,
        inputFormatters: const [NumericInput()],
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: InputDecoration(labelText: title),
        validator: (text) {
          final input = text?.trim() ?? '';
          final value = decimal ? double.tryParse(input) : int.tryParse(input);
          if (value == null || !value.isFinite || value <= 0 || value > upper) {
            return label(
              'Enter a value above 0 and up to $upper',
              'أدخل قيمة أكبر من صفر وحتى $upper',
            );
          }
          final min = int.tryParse(_min.text.trim());
          if (controller == _max && min != null && value < min) {
            return label(
              'Enter at least the minimum reps',
              'أدخل الحد الأدنى للتكرارات أو أكثر',
            );
          }
          return null;
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(label('Training recommendations', 'توصيات التدريب')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.exercise.localizedName(strings.isArabic),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  field(
                    label('Current weight (kg)', 'الوزن الحالي (كغ)'),
                    _weight,
                    1000,
                    decimal: true,
                  ),
                  field(
                    label('Weight increment (kg)', 'زيادة الوزن (كغ)'),
                    _increment,
                    50,
                    decimal: true,
                  ),
                  field(label('Minimum reps', 'أقل عدد تكرارات'), _min, 30),
                  field(label('Maximum reps', 'أكبر عدد تكرارات'), _max, 30),
                  field(label('Working sets', 'مجموعات العمل'), _sets, 20),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy || _saveUnconfirmed || !_loaded
                        ? null
                        : _save,
                    child: Text(
                      label(
                        'Get and save recommendation',
                        'احصل على توصية واحفظها',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
          if (error != null)
            IronErrorBanner(
              message: error is ApiException
                  ? error.localizedMessage(strings)
                  : strings.errorForStatus(null),
            ),
          if (_saveUnconfirmed)
            Text(
              label(
                'Refresh history to check whether the recommendation was saved.',
                'حدّث السجل للتحقق من حفظ التوصية.',
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  label('Recommendation history', 'سجل التوصيات'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: label('Refresh history', 'تحديث السجل'),
                onPressed: _busy ? null : () => _loadHistory(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_loaded && _history.isEmpty)
            Text(
              label(
                'No saved recommendations yet.',
                'لا توجد توصيات محفوظة بعد.',
              ),
            ),
          for (final record in _history)
            Padding(
              key: ValueKey(record.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: _RecommendationCard(
                record: record,
                strings: strings,
                onDiscuss: () => showDialog<void>(
                  context: context,
                  builder: (_) => _RecommendationDiscussion(
                    record: record,
                    strings: strings,
                  ),
                ),
                onFeedback: _busy
                    ? null
                    : (feedback) => _feedback(record, feedback),
              ),
            ),
          if (_hasMore)
            OutlinedButton(
              onPressed: _busy ? null : () => _loadHistory(more: true),
              child: Text(
                label('Load older recommendations', 'عرض التوصيات الأقدم'),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.record,
    required this.strings,
    this.onFeedback,
    required this.onDiscuss,
  });

  final RecommendationRecord record;
  final AppStrings strings;
  final ValueChanged<RecommendationFeedback>? onFeedback;
  final VoidCallback onDiscuss;

  @override
  Widget build(BuildContext context) {
    String label(String en, String ar) => strings.isArabic ? ar : en;
    final result = record.recommendation;
    final rules = result.triggeredRules;
    final decision = switch (result.decision) {
      'increase_weight' => label('Increase weight', 'زد الوزن'),
      'maintain' => label('Maintain weight', 'حافظ على الوزن'),
      'insufficient_data' => label(
        'Insufficient workout data',
        'بيانات التمرين غير كافية',
      ),
      'review' when rules.contains('POSSIBLE_PLATEAU') => label(
        'Possible plateau',
        'ثبات محتمل في الأداء',
      ),
      'review' when rules.contains('DECLINING_PERFORMANCE') => label(
        'Performance declining',
        'تراجع الأداء',
      ),
      'review' => label('Review training', 'راجع التدريب'),
      _ => result.decision,
    };
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(record.createdAt.toLocal());
    final proposed = result.recommendedWeightKg;
    final reason =
        strings.isArabic &&
            result.decision == 'insufficient_data' &&
            rules.contains('RECORDED_EVIDENCE_REQUIRED')
        ? 'سجّل حصتين تدريبيتين قابلتين للمقارنة مع ملاحظات كاملة عن مجموعات العمل.'
        : result.reason;
    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(decision, style: Theme.of(context).textTheme.titleMedium),
          Text(date),
          if (proposed != null)
            Text(
              label(
                '${result.currentWeightKg} kg → $proposed kg',
                '${result.currentWeightKg} كغ ← $proposed كغ',
              ),
            ),
          const SizedBox(height: 8),
          Text(reason),
          TextButton(
            onPressed: onDiscuss,
            child: Text(label('Ask the AI coach', 'اسأل المدرب الذكي')),
          ),
          if (record.feedback case final feedback?)
            Text(
              feedback == RecommendationFeedback.accepted
                  ? label('Accepted', 'مقبولة')
                  : label('Rejected', 'مرفوضة'),
            )
          else
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: onFeedback == null
                      ? null
                      : () => onFeedback!(RecommendationFeedback.accepted),
                  child: Text(label('Accept', 'قبول')),
                ),
                TextButton(
                  onPressed: onFeedback == null
                      ? null
                      : () => onFeedback!(RecommendationFeedback.rejected),
                  child: Text(label('Reject', 'رفض')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RecommendationDiscussion extends ConsumerStatefulWidget {
  const _RecommendationDiscussion({
    required this.record,
    required this.strings,
  });

  final RecommendationRecord record;
  final AppStrings strings;

  @override
  ConsumerState<_RecommendationDiscussion> createState() =>
      _RecommendationDiscussionState();
}

class _RecommendationDiscussionState
    extends ConsumerState<_RecommendationDiscussion> {
  final _question = TextEditingController();
  final _history = <ChatTurn>[];
  String? _notice;
  bool _sending = false;

  String _text(String en, String ar) => widget.strings.isArabic ? ar : en;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _question.text.trim();
    if (_sending || question.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _notice = null;
    });
    try {
      final reply = await ref
          .read(aiCoachRepositoryProvider)
          .sendChat(
            message: question,
            history: _history,
            lang: widget.strings.langCode,
            recommendationId: widget.record.id,
          );
      if (!mounted) return;
      setState(() {
        if (reply.isMock) {
          _notice = _text(
            'The AI coach is unavailable.',
            'المدرب الذكي غير متاح.',
          );
        } else {
          _history.addAll([
            ChatTurn(role: 'user', content: question),
            ChatTurn(role: 'assistant', content: reply.reply),
          ]);
          _question.clear();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _notice = error is ApiException
            ? error.localizedMessage(widget.strings)
            : widget.strings.errorForStatus(null),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(_text('Discuss this recommendation', 'ناقش هذه التوصية')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.record.recommendation.reason),
          const Divider(),
          Text(
            _text(
              'AI explanations can be wrong. Use the saved ATES decision as your reference.',
              'قد تكون تفسيرات الذكاء الاصطناعي خاطئة. ارجع إلى قرار نظام التدريب المحفوظ.',
            ),
          ),
          for (final turn in _history)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                turn.content,
                style: turn.role == 'user'
                    ? Theme.of(context).textTheme.titleSmall
                    : null,
              ),
            ),
          if (_notice case final notice?) IronErrorBanner(message: notice),
          if (_sending) const LinearProgressIndicator(),
          TextField(
            controller: _question,
            enabled: !_sending,
            maxLength: AiCoachRepository.maxMessageChars,
            decoration: InputDecoration(
              labelText: _text('Your question', 'سؤالك'),
            ),
            onSubmitted: (_) => _send(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.strings.close),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(_text('Send', 'إرسال')),
        ),
      ],
    );
  }
}
