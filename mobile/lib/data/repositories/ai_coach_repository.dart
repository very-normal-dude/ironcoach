import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../../core/network/api_client.dart';
import '../models/ai_coach.dart';

/// Repository for `/advice` and `/chat` endpoints plus local chat history
/// persistence.
class AiCoachRepository {
  AiCoachRepository({required ApiClient client, SharedPreferences? prefs})
    : _client = client,
      _prefs = prefs;

  static const String _historyStorageKey = 'iron_coach_ai_chat_history';
  static const int maxHistoryTurns = 20;
  static const int maxMessageChars = 1000;

  final ApiClient _client;
  final SharedPreferences? _prefs;

  /// Requests weekly coaching advice (`POST /advice?lang=ar|en`).
  Future<AdviceResult> getAdvice({String lang = 'en'}) async {
    final normalizedLang = lang == 'ar' ? 'ar' : 'en';
    final response = await _client.post<Map<String, dynamic>>(
      '/advice',
      queryParameters: <String, dynamic>{'lang': normalizedLang},
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'Empty AI response',
        isEmptyResponse: true,
      );
    }
    final result = AdviceResult.fromJson(data);
    if (result.advice.trim().isEmpty) {
      throw const ApiException(
        message: 'Empty AI response',
        isEmptyResponse: true,
      );
    }
    return result;
  }

  /// Sends a chat turn to the AI coach (`POST /chat?lang=ar|en|auto`).
  ///
  /// Enforces `docs/openapi.json` limits:
  /// - [message] clamped to 1000 characters.
  /// - [history] capped at the latest 20 turns, each clamped to 1000 chars.
  Future<ChatReply> sendChat({
    required String message,
    List<ChatTurn> history = const <ChatTurn>[],
    String lang = 'auto',
    int? recommendationId,
  }) async {
    final normalizedLang = switch (lang) {
      'ar' || 'en' || 'auto' => lang,
      _ => 'auto',
    };

    final boundedMessage = _clampContent(message.trim());
    if (boundedMessage.isEmpty) {
      throw const ApiException(
        message: 'Message cannot be empty',
        statusCode: 422,
      );
    }
    final boundedHistory = _sanitizeTurns(history);

    final response = await _client.post<Map<String, dynamic>>(
      '/chat',
      queryParameters: <String, dynamic>{'lang': normalizedLang},
      data: <String, dynamic>{
        'message': boundedMessage,
        'recommendation_id': ?recommendationId,
        'history': boundedHistory
            .map((turn) => turn.toJson())
            .toList(growable: false),
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'Empty AI response',
        isEmptyResponse: true,
      );
    }
    final reply = ChatReply.fromJson(data);
    if (reply.reply.trim().isEmpty) {
      throw const ApiException(
        message: 'Empty AI response',
        isEmptyResponse: true,
      );
    }
    return reply;
  }

  /// Loads locally stored chat history (oldest first).
  Future<List<ChatTurn>> loadLocalHistory() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyStorageKey);
    if (raw == null || raw.isEmpty) {
      return const <ChatTurn>[];
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ChatTurn.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <ChatTurn>[];
    }
  }

  /// Persists up to [maxHistoryTurns] recent chat turns locally.
  Future<void> saveLocalHistory(List<ChatTurn> turns) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final bounded = _sanitizeTurns(turns);
    await prefs.setString(
      _historyStorageKey,
      jsonEncode(bounded.map((t) => t.toJson()).toList(growable: false)),
    );
  }

  /// Clears locally persisted chat history.
  Future<void> clearLocalHistory() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.remove(_historyStorageKey);
  }

  static List<ChatTurn> _sanitizeTurns(List<ChatTurn> turns) {
    final valid = turns
        .where((t) => t.content.trim().isNotEmpty)
        .map(
          (t) => ChatTurn(
            role: t.role == 'assistant' ? 'assistant' : 'user',
            content: _clampContent(t.content.trim()),
          ),
        )
        .toList(growable: false);

    if (valid.length <= maxHistoryTurns) {
      return valid;
    }
    return valid.sublist(valid.length - maxHistoryTurns);
  }

  static String _clampContent(String text) {
    if (text.length <= maxMessageChars) {
      return text;
    }
    return text.substring(0, maxMessageChars);
  }
}

final aiCoachRepositoryProvider = Provider<AiCoachRepository>((ref) {
  return AiCoachRepository(
    client: ref.watch(apiClientProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
