import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/l10n/nutrition_saved_strings.dart';
import '../../../data/models/nutrition_preview.dart';
import '../../../data/repositories/nutrition_preview_repository.dart';
import '../../auth/application/auth_provider.dart';
import 'nutrition_discussion_dialog.dart';

class SavedNutritionDialog extends ConsumerStatefulWidget {
  const SavedNutritionDialog({super.key, required this.userId});
  final int userId;

  @override
  ConsumerState<SavedNutritionDialog> createState() => _SavedNutritionState();
}

class _SavedNutritionState extends ConsumerState<SavedNutritionDialog> {
  final _rows = <SavedNutrition>[];
  bool _busy = false, _error = false, _more = false;

  bool get _ownsView {
    final auth = ref.read(authProvider);
    return auth.isAuthenticated && auth.user?.id == widget.userId;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy || !_ownsView) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await task();
    } catch (_) {
      if (mounted && _ownsView) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool next = false}) => _run(() async {
    final rows = await ref
        .read(nutritionPreviewRepositoryProvider)
        .history(
          widget.userId,
          before: next && _rows.isNotEmpty ? _rows.last.id : null,
        );
    if (!mounted || !_ownsView) return;
    setState(() {
      if (!next) _rows.clear();
      _rows.addAll(rows);
      _more = rows.length == 20;
    });
  });

  Future<void> _feedback(SavedNutrition row, String choice) => _run(() async {
    final result = await ref
        .read(nutritionPreviewRepositoryProvider)
        .feedback(widget.userId, row.id, choice);
    if (mounted && _ownsView) {
      setState(() => _rows[_rows.indexOf(row)] = result);
    }
  });

  Future<void> _remove(SavedNutrition row, AppStrings strings) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.confirmDeletePreview),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _run(() async {
      await ref
          .read(nutritionPreviewRepositoryProvider)
          .deleteSaved(widget.userId, row.id);
      if (mounted && _ownsView) setState(() => _rows.remove(row));
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forLocale(ref.watch(localeProvider));
    final auth = ref.watch(authProvider);
    final visible = auth.isAuthenticated && auth.user?.id == widget.userId;
    return AlertDialog(
      title: Text(strings.historyTitle),
      content: SizedBox(
        width: 440,
        height: 440,
        child: !visible
            ? Text(strings.historyError)
            : ListView(
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  if (_error) ...[
                    Text(strings.historyError),
                    TextButton(
                      onPressed: () => _load(),
                      child: Text(strings.retry),
                    ),
                  ],
                  if (!_busy && !_error && _rows.isEmpty)
                    Text(strings.historyEmpty),
                  if (_rows.isNotEmpty) Text(strings.preferenceHelp),
                  for (final row in _rows)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(strings.savedSummary(row)),
                            Wrap(
                              children: [
                                if (row.feedback != null)
                                  Chip(
                                    label: Text(
                                      strings.decisionLabel(row.feedback!),
                                    ),
                                  )
                                else
                                  for (final choice in ['accepted', 'rejected'])
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _feedback(row, choice),
                                      child: Text(
                                        strings.decisionLabel(
                                          choice == 'accepted'
                                              ? 'accept'
                                              : 'reject',
                                        ),
                                      ),
                                    ),
                                TextButton.icon(
                                  icon: const Icon(Icons.chat_outlined),
                                  label: Text(strings.discussNutrition),
                                  onPressed: _busy
                                      ? null
                                      : () => showDialog<void>(
                                          context: context,
                                          builder: (_) =>
                                              NutritionDiscussionDialog(
                                                record: row,
                                                accountId: widget.userId,
                                              ),
                                        ),
                                ),
                                IconButton(
                                  tooltip: strings.delete,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: _busy
                                      ? null
                                      : () => _remove(row, strings),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_more)
                    TextButton(
                      onPressed: _busy ? null : () => _load(next: true),
                      child: Text(strings.loadMoreLabel),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
      ],
    );
  }
}
