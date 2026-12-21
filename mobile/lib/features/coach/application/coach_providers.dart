import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/repositories/ai_coach_repository.dart';
import '../../../data/repositories/bodyweight_repository.dart';
import '../../../data/repositories/nutrition_preview_repository.dart';
import '../../../data/repositories/local_chat_history_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';
import 'coach_preferences.dart';

/// Rules-based daily home recommendation (`GET /advice/daily?lang=ar|en`).
///
/// Only fetched for authenticated users (never guests) and localized whenever
/// the app locale changes. Gracefully returns `null` if unavailable (e.g. 404
/// on an older backend).
final dailyAdviceProvider = FutureProvider<DailyRecommendation?>((ref) async {
  final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  final lang = ref.watch(localeProvider.select((l) => l.languageCode));
  if (isGuest || userId == null) {
    return null;
  }

  try {
    return await ref.read(aiCoachRepositoryProvider).getDailyAdvice(lang: lang);
  } on ApiException catch (e) {
    if (e.isNotFound) {
      return null;
    }
    rethrow;
  }
});

/// State for the Personal Advice section (`POST /advice`).
class CoachAdviceState {
  const CoachAdviceState({
    this.result,
    this.isLoading = false,
    this.partialReply = '',
    this.error,
  });

  final AdviceResult? result;
  final bool isLoading;
  final String partialReply;
  final Object? error;

