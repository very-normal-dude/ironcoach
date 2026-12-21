import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/content_direction.dart';
import '../../../core/widgets/iron_empty_message.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_coach_robot_icon.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/repositories/ai_coach_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_tour_provider.dart';
import '../../nutrition/presentation/nutrition_preview_dialog.dart';
import '../application/coach_providers.dart';
import '../application/coach_preferences.dart';

enum _CoachTab { advice, chat }

/// AI Coach screen:
/// - Weekly Personal Advice (`POST /advice?lang=ar|en`)
/// - Multi-session Interactive Coach Chat (`POST /chat?lang=ar|en`)
/// - Strict `is_mock: true` Demo badge honesty and `429 / 502 / 504` handling.
class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  _CoachTab _activeTab = _CoachTab.advice;

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final chatState = ref.watch(coachChatProvider);

    final header = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          key: ref.read(walkthroughTargetsProvider).coachAreaKey,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.charcoal,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.kiwiLime.withValues(alpha: 0.4),
                  ),
                  boxShadow: IronGlow.robotBadge,
                ),
                alignment: Alignment.center,
                child: const IronCoachRobotIcon(size: 26, active: true),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.navAiCoach,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.coachSubtitle,
                      maxLines: 2,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                  ],
                ),
              ),
              if (_activeTab == _CoachTab.chat &&
                  chatState.messages.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: strings.clearChatTooltip,
                  onPressed: chatState.isSending
                      ? null
                      : () => _confirmClearChat(context, strings),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  color: AppColors.secondaryGray,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.charcoal,
                    side: const BorderSide(color: AppColors.subtleBorder),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.charcoal,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CoachTabButton(
                    label: strings.coachTabAdvice,
                    selected: _activeTab == _CoachTab.advice,
                    onTap: () => setState(() => _activeTab = _CoachTab.advice),
                  ),
                ),
                Expanded(
                  child: _CoachTabButton(
                    label: strings.coachTabChat,
                    selected: _activeTab == _CoachTab.chat,
                    onTap: () {
                      setState(() => _activeTab = _CoachTab.chat);
                      if (isGuest) {
                        showGuestAuthGateModal(context, ref);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      constraints.maxHeight /
                      (View.of(context).viewInsets.bottom > 0 ? 3 : 2),
                ),
                child: SingleChildScrollView(primary: false, child: header),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey<_CoachTab>(_activeTab),
                    child: switch (_activeTab) {
                      _CoachTab.advice => _PersonalAdviceTab(strings: strings),
                      _CoachTab.chat => _CoachChatTab(strings: strings),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearChat(
    BuildContext context,
    AppStrings strings,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
        title: Text(
          strings.clearChatDialogTitle,
          style: Theme.of(
            dialogContext,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          strings.clearChatDialogBody,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              strings.cancel,
              style: const TextStyle(color: AppColors.offWhite),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              strings.delete,
              style: const TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final cleared = await ref.read(coachChatProvider.notifier).clearChat();
      if (context.mounted) {
        final historyError = ref.read(coachChatProvider).historyError;
        final msg = cleared
            ? strings.chatClearedMessage
            : (historyError is ApiException
                  ? (historyError.isNotFound
                        ? strings.conversationUnavailableError
                        : historyError.localizedMessage(strings))
                  : strings.conversationUnavailableError);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }
}

class _CoachTabButton extends StatelessWidget {
  const _CoachTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      pressedScale: 0.965,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (!selected) {
              SoundService.instance.playTap();
            }
            onTap();
          },
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected
                      ? AppColors.nearBlack
                      : AppColors.secondaryGray,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoResponseBadge extends StatelessWidget {
  const _DemoResponseBadge({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.electricBlue.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.electricBlue.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 13,
            color: AppColors.electricBlue,
          ),
          const SizedBox(width: 5),
          Text(
            strings.demoTextBadge,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.electricBlue,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalAdviceTab extends ConsumerWidget {
  const _PersonalAdviceTab({required this.strings});

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) return;
    final server = ref.read(apiClientProvider).baseUrl;
    final preferences = await ref.read(coachPreferencesProvider.future);
    if (!context.mounted ||
        ref.read(authProvider).user?.id != userId ||
        ref.read(apiClientProvider).baseUrl != server) {
      return;
    }
    if (preferences.nutrition != null) {
      await ref
          .read(coachAdviceProvider.notifier)
          .generateAdvice(lang: strings.langCode);
      return;
    }
    if (preferences.trainingOnly) {
      await ref
          .read(coachAdviceProvider.notifier)
          .generateAdvice(lang: strings.langCode, includeNutrition: false);
      return;
    }
    final receipt = await showDialog<String>(
      context: context,
      builder: (_) => NutritionPreviewDialog(
        userId: userId,
        forWeeklyPlan: true,
        allowTrainingOnly: true,
      ),
    );
    if (receipt == null ||
        !context.mounted ||
        ref.read(authProvider).user?.id != userId ||
        ref.read(apiClientProvider).baseUrl != server) {
      return;
    }
    if (receipt.isEmpty) {
      await ref.read(coachPreferencesProvider.notifier).setNutrition(null);
      if (!context.mounted ||
          ref.read(authProvider).user?.id != userId ||
          ref.read(apiClientProvider).baseUrl != server) {
        return;
      }
    }
    await ref
        .read(coachAdviceProvider.notifier)
        .generateAdvice(
          lang: strings.langCode,
          nutritionReceipt: receipt.isEmpty ? null : receipt,
          includeNutrition: receipt.isNotEmpty,
        );
  }

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final adviceState = ref.watch(coachAdviceProvider);
    ref.watch(coachPreferencesProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        if (isGuest) ...[
          GuestModeHeaderCard(
            strings: strings,
            subtitle: strings.guestCoachBannerSubtitle,
            onSignInTap: () => exitGuestAndOpenAuth(context, ref),
          ),
          const SizedBox(height: 14),
        ],
        IronCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IronCoachRobotIcon(size: 20, active: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.personalAdviceTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                strings.personalAdviceDescription,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 16),
              IronButton(
                label: adviceState.result == null
                    ? strings.generateAdviceButton
                    : strings.refreshAdviceButton,
                icon: adviceState.result == null
                    ? Icons.auto_awesome_rounded
                    : Icons.refresh_rounded,
                isLoading: adviceState.isLoading,
                expanded: true,
                onPressed: isGuest
                    ? () => showGuestAuthGateModal(context, ref)
                    : () => _generate(context, ref),
              ),
            ],
          ),
        ),
        if (adviceState.error != null) ...[
          const SizedBox(height: 14),
          IronCard(
            padding: const EdgeInsets.all(16),
            child: IronErrorBanner(
              message: adviceState.error is ApiException
                  ? (adviceState.error as ApiException).localizedMessage(
                      strings,
                    )
                  : strings.errorForStatus(null),
              onRetry: () => _generate(context, ref),
              retryLabel: strings.retry,
            ),
          ),
        ],
        if (adviceState.partialReply.isNotEmpty) ...[
          const SizedBox(height: 14),
          IronCard(
            padding: const EdgeInsets.all(18),
            child: SelectableText(
              adviceState.partialReply,
              style: textTheme.bodyLarge?.copyWith(height: 1.55),
            ),
          ),
        ] else if (adviceState.isLoading && adviceState.result == null) ...[
          const SizedBox(height: 28),
          IronLoader(skeleton: true, message: strings.loading),
        ] else if (adviceState.result != null) ...[
          const SizedBox(height: 14),
          _AdviceResultCard(result: adviceState.result!, strings: strings),
        ],
      ],
    );
  }
}

class _AdviceResultCard extends StatelessWidget {
  const _AdviceResultCard({required this.result, required this.strings});

  final AdviceResult result;
  final AppStrings strings;

  List<MapEntry<String, String>> _flattenSummary(Map<String, dynamic> map) {
    final entries = <MapEntry<String, String>>[];
    for (final entry in map.entries) {
      if (entry.key == 'expert_plan') continue;
      final value = entry.value;
      if (value == null) continue;
      if (value is Map) {
        for (final nested in value.entries) {
          if (nested.value == null) continue;
          entries.add(
            MapEntry<String, String>(
              nested.key.toString(),
              _formatSummaryValue(nested.key.toString(), nested.value),
            ),
          );
        }
      } else {
        entries.add(
          MapEntry<String, String>(
            entry.key,
            _formatSummaryValue(entry.key, value),
          ),
        );
      }
    }
    return entries;
  }

  String _formatSummaryValue(String key, Object value) {
    if (value is List) {
      final separator = strings.isArabic ? '، ' : ', ';
      return value
          .map(
            (item) =>
                strings.translateSummaryValueIfKnown(key, item.toString()),
          )
          .join(separator);
    }
    if (value is String) {
      return strings.translateSummaryValueIfKnown(key, value);
    }
    if (value is double) {
      return value % 1 == 0
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(1);
    }
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final summaryEntries = _flattenSummary(result.summary);
    final plan = result.summary['expert_plan'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan is Map) ...[
          if (plan['mode'] != 'ai') ...[
            Text(strings.rulesOnlyPlan, style: textTheme.bodySmall),
            const SizedBox(height: 10),
          ],
          IronCard(
            padding: const EdgeInsets.all(18),
            child: SelectableText(
              result.advice,
              style: textTheme.bodyLarge?.copyWith(height: 1.55),
            ),
          ),
          const SizedBox(height: 12),
        ] else if (result.isMock) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.electricBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.electricBlue.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DemoResponseBadge(strings: strings),
                const SizedBox(height: 8),
                Text(
                  strings.mockAiNotice,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.offWhite,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (summaryEntries.isNotEmpty) ...[
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.adviceSummaryTitle,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in summaryEntries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.nearBlack,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.subtleBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              strings.translateAdviceSummaryKey(entry.key),
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.secondaryGray,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.value,
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.kiwiLime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (plan is! Map)
          IronCard(
            padding: const EdgeInsets.all(18),
            child: SelectableText(
              result.advice,
              style: textTheme.bodyLarge?.copyWith(height: 1.55),
            ),
          ),
      ],
    );
  }
}

class _CoachChatTab extends ConsumerStatefulWidget {
  const _CoachChatTab({required this.strings});

  final AppStrings strings;

  @override
  ConsumerState<_CoachChatTab> createState() => _CoachChatTabState();
}

class _CoachChatTabState extends ConsumerState<_CoachChatTab> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  String? _nutritionReceipt;

  void _clearPersonalContext() {
    if (!mounted) return;
    setState(() {
      _nutritionReceipt = null;
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _messageController.text;
    if (text.trim().isEmpty || ref.read(coachChatProvider).isSending) return;

    SoundService.instance.play(IronSound.send);
    final chat = ref.read(coachChatProvider);
    final sharePersonalContext =
        chat.activeSession?.recommendationId == null &&
        (ref.read(coachPreferencesProvider).asData?.value.personalize ?? false);
    final nutritionReceipt = sharePersonalContext ? _nutritionReceipt : null;
    _clearPersonalContext();
    final future = ref
        .read(coachChatProvider.notifier)
        .sendMessage(
          text,
          lang: widget.strings.langCode,
          sharePersonalContext: sharePersonalContext,
          nutritionReceipt: nutritionReceipt,
        );
    _scrollToBottom();
    final sent = await future;
    if (sent && mounted) {
      SoundService.instance.play(IronSound.message);
      _messageController.clear();
      setState(() {});
      _scrollToBottom();
    }
  }

  Future<void> _attachNutrition() async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) return;
    final server = ref.read(apiClientProvider).baseUrl;
    final conversation = ref.read(coachChatProvider).activeSessionId;
    final receipt = await showDialog<String>(
      context: context,
      builder: (_) =>
          NutritionPreviewDialog(userId: userId, forCoachChat: true),
    );
    if (!mounted ||
        ref.read(authProvider).user?.id != userId ||
        ref.read(apiClientProvider).baseUrl != server ||
        ref.read(coachChatProvider).activeSessionId != conversation) {
      return;
    }
    if (receipt != null &&
        (ref.read(coachPreferencesProvider).asData?.value.personalize ??
            false)) {
      setState(() => _nutritionReceipt = receipt);
    }
  }

  Future<void> _openHistorySheet(AppStrings strings) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _ChatHistoryBottomSheet(strings: strings),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final chatState = ref.watch(coachChatProvider);
    final canPersonalize =
        !isGuest && chatState.activeSession?.recommendationId == null;
    final sharePersonalContext =
        ref.watch(coachPreferencesProvider).asData?.value.personalize ?? false;
    ref.listen(coachPreferencesProvider, (_, next) {
      if (next.asData?.value.personalize == false) _clearPersonalContext();
    });
    ref.listen(authProvider.select((s) => s.user?.id), (_, _) {
      _clearPersonalContext();
    });
    ref.listen(apiClientProvider.select((client) => client.baseUrl), (_, _) {
      _clearPersonalContext();
    });
    ref.listen(coachChatProvider.select((state) => state.activeSessionId), (
      _,
      _,
    ) {
      _clearPersonalContext();
    });
    final charCount = _messageController.text.length;
    final canSend =
        _messageController.text.trim().isNotEmpty &&
        !chatState.isSending &&
        !chatState.isLoadingConversation;

    final hasOlderToggle = chatState.nextBeforeId != null;
    final visibleMessages = [
      ...chatState.messages,
      if (chatState.isSending)
        CoachChatMessageItem(
          turn: ChatTurn(role: 'user', content: chatState.pendingMessage),
        ),
    ];
    final listItemCount =
        visibleMessages.length +
        (chatState.isSending ? 1 : 0) +
        (hasOlderToggle ? 1 : 0);

    final historyControls = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _ChatActionChip(
            icon: Icons.history_rounded,
            label: strings.chatHistoryTitle,
            badgeCount: chatState.sessions.length,
            onTap: isGuest
                ? () => showGuestAuthGateModal(context, ref)
                : () => _openHistorySheet(strings),
          ),
          _ChatActionChip(
            icon: Icons.add_comment_outlined,
            label: strings.newChatLabel,
            highlight: chatState.activeSessionId != null,
            onTap: isGuest
                ? () => showGuestAuthGateModal(context, ref)
                : ((chatState.isSending || chatState.isLoadingConversation)
                      ? null
                      : () => ref
                            .read(coachChatProvider.notifier)
                            .startNewChat()),
          ),
          if (chatState.activeSession != null)
            Text(
              chatState.activeSession!.title.isNotEmpty
                  ? chatState.activeSession!.title
                  : strings.untitledChatTitle,
              maxLines: 2,
              textAlign: TextAlign.end,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
        ],
      ),
    );

    final composer = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (chatState.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: IronErrorBanner(
              message: chatState.error is ApiException
                  ? (chatState.error as ApiException).localizedMessage(strings)
                  : strings.errorForStatus(null),
              onRetry: canSend ? _send : null,
              retryLabel: strings.retry,
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: const BoxDecoration(
            color: AppColors.charcoal,
            border: Border(
              top: BorderSide(color: AppColors.subtleBorder, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canPersonalize && sharePersonalContext)
                TextButton.icon(
                  onPressed: chatState.isSending ? null : _attachNutrition,
                  icon: Icon(
                    _nutritionReceipt == null
                        ? Icons.calculate_outlined
                        : Icons.check_circle_outline,
                  ),
                  label: Text(
                    _nutritionReceipt == null
                        ? strings.chatCalculateNutrition
                        : strings.chatNutritionAttached,
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !chatState.isSending,
                      readOnly: isGuest,
                      onTap: isGuest
                          ? () => showGuestAuthGateModal(context, ref)
                          : null,
                      maxLength: AiCoachRepository.maxMessageChars,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: isGuest
                          ? (_) => showGuestAuthGateModal(context, ref)
                          : (_) => _send(),
                      cursorColor: AppColors.kiwiLime,
                      decoration: InputDecoration(
                        hintText: strings.chatInputHint,
                        fillColor: AppColors.nearBlack,
                        counterText: '',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: strings.sendMessageTooltip,
                    onPressed: isGuest
                        ? () => showGuestAuthGateModal(context, ref)
                        : (canSend ? _send : null),
                    icon: chatState.isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.kiwiLime,
                              ),
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: (canSend || isGuest)
                          ? AppColors.kiwiLime
                          : AppColors.charcoalElevated,
                      foregroundColor: (canSend || isGuest)
                          ? AppColors.nearBlack
                          : AppColors.secondaryGray,
                      padding: const EdgeInsets.all(13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  strings.chatCharCount(
                    charCount,
                    AiCoachRepository.maxMessageChars,
                  ),
                  style: textTheme.labelSmall?.copyWith(
                    color: charCount >= AiCoachRepository.maxMessageChars
                        ? AppColors.electricBlue
                        : AppColors.secondaryGray,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 4),
            child: SingleChildScrollView(
              primary: false,
              child: historyControls,
            ),
          ),
          Expanded(
            child: chatState.isLoadingConversation && chatState.messages.isEmpty
                ? Center(
                    child: IronLoader(
                      message: strings.loadingConversationLabel,
                    ),
                  )
                : chatState.messages.isEmpty && !chatState.isSending
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    children: [
                      if (isGuest) ...[
                        GuestModeHeaderCard(
                          strings: strings,
                          subtitle: strings.guestCoachBannerSubtitle,
                          onSignInTap: () => exitGuestAndOpenAuth(context, ref),
                        ),
                        const SizedBox(height: 14),
                      ],
                      IronCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.charcoalElevated,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.kiwiLime.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                                boxShadow: IronGlow.robotBadge,
                              ),
                              alignment: Alignment.center,
                              child: const IronCoachRobotIcon(
                                size: 28,
                                active: true,
                              ),
                            ),
                            const SizedBox(height: 14),
                            IronEmptyMessage(
                              title: strings.chatEmptyTitle,
                              hint: strings.chatEmptySubtitle,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    itemCount: listItemCount,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (chatState.isSending && index == 0) {
                        if (chatState.partialReply.isNotEmpty) {
                          return _ChatBubble(
                            item: CoachChatMessageItem(
                              turn: ChatTurn(
                                role: 'assistant',
                                content: chatState.partialReply,
                              ),
                            ),
                            strings: strings,
                          );
                        }
                        return Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.charcoal,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.subtleBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.kiwiLime,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  strings.coachTypingIndicator,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.secondaryGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      if (hasOlderToggle && index == listItemCount - 1) {
                        return Center(
                          child: TextButton.icon(
                            onPressed:
                                chatState.isLoadingOlderMessages ||
                                    chatState.isSending
                                ? null
                                : () => ref
                                      .read(coachChatProvider.notifier)
                                      .loadOlderMessages(),
                            icon: chatState.isLoadingOlderMessages
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.kiwiLime,
                                    ),
                                  )
                                : const Icon(
                                    Icons.history_rounded,
                                    size: 16,
                                    color: AppColors.kiwiLime,
                                  ),
                            label: Text(
                              strings.loadOlderMessagesLabel,
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.kiwiLime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }

                      final msgIndex =
                          visibleMessages.length -
                          1 -
                          (chatState.isSending ? index - 1 : index);
                      final item = visibleMessages[msgIndex];
                      return _ChatBubble(item: item, strings: strings);
                    },
                  ),
          ),
          ConstrainedBox(
            // Reserve room for the transcript when the composer grows.
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.7),
            child: SingleChildScrollView(
              primary: false,
              reverse: true,
              child: composer,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatActionChip extends StatelessWidget {
  const _ChatActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int badgeCount;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronTactile(
      enabled: onTap != null,
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: highlight
                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                  : AppColors.charcoal,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: highlight
                    ? AppColors.kiwiLime.withValues(alpha: 0.55)
                    : AppColors.subtleBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: highlight ? AppColors.kiwiLime : AppColors.offWhite,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: textTheme.labelMedium?.copyWith(
                      color: highlight
                          ? AppColors.kiwiLime
                          : AppColors.offWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (badgeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.kiwiLime,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.nearBlack,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatHistoryBottomSheet extends ConsumerWidget {
  const _ChatHistoryBottomSheet({required this.strings});

  final AppStrings strings;

  String _formatTimestamp(DateTime utcTime) {
    final local = utcTime.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    CoachConversationItem session,
  ) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) =>
          _RenameSessionDialog(initialTitle: session.title, strings: strings),
    );

    if (saved != null && saved.trim().isNotEmpty && context.mounted) {
      final ok = await ref
          .read(coachChatProvider.notifier)
          .renameSession(session.id, saved);
      if (context.mounted) {
        final historyError = ref.read(coachChatProvider).historyError;
        final msg = ok
            ? strings.chatRenamedMessage
            : (historyError is ApiException
                  ? (historyError.isNotFound
                        ? strings.conversationUnavailableError
                        : historyError.localizedMessage(strings))
                  : strings.conversationUnavailableError);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _confirmDeleteSession(
    BuildContext context,
    WidgetRef ref,
    CoachConversationItem session,
  ) async {
    final title = session.title.isNotEmpty
        ? session.title
        : strings.untitledChatTitle;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
        title: Text(
          strings.deleteChatSessionTitle,
          style: Theme.of(
            dialogContext,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          strings.deleteChatSessionBody(title),
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              strings.cancel,
              style: const TextStyle(color: AppColors.offWhite),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              strings.delete,
              style: const TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final ok = await ref
        .read(coachChatProvider.notifier)
        .deleteSession(session.id);
    if (context.mounted) {
      final historyError = ref.read(coachChatProvider).historyError;
      final msg = ok
          ? strings.chatSessionDeletedMessage
          : (historyError is ApiException
                ? (historyError.isNotFound
                      ? strings.conversationUnavailableError
                      : historyError.localizedMessage(strings))
                : strings.conversationUnavailableError);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatState = ref.watch(coachChatProvider);
    final sessions = chatState.sessions;
    final textTheme = Theme.of(context).textTheme;
    final hasLoadMore = chatState.nextOffset != null;
    final listCount = sessions.length + (hasLoadMore ? 1 : 0);

    return DraggableScrollableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.subtleBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.chatHistoryTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.refreshChatHistoryTooltip,
                    onPressed: chatState.isSending
                        ? null
                        : () => ref
                              .read(coachChatProvider.notifier)
                              .refreshConversations(),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    color: AppColors.secondaryGray,
                  ),
                  const SizedBox(width: 4),
                  IronButton(
                    label: strings.newChatLabel,
                    icon: Icons.add_rounded,
                    height: 38,
                    onPressed: chatState.isSending
                        ? null
                        : () async {
                            await ref
                                .read(coachChatProvider.notifier)
                                .startNewChat();
                            if (context.mounted) Navigator.of(context).pop();
                          },
                  ),
                ],
              ),
            ),
            if (chatState.historyError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: IronErrorBanner(
                  message: chatState.historyError is ApiException
                      ? ((chatState.historyError as ApiException).isNotFound
                            ? strings.conversationUnavailableError
                            : (chatState.historyError as ApiException)
                                  .localizedMessage(strings))
                      : strings.errorForStatus(null),
                  onRetry: () => ref
                      .read(coachChatProvider.notifier)
                      .refreshConversations(),
                  retryLabel: strings.retry,
                ),
              ),
            const Divider(),
            Expanded(
              child: sessions.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const IronCoachRobotIcon(
                              size: 36,
                              active: false,
                              showGlow: false,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              strings.noChatHistoryTitle,
                              textAlign: TextAlign.center,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strings.noChatHistorySubtitle,
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      itemCount: listCount,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (hasLoadMore && index == listCount - 1) {
                          return Center(
                            child: OutlinedButton.icon(
                              onPressed: chatState.isLoadingMoreConversations
                                  ? null
                                  : () => ref
                                        .read(coachChatProvider.notifier)
                                        .loadMoreConversations(),
                              icon: chatState.isLoadingMoreConversations
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.kiwiLime,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.expand_more_rounded,
                                      size: 18,
                                      color: AppColors.kiwiLime,
                                    ),
                              label: Text(strings.loadMoreLabel),
                            ),
                          );
                        }

                        final session = sessions[index];
                        final isActive =
                            session.id == chatState.activeSessionId;

                        return IronCard(
                          onTap:
                              (chatState.isSending ||
                                  chatState.isLoadingConversation)
                              ? null
                              : () async {
                                  final selected = await ref
                                      .read(coachChatProvider.notifier)
                                      .selectSession(session.id);
                                  if (selected && context.mounted) {
                                    Navigator.of(context).pop();
                                  }
                                },
                          borderRadius: 20,
                          borderColor: isActive
                              ? AppColors.kiwiLime.withValues(alpha: 0.7)
                              : AppColors.subtleBorder,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            session.title.isNotEmpty
                                                ? session.title
                                                : strings.untitledChatTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.offWhite,
                                                ),
                                          ),
                                        ),
                                        if (isActive) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.kiwiLime,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              strings.activeChatBadge,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: AppColors.nearBlack,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 10,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          session.isServer
                                              ? strings.savedOnServerBadgeLabel
                                              : '${strings.localChatBadgeLabel} · ${strings.messagesCountLabel(session.localTurnCount ?? 0)}',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: session.isServer
                                                ? AppColors.kiwiLime
                                                : AppColors.secondaryGray,
                                            fontWeight: session.isServer
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                          ),
                                        ),
                                        if (session.recommendationId != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.electricBlue
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              strings.atesLinkedChatBadge,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        AppColors.electricBlue,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            _formatTimestamp(session.updatedAt),
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      AppColors.secondaryGray,
                                                  fontSize: 10.5,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: strings.renameChatTooltip,
                                onPressed: chatState.isSending
                                    ? null
                                    : () => _showRenameDialog(
                                        context,
                                        ref,
                                        session,
                                      ),
                                icon: const Icon(Icons.edit_rounded, size: 19),
                                color: AppColors.secondaryGray,
                                visualDensity: VisualDensity.compact,
                              ),
                              IconButton(
                                tooltip: strings.deleteChatSessionTooltip,
                                onPressed: chatState.isSending
                                    ? null
                                    : () => _confirmDeleteSession(
                                        context,
                                        ref,
                                        session,
                                      ),
                                icon: const Icon(Icons.delete_outline_rounded),
                                color: AppColors.secondaryGray,
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _RenameSessionDialog extends StatefulWidget {
  const _RenameSessionDialog({
    required this.initialTitle,
    required this.strings,
  });

  final String initialTitle;
  final AppStrings strings;

  @override
  State<_RenameSessionDialog> createState() => _RenameSessionDialogState();
}

class _RenameSessionDialogState extends State<_RenameSessionDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final next = AiCoachRepository.sanitizeConversationTitle(_controller.text);
    if (next.isNotEmpty) {
      Navigator.of(context).pop(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      backgroundColor: AppColors.charcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.subtleBorder),
      ),
      title: Text(
        strings.renameChatDialogTitle,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 100,
        cursorColor: AppColors.kiwiLime,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: strings.chatTitleLabel,
          hintText: strings.chatTitleHint,
          counterText: '',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            strings.cancel,
            style: const TextStyle(color: AppColors.offWhite),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            strings.save,
            style: const TextStyle(
              color: AppColors.kiwiLime,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.item, required this.strings});

  final CoachChatMessageItem item;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isUser = item.isUser;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isUser
                ? AppColors.kiwiLime.withValues(alpha: 0.14)
                : AppColors.charcoal,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isUser
                  ? AppColors.kiwiLime.withValues(alpha: 0.45)
                  : AppColors.subtleBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser && item.isMock) ...[
                _DemoResponseBadge(strings: strings),
                const SizedBox(height: 8),
              ],
              SelectableText(
                item.turn.content,
                textDirection: contentDirection(item.turn.content),
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.offWhite,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
