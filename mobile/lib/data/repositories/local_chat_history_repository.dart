import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/ai_coach.dart';
import 'ai_coach_repository.dart';

/// Swappable chat session persistence contract.
///
/// Currently implemented locally via [LocalChatHistoryRepository]; can be
/// swapped to a backend API implementation without changing UI or providers.
abstract class ChatHistoryStore {
  Future<List<ChatSession>> listSessions({String? userScope});
  Future<String?> getActiveSessionId({String? userScope});
  Future<void> setActiveSessionId(String? sessionId, {String? userScope});
  Future<void> saveSession(ChatSession session, {String? userScope});
  Future<void> renameSession(
    String sessionId,
    String newTitle, {
    String? userScope,
  });
  Future<void> deleteSession(String sessionId, {String? userScope});
  Future<void> clearAll({String? userScope});
}

/// Multi-session local chat history repository backed by `shared_preferences`.
class LocalChatHistoryRepository implements ChatHistoryStore {
  LocalChatHistoryRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String sessionsStorageKeyPrefix =
      'iron_coach_ai_chat_sessions_v1';
  static const String activeSessionKeyPrefix = 'iron_coach_ai_active_chat_v1';
  static const String legacyHistoryStorageKey = 'iron_coach_ai_chat_history';
  static const int maxSavedSessions = 50;
  static const int maxTurnsPerSession = 60;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String _sessionsKey(String? userScope) {
    final clean = userScope?.trim();
    if (clean == null || clean.isEmpty) return sessionsStorageKeyPrefix;
    return '${sessionsStorageKeyPrefix}_$clean';
  }

  static String _activeKey(String? userScope) {
    final clean = userScope?.trim();
    if (clean == null || clean.isEmpty) return activeSessionKeyPrefix;
    return '${activeSessionKeyPrefix}_$clean';
  }

  @override
  Future<List<ChatSession>> listSessions({String? userScope}) async {
    final prefs = await _getPrefs();
    final key = _sessionsKey(userScope);
    final raw = prefs.getString(key);

    if (raw != null && raw.isNotEmpty) {
      final parsed = _decodeSessions(raw);
      if (parsed.isNotEmpty) {
        return _sorted(parsed);
      }
    }

    // Migrate single-session legacy history if present.
    final migrated = await _migrateLegacyIfPresent(prefs, userScope: userScope);
    if (migrated != null) {
      return <ChatSession>[migrated];
    }

    return const <ChatSession>[];
  }

  @override
  Future<String?> getActiveSessionId({String? userScope}) async {
    final prefs = await _getPrefs();
    return prefs.getString(_activeKey(userScope));
  }

  @override
  Future<void> setActiveSessionId(
    String? sessionId, {
    String? userScope,
  }) async {
    final prefs = await _getPrefs();
    final key = _activeKey(userScope);
    if (sessionId == null) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, sessionId);
  }

  @override
  Future<void> saveSession(ChatSession session, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listSessions(userScope: userScope);
    final sanitizedTurns = _sanitizeTurns(session.turns);
    final sanitizedTitle = session.title.trim().isNotEmpty
        ? session.title.trim()
        : ChatSession.titleFromFirstMessage(
            sanitizedTurns.isNotEmpty ? sanitizedTurns.first.content : '',
          );

    final normalized = ChatSession(
      id: session.id,
      title: sanitizedTitle,
      updatedAt: session.updatedAt.toUtc(),
      turns: sanitizedTurns,
    );

    final updated = <ChatSession>[
      normalized,
      ...existing.where((s) => s.id != normalized.id),
    ];

    final sorted = _sorted(updated);
    final capped = sorted.length <= maxSavedSessions
        ? sorted
        : sorted.sublist(0, maxSavedSessions);

    await prefs.setString(
      _sessionsKey(userScope),
      jsonEncode(capped.map((s) => s.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> renameSession(
    String sessionId,
    String newTitle, {
    String? userScope,
  }) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final prefs = await _getPrefs();
    final existing = await listSessions(userScope: userScope);
    final updated = existing
        .map((s) => s.id == sessionId ? s.copyWith(title: trimmed) : s)
        .toList(growable: false);
    await prefs.setString(
      _sessionsKey(userScope),
      jsonEncode(updated.map((s) => s.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> deleteSession(String sessionId, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listSessions(userScope: userScope);
    final remaining = existing
        .where((s) => s.id != sessionId)
        .toList(growable: false);

    if (remaining.isEmpty) {
      await prefs.remove(_sessionsKey(userScope));
      await prefs.remove(legacyHistoryStorageKey);
    } else {
      await prefs.setString(
        _sessionsKey(userScope),
        jsonEncode(remaining.map((s) => s.toJson()).toList(growable: false)),
      );
    }

    final active = prefs.getString(_activeKey(userScope));
    if (active == sessionId) {
      await prefs.setString(_activeKey(userScope), '');
    }
  }

  @override
  Future<void> clearAll({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_sessionsKey(userScope));
    await prefs.remove(_activeKey(userScope));
    await prefs.remove(legacyHistoryStorageKey);
  }

  Future<ChatSession?> _migrateLegacyIfPresent(
    SharedPreferences prefs, {
    String? userScope,
  }) async {
    final legacyRaw = prefs.getString(legacyHistoryStorageKey);
    if (legacyRaw == null || legacyRaw.isEmpty) return null;

    try {
      final decoded = jsonDecode(legacyRaw) as List<dynamic>;
      final turns = _sanitizeTurns(
        decoded
            .whereType<Map<String, dynamic>>()
            .map(ChatSessionMessage.fromJson)
            .toList(growable: false),
      );
      if (turns.isEmpty) return null;

      final firstUser = turns.firstWhere(
        (t) => t.role == 'user',
        orElse: () => turns.first,
      );

      final session = ChatSession(
        id: 'legacy_chat',
        title: ChatSession.titleFromFirstMessage(firstUser.content),
        updatedAt: DateTime.now().toUtc(),
        turns: turns,
      );

      await prefs.setString(
        _sessionsKey(userScope),
        jsonEncode(<Map<String, dynamic>>[session.toJson()]),
      );
      await prefs.remove(legacyHistoryStorageKey);
      return session;
    } catch (_) {
      return null;
    }
  }

  static List<ChatSession> _decodeSessions(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ChatSession.fromJson)
          .where((s) => s.id.trim().isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <ChatSession>[];
    }
  }

  static List<ChatSession> _sorted(List<ChatSession> sessions) {
    final copy = List<ChatSession>.from(sessions);
    copy.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  static List<ChatSessionMessage> _sanitizeTurns(
    List<ChatSessionMessage> turns,
  ) {
    final valid = turns
        .where((t) => t.content.trim().isNotEmpty)
        .map(
          (t) => ChatSessionMessage(
            role: t.role == 'assistant' ? 'assistant' : 'user',
            content: _clampContent(t.content.trim()),
            isMock: t.isMock,
          ),
        )
        .toList(growable: false);

    if (valid.length <= maxTurnsPerSession) {
      return valid;
    }
    return valid.sublist(valid.length - maxTurnsPerSession);
  }

  static String _clampContent(String text) {
    if (text.length <= AiCoachRepository.maxMessageChars) {
      return text;
    }
    return text.substring(0, AiCoachRepository.maxMessageChars);
  }
}

final localChatHistoryRepositoryProvider = Provider<ChatHistoryStore>((ref) {
  return LocalChatHistoryRepository(
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
