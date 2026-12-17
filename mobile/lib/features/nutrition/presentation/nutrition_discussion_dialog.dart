import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/l10n/nutrition_saved_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/models/nutrition_preview.dart';
import '../../../data/repositories/ai_coach_repository.dart';
import '../../auth/application/auth_provider.dart';

class NutritionDiscussionDialog extends ConsumerStatefulWidget {
  const NutritionDiscussionDialog({
    super.key,
    required this.record,
    required this.accountId,
  });
  final SavedNutrition record;
  final int accountId;

  @override
  ConsumerState<NutritionDiscussionDialog> createState() => _DiscussionState();
}

class _DiscussionState extends ConsumerState<NutritionDiscussionDialog> {
  final _question = TextEditingController();
  final _turns = <ChatTurn>[];
  bool _consent = false, _sending = false, _closed = false;
  CancelToken? _request;
  String _partialReply = '';
  String? _notice;

  static int? _owner(AuthState a) => a.isAuthenticated ? a.user?.id : null;
  bool get _available =>
      !_closed && _owner(ref.read(authProvider)) == widget.accountId;

  @override
  void dispose() {
    _request?.cancel();
    _question.dispose();
    super.dispose();
  }

  Future<void> _send(AppStrings strings) async {
    final question = _question.text.trim();
    if (!_available || !_consent || _sending || question.isEmpty) return;
    final consent = _consent;
    final request = _request = CancelToken();
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _consent = false;
      _notice = null;
    });
    try {
      final result = await ref
          .read(aiCoachRepositoryProvider)
          .discussNutrition(
            accountId: widget.accountId,
            recordId: widget.record.id,
            consent: consent,
            message: question,
            history: _turns,
            lang: strings.langCode,
            cancelToken: request,
            onDelta: (text) {
              if (mounted && _available && !request.isCancelled) {
                setState(() => _partialReply += text);
              }
            },
          );
      if (!mounted || !_available || request.isCancelled) return;
      setState(() {
        _partialReply = '';
        if (result.isMock) {
          _notice = strings.discussionOffline;
        } else {
          _turns.addAll([
            ChatTurn(role: 'user', content: question),
            ChatTurn(role: 'assistant', content: result.reply),
          ]);
          _question.clear();
        }
      });
    } on ApiException catch (error) {
      if (!mounted || !_available || request.isCancelled) return;
      setState(() {
        if (error.isNotFound || error.isConflict || error.isUnauthorized) {
          _closed = true;
          _turns.clear();
          _question.clear();
        } else {
          _notice = error.isRateLimited || error.isAiProviderError
              ? strings.errorForStatus(error.statusCode)
              : error.localizedMessage(strings);
        }
      });
    } finally {
      if (identical(_request, request)) _request = null;
      if (mounted) {
        setState(() {
          _sending = false;
          _partialReply = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forLocale(ref.watch(localeProvider));
    final owner = ref.watch(authProvider.select(_owner));
    ref.listen(authProvider.select(_owner), (_, next) {
      if (next != widget.accountId) {
        _request?.cancel();
        setState(() {
          _closed = true;
          _consent = false;
          _turns.clear();
          _question.clear();
        });
      }
    });
    final available = !_closed && owner == widget.accountId;
    return AlertDialog(
      scrollable: true,
      title: Text(strings.discussNutrition),
      content: !available
          ? Text(strings.discussionUnavailable)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.authoritativeNutrition,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(strings.savedSummary(widget.record)),
                const Divider(),
                Text(strings.explanationHelp),
                for (final turn in [
                  ..._turns,
                  if (_partialReply.isNotEmpty)
                    ChatTurn(role: 'assistant', content: _partialReply),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          turn.role == 'user'
                              ? strings.discussionQuestion
                              : strings.explanationLabel,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(turn.content),
                      ],
                    ),
                  ),
                if (_notice != null) Text(_notice!),
                if (_sending) const LinearProgressIndicator(),
                TextField(
                  controller: _question,
                  enabled: !_sending,
                  maxLength: AiCoachRepository.maxMessageChars,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: strings.discussionQuestion,
                  ),
                ),
                Text(strings.discussionDisclosure),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.consentToShare),
                  value: _consent,
                  onChanged: _sending
                      ? null
                      : (v) => setState(() => _consent = v == true),
                ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.close),
        ),
        if (available)
          FilledButton(
            onPressed: _sending || !_consent || _question.text.trim().isEmpty
                ? null
                : () => _send(strings),
            child: Text(strings.shareAndSend),
          ),
      ],
    );
  }
}