  CoachAdviceState copyWith({
    AdviceResult? result,
    bool? isLoading,
    String? partialReply,
    Object? error,
    bool clearError = false,
  }) {
    return CoachAdviceState(
      result: result ?? this.result,
      isLoading: isLoading ?? this.isLoading,
      partialReply: isLoading == false
          ? ''
          : (partialReply ?? this.partialReply),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CoachAdviceNotifier extends Notifier<CoachAdviceState> {
  CancelToken? _request;

  @override
  CoachAdviceState build() {
    ref.watch(authProvider.select((s) => s.user?.id));
    ref.watch(aiCoachRepositoryProvider);
    ref.onDispose(() => _request?.cancel());
    return const CoachAdviceState();
  }

  Future<void> generateAdvice({
    required String lang,
    String? nutritionReceipt,
    bool includeNutrition = true,
  }) async {
    final auth = ref.read(authProvider);
    final accountId = auth.user?.id;
    if (auth.isGuest || accountId == null) return;
    if (state.isLoading) return;
    final request = _request = CancelToken();
    state = const CoachAdviceState(isLoading: true);
    try {
      final coach = ref.read(aiCoachRepositoryProvider);
      if (includeNutrition && nutritionReceipt == null) {
        final server = ref.read(apiClientProvider).baseUrl;
        final weights = ref.read(bodyweightRepositoryProvider);
        final nutrition = ref.read(nutritionPreviewRepositoryProvider);
        final preferences = await ref.read(coachPreferencesProvider.future);
        if (request.isCancelled) return;
        final setup = preferences.nutrition;
        if (setup != null) {
          nutritionReceipt = await setup.calculate(
            auth.user!,
            server,
            weights,
            nutrition,
          );
          if (request.isCancelled) return;
          // A user can revoke their recurring consent while an estimate is
          // being calculated, before it is sent to the coach.
          if (ref.read(coachPreferencesProvider).asData?.value.nutrition ==
              null) {
            nutritionReceipt = null;
          }
        }
      }
      if (request.isCancelled) return;
      final result = await coach.getAdvice(
        accountId: accountId,
        nutritionReceipt: includeNutrition ? nutritionReceipt : null,
        lang: lang,
        cancelToken: request,
        // The weekly plan is assembled only after validating the complete AI selection.
      );
      if (request.isCancelled) return;
      state = CoachAdviceState(result: result, isLoading: false);
    } catch (e) {
      if (request.isCancelled) return;
      state = state.copyWith(isLoading: false, error: e);
    } finally {
      if (identical(_request, request)) _request = null;
    }
  }
}

final coachAdviceProvider =
    NotifierProvider<CoachAdviceNotifier, CoachAdviceState>(
      CoachAdviceNotifier.new,
    );

/// UI representation of a chat message preserving whether an assistant reply
/// was marked `is_mock: true`.
class CoachChatMessageItem {
  const CoachChatMessageItem({
    required this.turn,
    this.isMock = false,
    this.messageId,
  });

  final ChatTurn turn;
  final bool isMock;
  final int? messageId;

  bool get isUser => turn.role == 'user';
  bool get isAssistant => turn.role == 'assistant';

  ChatSessionMessage toSessionMessage() => ChatSessionMessage(
    role: turn.role,
    content: turn.content,
    isMock: isMock,
  );
}

/// Unified list item representing either a server-saved coach conversation or a
/// legacy local conversation stored in `SharedPreferences`.
class CoachConversationItem {
  const CoachConversationItem({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.serverId,
    this.recommendationId,
    this.localTurnCount,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final int? serverId;
  final int? recommendationId;
  final int? localTurnCount;

  bool get isServer => serverId != null;
}

/// State for the Conversational Coach Chat section (`POST /chat` +
/// `/chat/conversations/*`) with server persistence and legacy local fallback.
class CoachChatState {
  const CoachChatState({
    this.activeSessionId,
    this.serverConversations = const <ChatConversationSummary>[],
    this.localSessions = const <ChatSession>[],
    this.messages = const <CoachChatMessageItem>[],
    this.nextOffset,
    this.nextBeforeId,
    this.isSending = false,
    this.pendingMessage = '',
    this.partialReply = '',
    this.isHistoryLoaded = false,
    this.isLoadingConversation = false,
    this.isLoadingMoreConversations = false,
    this.isLoadingOlderMessages = false,
    this.error,
    this.historyError,
  });

  final String? activeSessionId;
  final List<ChatConversationSummary> serverConversations;
  final List<ChatSession> localSessions;
  final List<CoachChatMessageItem> messages;
  final int? nextOffset;
  final int? nextBeforeId;
  final bool isSending;
  final String pendingMessage;
  final String partialReply;
  final bool isHistoryLoaded;
  final bool isLoadingConversation;
  final bool isLoadingMoreConversations;
  final bool isLoadingOlderMessages;
  final Object? error;
  final Object? historyError;

  static String serverKey(int id) => 'server_$id';

  static int? parseServerId(String? sessionId) {
    if (sessionId == null || !sessionId.startsWith('server_')) return null;
    return int.tryParse(sessionId.substring('server_'.length));
  }

  int? get activeServerConversationId => parseServerId(activeSessionId);

  bool get hasAnyMockReply => messages.any((m) => m.isAssistant && m.isMock);

  List<CoachConversationItem> get sessions => <CoachConversationItem>[
    for (final s in serverConversations)
      CoachConversationItem(
        id: serverKey(s.id),
        serverId: s.id,
        title: s.title,
        updatedAt: s.updatedAt,
        recommendationId: s.recommendationId,
      ),
    for (final s in localSessions)
      CoachConversationItem(
        id: s.id,
        title: s.title,
        updatedAt: s.updatedAt,
        localTurnCount: s.turns.length,
      ),
  ];

  CoachConversationItem? get activeSession {
    final id = activeSessionId;
    if (id == null) return null;
    for (final session in sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  CoachChatState copyWith({
    String? activeSessionId,
    bool clearActiveSessionId = false,
    List<ChatConversationSummary>? serverConversations,
    List<ChatSession>? localSessions,
    List<CoachChatMessageItem>? messages,
    int? nextOffset,
    bool clearNextOffset = false,
    int? nextBeforeId,
    bool clearNextBeforeId = false,
    bool? isSending,
    String? pendingMessage,
    String? partialReply,
    bool? isHistoryLoaded,
    bool? isLoadingConversation,
    bool? isLoadingMoreConversations,
    bool? isLoadingOlderMessages,
    Object? error,
    bool clearError = false,
    Object? historyError,
    bool clearHistoryError = false,
  }) {
    return CoachChatState(
      activeSessionId: clearActiveSessionId
          ? null
          : (activeSessionId ?? this.activeSessionId),
      serverConversations: serverConversations ?? this.serverConversations,
      localSessions: localSessions ?? this.localSessions,
      messages: messages ?? this.messages,
      nextOffset: clearNextOffset ? null : (nextOffset ?? this.nextOffset),
      nextBeforeId: clearNextBeforeId
          ? null
          : (nextBeforeId ?? this.nextBeforeId),
      isSending: isSending ?? this.isSending,
      pendingMessage: isSending == false
          ? ''
          : (pendingMessage ?? this.pendingMessage),
      partialReply: isSending == false
          ? ''
          : (partialReply ?? this.partialReply),
      isHistoryLoaded: isHistoryLoaded ?? this.isHistoryLoaded,
      isLoadingConversation:
          isLoadingConversation ?? this.isLoadingConversation,
      isLoadingMoreConversations:
          isLoadingMoreConversations ?? this.isLoadingMoreConversations,
      isLoadingOlderMessages:
          isLoadingOlderMessages ?? this.isLoadingOlderMessages,
      error: clearError ? null : (error ?? this.error),
      historyError: clearHistoryError
          ? null
          : (historyError ?? this.historyError),
    );
  }
}

class CoachChatNotifier extends Notifier<CoachChatState> {
  static const int _pageSize = 20;
  String? _activeScope;
  CancelToken? _request;

  @override
  CoachChatState build() {
    final userId = ref.watch(authProvider.select((s) => s.user?.id));
    ref.watch(aiCoachRepositoryProvider);
    ref.onDispose(() => _request?.cancel());
    final scope = userId?.toString();
    _activeScope = scope;
    if (userId == null) {
      return const CoachChatState(isHistoryLoaded: true);
    }
    Future<void>.microtask(() => _restoreHistory(scope));
    return const CoachChatState();
  }

  ChatHistoryStore get _historyStore =>
      ref.read(localChatHistoryRepositoryProvider);

  AiCoachRepository get _coachRepo => ref.read(aiCoachRepositoryProvider);

  Future<void> _restoreHistory(String? scope) async {
    List<ChatSession> localSessions = const <ChatSession>[];
    String? savedActiveId;
    try {
      localSessions = await _historyStore.listSessions(userScope: scope);
      savedActiveId = await _historyStore.getActiveSessionId(userScope: scope);
    } catch (_) {
      localSessions = const <ChatSession>[];
    }
    if (_activeScope != scope) return;

    List<ChatConversationSummary> serverConversations =
        const <ChatConversationSummary>[];
    int? nextOffset;
    Object? historyError;

    try {
      final page = await _coachRepo.listConversations(
        limit: _pageSize,
        offset: 0,
      );
      serverConversations = page.items;
      nextOffset = page.nextOffset;
    } on ApiException catch (e) {
      // Older backends/mock adapters without `/chat/conversations` return 404.
      if (!e.isNotFound) {
        historyError = e;
      }
    } catch (e) {
      historyError = e;
    }
    if (_activeScope != scope) return;

    // Avoid overwriting if user already sent messages before restore finished.
    if (state.messages.isNotEmpty) {
      state = state.copyWith(
        serverConversations: serverConversations,
        localSessions: localSessions,
        nextOffset: nextOffset,
        clearNextOffset: nextOffset == null,
        isHistoryLoaded: true,
        historyError: historyError,
        clearHistoryError: historyError == null,
      );
      return;
    }

    final savedServerId = CoachChatState.parseServerId(savedActiveId);
    if (savedServerId != null) {
      final restored = await _loadServerConversationDetail(
        savedServerId,
        scope: scope,
      );
      if (_activeScope != scope) return;
      if (restored != null) {
        state = CoachChatState(
          activeSessionId: CoachChatState.serverKey(savedServerId),
          serverConversations: serverConversations,
          localSessions: localSessions,
          messages: restored.messages,
          nextOffset: nextOffset,
          nextBeforeId: restored.nextBeforeId,
          isHistoryLoaded: true,
          historyError: historyError,
        );
        return;
      }
      await _historyStore.setActiveSessionId('', userScope: scope);
      if (_activeScope != scope) return;
    }

    if (savedActiveId != null && savedActiveId.isNotEmpty) {
      final localMatch = _findLocalSession(localSessions, savedActiveId);
      if (localMatch != null) {
        state = CoachChatState(
          activeSessionId: localMatch.id,
          serverConversations: serverConversations,
          localSessions: localSessions,
          messages: _messagesFromSession(localMatch),
          nextOffset: nextOffset,
          isHistoryLoaded: true,
          historyError: historyError,
        );
        return;
      }
    }

    if (savedActiveId == null) {
      if (serverConversations.isNotEmpty) {
        final first = serverConversations.first;
        final detail = await _loadServerConversationDetail(
          first.id,
          scope: scope,
        );
        if (_activeScope != scope) return;
        if (detail != null) {
          state = CoachChatState(
            activeSessionId: CoachChatState.serverKey(first.id),
            serverConversations: serverConversations,
            localSessions: localSessions,
            messages: detail.messages,
            nextOffset: nextOffset,
            nextBeforeId: detail.nextBeforeId,
            isHistoryLoaded: true,
            historyError: historyError,
          );
          return;
        }
      } else if (localSessions.isNotEmpty) {
        final firstLocal = localSessions.first;
        state = CoachChatState(
          activeSessionId: firstLocal.id,
          serverConversations: serverConversations,
          localSessions: localSessions,
          messages: _messagesFromSession(firstLocal),
          nextOffset: nextOffset,
          isHistoryLoaded: true,
          historyError: historyError,
        );
        return;
      }
    }

    state = CoachChatState(
      serverConversations: serverConversations,
      localSessions: localSessions,
      nextOffset: nextOffset,
      isHistoryLoaded: true,
      historyError: historyError,
    );
  }

  Future<({List<CoachChatMessageItem> messages, int? nextBeforeId})?>
  _loadServerConversationDetail(int serverId, {required String? scope}) async {
    try {
      final detail = await _coachRepo.getConversationDetail(
        serverId,
        limit: _pageSize,
      );
      if (_activeScope != scope) return null;
      return (
        messages: detail.messages
            .map(_messageFromServer)
            .toList(growable: false),
        nextBeforeId: detail.nextBeforeId,
      );
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Refreshes the first page of server-saved conversations (`GET /chat/conversations`).
  Future<void> refreshConversations() async {
    if (ref.read(authProvider).isGuest) return;
    final scope = _activeScope;
    if (scope == null) return;
    try {
      final page = await _coachRepo.listConversations(
        limit: _pageSize,
        offset: 0,
      );
      if (_activeScope != scope) return;
      state = state.copyWith(
        serverConversations: page.items,
        nextOffset: page.nextOffset,
        clearNextOffset: page.nextOffset == null,
        clearHistoryError: true,
      );
    } catch (e) {
      if (_activeScope == scope) {
        state = state.copyWith(historyError: e);
      }
    }
  }

  /// Loads the next page of server-saved conversations using `next_offset`.
  Future<void> loadMoreConversations() async {
    final offset = state.nextOffset;
    if (offset == null || state.isLoadingMoreConversations) return;
    final scope = _activeScope;
    state = state.copyWith(
      isLoadingMoreConversations: true,
      clearHistoryError: true,
    );
    try {
      final page = await _coachRepo.listConversations(
        limit: _pageSize,
        offset: offset,
      );
      if (_activeScope != scope) return;
      final existingIds = state.serverConversations.map((c) => c.id).toSet();
      final merged = <ChatConversationSummary>[
        ...state.serverConversations,
        for (final item in page.items)
          if (!existingIds.contains(item.id)) item,
      ];
      state = state.copyWith(
        serverConversations: merged,
        nextOffset: page.nextOffset,
        clearNextOffset: page.nextOffset == null,
        isLoadingMoreConversations: false,
      );
    } catch (e) {
      if (_activeScope == scope) {
        state = state.copyWith(
          isLoadingMoreConversations: false,
          historyError: e,
        );
      }
    }
  }

  /// Loads older messages in the active server conversation via `before_id`
  /// and prepends them to the start of the message list.
  Future<void> loadOlderMessages() async {
    final serverId = state.activeServerConversationId;
    final beforeId = state.nextBeforeId;
    if (serverId == null ||
        beforeId == null ||
        state.isLoadingOlderMessages ||
        state.isLoadingConversation) {
      return;
    }

    final scope = _activeScope;
    state = state.copyWith(isLoadingOlderMessages: true, clearError: true);
    try {
      final detail = await _coachRepo.getConversationDetail(
        serverId,
        limit: _pageSize,
        beforeId: beforeId,
      );
      if (_activeScope != scope ||
          state.activeServerConversationId != serverId) {
        return;
      }

      final existingMsgIds = state.messages
          .map((m) => m.messageId)
          .whereType<int>()
          .toSet();
      final older = <CoachChatMessageItem>[
        for (final m in detail.messages)
          if (!existingMsgIds.contains(m.id)) _messageFromServer(m),
      ];
      state = state.copyWith(
        messages: <CoachChatMessageItem>[...older, ...state.messages],
        nextBeforeId: detail.nextBeforeId,
        clearNextBeforeId: detail.nextBeforeId == null,
        isLoadingOlderMessages: false,
      );
    } catch (e) {
      if (_activeScope == scope) {
        state = state.copyWith(isLoadingOlderMessages: false, error: e);
      }
    }
  }

  /// Sends a chat turn (`POST /chat?lang=...`).
  ///
  /// - Legacy local sessions keep using stateless `history` locally.
  /// - New chats send `save: true` and store the returned `conversation_id`.
  /// - Active server conversations send `conversation_id` (server manages history).
  Future<bool> sendMessage(
    String rawText, {
    required String lang,
    int? recommendationId,
    bool sharePersonalContext = false,
    String? nutritionReceipt,
  }) async {
    if (ref.read(authProvider).isGuest) return false;
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || state.isSending || state.isLoadingConversation) {
      return false;
    }

    final clampedMessage = trimmed.length <= AiCoachRepository.maxMessageChars
        ? trimmed
        : trimmed.substring(0, AiCoachRepository.maxMessageChars);

    final scope = _activeScope;
    final baselineMessages = List<CoachChatMessageItem>.from(state.messages);
    final activeServerId = state.activeServerConversationId;
    final activeLocal = _findLocalSession(
      state.localSessions,
      state.activeSessionId,
    );
    final isLegacyLocal = activeServerId == null && activeLocal != null;
    final experienceLevel = sharePersonalContext
        ? ref.read(settingsProvider).experienceLevel.apiValue
        : null;

    final request = _request = CancelToken();
    void onDelta(String text) {
      if (!request.isCancelled && _activeScope == scope) {
        state = state.copyWith(partialReply: state.partialReply + text);
      }
    }

    state = state.copyWith(
      isSending: true,
      pendingMessage: clampedMessage,
      clearError: true,
    );

    try {
      if (isLegacyLocal) {
        return await _sendLegacyLocalTurn(
          clampedMessage: clampedMessage,
          lang: lang,
          recommendationId: recommendationId,
          scope: scope,
          baselineMessages: baselineMessages,
          existingSession: activeLocal,
          request: request,
          onDelta: onDelta,
          sharePersonalContext: sharePersonalContext,
          experienceLevel: experienceLevel,
          nutritionReceipt: nutritionReceipt,
        );
      }

      if (activeServerId != null) {
        final reply = await _coachRepo.sendChat(
          message: clampedMessage,
          conversationId: activeServerId,
          sharePersonalContext: sharePersonalContext,
          experienceLevel: experienceLevel,
          nutritionReceipt: nutritionReceipt,
          lang: lang,
          cancelToken: request,
          onDelta: onDelta,
        );
        if (request.isCancelled || _activeScope != scope) return false;

        final updatedMessages = <CoachChatMessageItem>[
          ...baselineMessages,
          CoachChatMessageItem(
            turn: ChatTurn(role: 'user', content: clampedMessage),
          ),
          CoachChatMessageItem(
            turn: ChatTurn(role: 'assistant', content: reply.reply.trim()),
            isMock: reply.isMock,
          ),
        ];

        state = state.copyWith(
          messages: updatedMessages,
          isSending: false,
          clearError: true,
        );
        // Refresh page 0 so conversation ordering stays synced with updated_at.
        await refreshConversations();
        return true;
      }

      // Starting a brand-new server-saved conversation (`save: true`).
      final reply = await _coachRepo.sendChat(
        message: clampedMessage,
        save: true,
        sharePersonalContext: sharePersonalContext,
        experienceLevel: experienceLevel,
        nutritionReceipt: nutritionReceipt,
        recommendationId: recommendationId,
        lang: lang,
        cancelToken: request,
        onDelta: onDelta,
      );
      if (request.isCancelled || _activeScope != scope) return false;

      final returnedServerId = reply.conversationId;
      if (returnedServerId == null) {
        // Fallback when talking to an older backend/mock without conversation_id.
        return await _persistNewLocalSession(
          clampedMessage: clampedMessage,
          reply: reply,
          scope: scope,
          baselineMessages: baselineMessages,
        );
      }

      final newSessionKey = CoachChatState.serverKey(returnedServerId);
      final updatedMessages = <CoachChatMessageItem>[
        ...baselineMessages,
        CoachChatMessageItem(
          turn: ChatTurn(role: 'user', content: clampedMessage),
        ),
        CoachChatMessageItem(
          turn: ChatTurn(role: 'assistant', content: reply.reply.trim()),
          isMock: reply.isMock,
        ),
      ];

      final now = DateTime.now().toUtc();
      final optimisticSummary = ChatConversationSummary(
        id: returnedServerId,
        title: ChatSession.titleFromFirstMessage(clampedMessage),
        recommendationId: recommendationId,
        createdAt: now,
        updatedAt: now,
      );

      await _historyStore.setActiveSessionId(newSessionKey, userScope: scope);
      if (request.isCancelled || _activeScope != scope) return false;

      state = state.copyWith(
        activeSessionId: newSessionKey,
        serverConversations: <ChatConversationSummary>[
          optimisticSummary,
          ...state.serverConversations.where((c) => c.id != returnedServerId),
        ],
        messages: updatedMessages,
        clearNextBeforeId: true,
        isSending: false,
        isHistoryLoaded: true,
        clearError: true,
      );

      await refreshConversations();
      return true;
    } on ApiException catch (e) {
      if (!request.isCancelled && _activeScope == scope) {
        if (activeServerId != null && e.isNotFound) {
          await _handleMissingServerConversation(activeServerId, scope: scope);
        }
        if (!request.isCancelled && _activeScope == scope) {
          state = state.copyWith(isSending: false, error: e);
        }
      }
      return false;
    } catch (e) {
      if (!request.isCancelled && _activeScope == scope) {
        state = state.copyWith(isSending: false, error: e);
      }
      return false;
    } finally {
      if (identical(_request, request)) _request = null;
    }
  }

  Future<bool> _sendLegacyLocalTurn({
    required String clampedMessage,
    required String lang,
    required int? recommendationId,
    required String? scope,
    required List<CoachChatMessageItem> baselineMessages,
    required ChatSession existingSession,
    required CancelToken request,
    required void Function(String) onDelta,
    required bool sharePersonalContext,
    required String? experienceLevel,
    required String? nutritionReceipt,
  }) async {
    final priorTurns = baselineMessages
        .map((m) => m.turn)
        .toList(growable: false);
    final boundedHistory =
        priorTurns.length <= AiCoachRepository.maxHistoryTurns
        ? priorTurns
        : priorTurns.sublist(
            priorTurns.length - AiCoachRepository.maxHistoryTurns,
          );

    final reply = await _coachRepo.sendChat(
      message: clampedMessage,
      history: boundedHistory,
      sharePersonalContext: sharePersonalContext,
      experienceLevel: experienceLevel,
      nutritionReceipt: nutritionReceipt,
      lang: lang,
      recommendationId: recommendationId,
      cancelToken: request,
      onDelta: onDelta,
    );
    if (request.isCancelled || _activeScope != scope) return false;

    final updated = <CoachChatMessageItem>[
      ...baselineMessages,
      CoachChatMessageItem(
        turn: ChatTurn(role: 'user', content: clampedMessage),
      ),
      CoachChatMessageItem(
        turn: ChatTurn(role: 'assistant', content: reply.reply.trim()),
        isMock: reply.isMock,
      ),
    ];

    final sessionTitle = existingSession.title.trim().isNotEmpty
        ? existingSession.title
        : ChatSession.titleFromFirstMessage(clampedMessage);

    final updatedSession = ChatSession(
      id: existingSession.id,
      title: sessionTitle,
      updatedAt: DateTime.now().toUtc(),
      turns: updated.map((m) => m.toSessionMessage()).toList(growable: false),
    );

    await _historyStore.saveSession(updatedSession, userScope: scope);
    await _historyStore.setActiveSessionId(
      existingSession.id,
      userScope: scope,
    );
    final refreshedLocal = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return false;

    state = state.copyWith(
      activeSessionId: existingSession.id,
      localSessions: refreshedLocal,
      messages: updated,
      clearNextBeforeId: true,
      isSending: false,
      isHistoryLoaded: true,
      clearError: true,
    );
    return true;
  }

  Future<bool> _persistNewLocalSession({
    required String clampedMessage,
    required ChatReply reply,
    required String? scope,
    required List<CoachChatMessageItem> baselineMessages,
  }) async {
    final updated = <CoachChatMessageItem>[
      ...baselineMessages,
      CoachChatMessageItem(
        turn: ChatTurn(role: 'user', content: clampedMessage),
      ),
      CoachChatMessageItem(
        turn: ChatTurn(role: 'assistant', content: reply.reply.trim()),
        isMock: reply.isMock,
      ),
    ];
    final sessionId = 'chat_${DateTime.now().microsecondsSinceEpoch}';
    final updatedSession = ChatSession(
      id: sessionId,
      title: ChatSession.titleFromFirstMessage(clampedMessage),
      updatedAt: DateTime.now().toUtc(),
      turns: updated.map((m) => m.toSessionMessage()).toList(growable: false),
    );
    await _historyStore.saveSession(updatedSession, userScope: scope);
    await _historyStore.setActiveSessionId(sessionId, userScope: scope);
    final refreshedLocal = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return false;

    state = state.copyWith(
      activeSessionId: sessionId,
      localSessions: refreshedLocal,
      messages: updated,
      clearNextBeforeId: true,
      isSending: false,
      isHistoryLoaded: true,
      clearError: true,
    );
    return true;
  }

  /// Starts a fresh empty conversation while keeping past sessions saved.
  Future<void> startNewChat() async {
    if (state.isSending || state.isLoadingConversation) return;
    final scope = _activeScope;
    await _historyStore.setActiveSessionId('', userScope: scope);
    state = state.copyWith(
      clearActiveSessionId: true,
      messages: const <CoachChatMessageItem>[],
      clearNextBeforeId: true,
      clearError: true,
    );
  }

  /// Switches to an existing saved conversation (server or legacy local).
  Future<bool> selectSession(String sessionId) async {
    if (state.isSending || state.isLoadingConversation) return false;
    final scope = _activeScope;
    final serverId = CoachChatState.parseServerId(sessionId);
    if (serverId != null) {
      state = state.copyWith(isLoadingConversation: true, clearError: true);
      try {
        final detail = await _coachRepo.getConversationDetail(
          serverId,
          limit: _pageSize,
        );
        if (_activeScope != scope) return false;
        await _historyStore.setActiveSessionId(sessionId, userScope: scope);
        if (_activeScope != scope) return false;
        state = state.copyWith(
          activeSessionId: sessionId,
          messages: detail.messages
              .map(_messageFromServer)
              .toList(growable: false),
          nextBeforeId: detail.nextBeforeId,
          clearNextBeforeId: detail.nextBeforeId == null,
          isLoadingConversation: false,
          clearError: true,
        );
        return true;
      } on ApiException catch (e) {
        if (_activeScope != scope) return false;
        if (e.isNotFound) {
          await _handleMissingServerConversation(serverId, scope: scope);
        }
        state = state.copyWith(isLoadingConversation: false, error: e);
        return false;
      } catch (e) {
        if (_activeScope == scope) {
          state = state.copyWith(isLoadingConversation: false, error: e);
        }
        return false;
      }
    }

    final target = _findLocalSession(state.localSessions, sessionId);
    if (target == null) return false;
    await _historyStore.setActiveSessionId(target.id, userScope: scope);
    state = state.copyWith(
      activeSessionId: target.id,
      messages: _messagesFromSession(target),
      clearNextBeforeId: true,
      clearError: true,
    );
    return true;
  }

  /// Renames a saved conversation without changing list order.
  Future<bool> renameSession(String sessionId, String newTitle) async {
    if (state.isSending) return false;
    final sanitized = AiCoachRepository.sanitizeConversationTitle(newTitle);
    if (sanitized.isEmpty) return false;
    final scope = _activeScope;
    final serverId = CoachChatState.parseServerId(sessionId);

    if (serverId != null) {
      try {
        final updated = await _coachRepo.renameConversation(
          serverId,
          sanitized,
        );
        if (_activeScope != scope) return false;
        state = state.copyWith(
          serverConversations: state.serverConversations
              .map((c) => c.id == serverId ? updated : c)
              .toList(growable: false),
          clearHistoryError: true,
        );
        return true;
      } on ApiException catch (e) {
        if (_activeScope != scope) return false;
        if (e.isNotFound) {
          await _handleMissingServerConversation(serverId, scope: scope);
        }
        state = state.copyWith(historyError: e);
        return false;
      } catch (e) {
        if (_activeScope == scope) {
          state = state.copyWith(historyError: e);
        }
        return false;
      }
    }

    await _historyStore.renameSession(sessionId, sanitized, userScope: scope);
    final refreshed = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return false;
    state = state.copyWith(localSessions: refreshed);
    return true;
  }

  /// Deletes a saved conversation by ID (`DELETE /chat/conversations/{id}` or local).
  ///
  /// Returns `true` when deleted cleanly, or `false` if already unavailable (404)
  /// or an error occurred.
  Future<bool> deleteSession(String sessionId) async {
    if (state.isSending) return false;
    final scope = _activeScope;
    final serverId = CoachChatState.parseServerId(sessionId);
    final deletedActive = state.activeSessionId == sessionId;

    if (serverId != null) {
      try {
        await _coachRepo.deleteConversation(serverId);
        if (_activeScope != scope) return false;
        await _removeServerConversationLocally(
          serverId,
          deletedActive: deletedActive,
          scope: scope,
        );
        await refreshConversations();
        return true;
      } on ApiException catch (e) {
        if (_activeScope != scope) return false;
        if (e.isNotFound) {
          await _removeServerConversationLocally(
            serverId,
            deletedActive: deletedActive,
            scope: scope,
          );
          await refreshConversations();
          state = state.copyWith(historyError: e);
          return false;
        }
        state = state.copyWith(historyError: e);
        return false;
      } catch (e) {
        if (_activeScope == scope) {
          state = state.copyWith(historyError: e);
        }
        return false;
      }
    }

    await _historyStore.deleteSession(sessionId, userScope: scope);
    final refreshed = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return false;
    if (deletedActive) {
      await _historyStore.setActiveSessionId('', userScope: scope);
      if (_activeScope != scope) return false;
    }

    state = state.copyWith(
      localSessions: refreshed,
      clearActiveSessionId: deletedActive,
      messages: deletedActive ? const <CoachChatMessageItem>[] : state.messages,
      clearNextBeforeId: deletedActive,
      clearError: true,
    );
    return true;
  }

  /// Deletes the currently active conversation (leaving other saved sessions).
  Future<bool> clearChat() async {
    if (state.isSending) return false;
    final activeId = state.activeSessionId;
    if (activeId != null) {
      return deleteSession(activeId);
    }
    final scope = _activeScope;
    await _coachRepo.clearLocalHistory();
    await _historyStore.setActiveSessionId('', userScope: scope);
    if (_activeScope != scope) return false;
    state = state.copyWith(
      clearActiveSessionId: true,
      messages: const <CoachChatMessageItem>[],
      clearNextBeforeId: true,
      clearError: true,
    );
    return true;
  }

  Future<void> _handleMissingServerConversation(
    int serverId, {
    required String? scope,
  }) async {
    final wasActive = state.activeServerConversationId == serverId;
    await _removeServerConversationLocally(
      serverId,
      deletedActive: wasActive,
      scope: scope,
    );
  }

  Future<void> _removeServerConversationLocally(
    int serverId, {
    required bool deletedActive,
    required String? scope,
  }) async {
    if (deletedActive) {
      await _historyStore.setActiveSessionId('', userScope: scope);
      if (_activeScope != scope) return;
    }
    state = state.copyWith(
      serverConversations: state.serverConversations
          .where((c) => c.id != serverId)
          .toList(growable: false),
      clearActiveSessionId: deletedActive,
      messages: deletedActive ? const <CoachChatMessageItem>[] : state.messages,
      clearNextBeforeId: deletedActive,
      clearError: true,
    );
  }

  static ChatSession? _findLocalSession(
    List<ChatSession> sessions,
    String? sessionId,
  ) {
    if (sessionId == null) return null;
    for (final session in sessions) {
      if (session.id == sessionId) return session;
    }
    return null;
  }

  static CoachChatMessageItem _messageFromServer(ChatMessageOut msg) {
    return CoachChatMessageItem(
      turn: msg.toChatTurn(),
      isMock: msg.isMock ?? false,
      messageId: msg.id,
    );
  }

  static List<CoachChatMessageItem> _messagesFromSession(ChatSession session) {
    return session.turns
        .map(
          (t) => CoachChatMessageItem(turn: t.toChatTurn(), isMock: t.isMock),
        )
        .toList(growable: false);
  }
}

final coachChatProvider = NotifierProvider<CoachChatNotifier, CoachChatState>(
  CoachChatNotifier.new,
);
