import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/repositories/ai_coach_repository.dart';
import '../../../data/repositories/local_chat_history_repository.dart';
import '../../auth/application/auth_provider.dart';

/// State for the Personal Advice section (`POST /advice`).
class CoachAdviceState {
  const CoachAdviceState({this.result, this.isLoading = false, this.error});

  final AdviceResult? result;
  final bool isLoading;
  final Object? error;

  CoachAdviceState copyWith({
    AdviceResult? result,
    bool? isLoading,
    Object? error,
    bool clearError = false,
  }) {
    return CoachAdviceState(
      result: result ?? this.result,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CoachAdviceNotifier extends Notifier<CoachAdviceState> {
  @override
  CoachAdviceState build() {
    ref.watch(authProvider.select((s) => s.user?.id));
    return const CoachAdviceState();
  }

  Future<void> generateAdvice({required String lang}) async {
    if (ref.read(authProvider).isGuest) return;
    if (state.isLoading) return;
    final requestUserId = ref.read(authProvider).user?.id;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref
          .read(aiCoachRepositoryProvider)
          .getAdvice(lang: lang);
      if (ref.read(authProvider).user?.id != requestUserId) return;
      state = CoachAdviceState(result: result, isLoading: false);
    } catch (e) {
      if (ref.read(authProvider).user?.id != requestUserId) return;
      state = state.copyWith(isLoading: false, error: e);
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
  const CoachChatMessageItem({required this.turn, this.isMock = false});

  final ChatTurn turn;
  final bool isMock;

  bool get isUser => turn.role == 'user';
  bool get isAssistant => turn.role == 'assistant';

  ChatSessionMessage toSessionMessage() => ChatSessionMessage(
    role: turn.role,
    content: turn.content,
    isMock: isMock,
  );
}

/// State for the Conversational Coach Chat section (`POST /chat`) with
/// multi-session local persistence.
class CoachChatState {
  const CoachChatState({
    this.activeSessionId,
    this.sessions = const <ChatSession>[],
    this.messages = const <CoachChatMessageItem>[],
    this.isSending = false,
    this.isHistoryLoaded = false,
    this.error,
  });

  final String? activeSessionId;
  final List<ChatSession> sessions;
  final List<CoachChatMessageItem> messages;
  final bool isSending;
  final bool isHistoryLoaded;
  final Object? error;

  bool get hasAnyMockReply => messages.any((m) => m.isAssistant && m.isMock);

  ChatSession? get activeSession {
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
    List<ChatSession>? sessions,
    List<CoachChatMessageItem>? messages,
    bool? isSending,
    bool? isHistoryLoaded,
    Object? error,
    bool clearError = false,
  }) {
    return CoachChatState(
      activeSessionId: clearActiveSessionId
          ? null
          : (activeSessionId ?? this.activeSessionId),
      sessions: sessions ?? this.sessions,
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      isHistoryLoaded: isHistoryLoaded ?? this.isHistoryLoaded,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CoachChatNotifier extends Notifier<CoachChatState> {
  String? _activeScope;

  @override
  CoachChatState build() {
    final userId = ref.watch(authProvider.select((s) => s.user?.id));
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

  Future<void> _restoreHistory(String? scope) async {
    try {
      final sessions = await _historyStore.listSessions(userScope: scope);
      final savedActiveId = await _historyStore.getActiveSessionId(
        userScope: scope,
      );
      if (_activeScope != scope) return;

      // Avoid overwriting if user already sent messages before restore finished.
      if (state.messages.isNotEmpty) {
        state = state.copyWith(sessions: sessions, isHistoryLoaded: true);
        return;
      }

      ChatSession? selected;
      if (savedActiveId != null && savedActiveId.isNotEmpty) {
        for (final s in sessions) {
          if (s.id == savedActiveId) {
            selected = s;
            break;
          }
        }
      } else if (savedActiveId == null && sessions.isNotEmpty) {
        // Never explicitly set to '' (e.g. fresh launch or legacy migration).
        selected = sessions.first;
      }

      if (selected != null) {
        state = CoachChatState(
          activeSessionId: selected.id,
          sessions: sessions,
          messages: _messagesFromSession(selected),
          isHistoryLoaded: true,
        );
      } else {
        state = CoachChatState(sessions: sessions, isHistoryLoaded: true);
      }
    } catch (_) {
      if (_activeScope == scope) {
        state = state.copyWith(isHistoryLoaded: true);
      }
    }
  }

  /// Sends a chat turn (`POST /chat?lang=...`), capping message to 1000 chars
  /// and history to the latest 20 turns via [AiCoachRepository].
  ///
  /// Returns `true` when the message succeeded (so the caller can clear input),
  /// or `false` on error / empty input.
  Future<bool> sendMessage(String rawText, {required String lang}) async {
    if (ref.read(authProvider).isGuest) return false;
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || state.isSending) return false;

    final clampedMessage = trimmed.length <= AiCoachRepository.maxMessageChars
        ? trimmed
        : trimmed.substring(0, AiCoachRepository.maxMessageChars);

    final priorTurns = state.messages
        .map((m) => m.turn)
        .toList(growable: false);
    final boundedHistory =
        priorTurns.length <= AiCoachRepository.maxHistoryTurns
        ? priorTurns
        : priorTurns.sublist(
            priorTurns.length - AiCoachRepository.maxHistoryTurns,
          );

    final scope = _activeScope;
    final baselineMessages = List<CoachChatMessageItem>.from(state.messages);
    final existingSession = state.activeSession;

    state = state.copyWith(isSending: true, clearError: true);

    try {
      final repo = ref.read(aiCoachRepositoryProvider);
      final reply = await repo.sendChat(
        message: clampedMessage,
        history: boundedHistory,
        lang: lang,
      );
      if (_activeScope != scope) return false;
      if (reply.reply.trim().isEmpty) {
        throw const ApiException(
          message: 'Empty AI response',
          isEmptyResponse: true,
        );
      }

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

      final sessionId =
          existingSession?.id ??
          'chat_${DateTime.now().microsecondsSinceEpoch}';
      final sessionTitle =
          existingSession != null && existingSession.title.trim().isNotEmpty
          ? existingSession.title
          : ChatSession.titleFromFirstMessage(clampedMessage);

      final updatedSession = ChatSession(
        id: sessionId,
        title: sessionTitle,
        updatedAt: DateTime.now().toUtc(),
        turns: updated.map((m) => m.toSessionMessage()).toList(growable: false),
      );

      await _historyStore.saveSession(updatedSession, userScope: scope);
      await _historyStore.setActiveSessionId(sessionId, userScope: scope);
      final refreshedSessions = await _historyStore.listSessions(
        userScope: scope,
      );
      if (_activeScope != scope) return false;

      state = state.copyWith(
        activeSessionId: sessionId,
        sessions: refreshedSessions,
        messages: updated,
        isSending: false,
        isHistoryLoaded: true,
        clearError: true,
      );
      return true;
    } catch (e) {
      if (_activeScope == scope) {
        state = state.copyWith(isSending: false, error: e);
      }
      return false;
    }
  }

  /// Starts a fresh empty conversation while keeping past sessions saved.
  Future<void> startNewChat() async {
    if (state.isSending) return;
    final scope = _activeScope;
    await _historyStore.setActiveSessionId('', userScope: scope);
    state = state.copyWith(
      clearActiveSessionId: true,
      messages: const <CoachChatMessageItem>[],
      clearError: true,
    );
  }

  /// Switches to an existing saved conversation session.
  Future<void> selectSession(String sessionId) async {
    if (state.isSending) return;
    ChatSession? target;
    for (final session in state.sessions) {
      if (session.id == sessionId) {
        target = session;
        break;
      }
    }
    if (target == null) return;

    final scope = _activeScope;
    await _historyStore.setActiveSessionId(target.id, userScope: scope);
    state = state.copyWith(
      activeSessionId: target.id,
      messages: _messagesFromSession(target),
      clearError: true,
    );
  }

  /// Renames a saved conversation session locally without changing message order.
  Future<void> renameSession(String sessionId, String newTitle) async {
    if (state.isSending) return;
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final scope = _activeScope;
    await _historyStore.renameSession(sessionId, trimmed, userScope: scope);
    final refreshed = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return;
    state = state.copyWith(sessions: refreshed);
  }

  /// Deletes a saved conversation session by ID.
  Future<void> deleteSession(String sessionId) async {
    if (state.isSending) return;
    final scope = _activeScope;
    await _historyStore.deleteSession(sessionId, userScope: scope);
    final refreshed = await _historyStore.listSessions(userScope: scope);
    if (_activeScope != scope) return;
    final deletedActive = state.activeSessionId == sessionId;
    if (deletedActive) {
      await _historyStore.setActiveSessionId('', userScope: scope);
      if (_activeScope != scope) return;
    }

    state = state.copyWith(
      sessions: refreshed,
      clearActiveSessionId: deletedActive,
      messages: deletedActive ? const <CoachChatMessageItem>[] : state.messages,
      clearError: true,
    );
  }

  /// Deletes the currently active conversation (leaving other saved sessions).
  Future<void> clearChat() async {
    if (state.isSending) return;
    final scope = _activeScope;
    final activeId = state.activeSessionId;
    if (activeId != null) {
      await _historyStore.deleteSession(activeId, userScope: scope);
    } else {
      await ref.read(aiCoachRepositoryProvider).clearLocalHistory();
    }
    final refreshed = await _historyStore.listSessions(userScope: scope);
    await _historyStore.setActiveSessionId('', userScope: scope);
    if (_activeScope != scope) return;
    state = state.copyWith(
      clearActiveSessionId: true,
      sessions: refreshed,
      messages: const <CoachChatMessageItem>[],
      clearError: true,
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
