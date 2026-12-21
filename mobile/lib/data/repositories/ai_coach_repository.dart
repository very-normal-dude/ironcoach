import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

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
  Future<AdviceResult> getAdvice({
    int? accountId,
    String? nutritionReceipt,
    String lang = 'en',
    void Function(String)? onDelta,
    CancelToken? cancelToken,
  }) async {
    final normalizedLang = lang == 'ar' ? 'ar' : 'en';
    final data = await _postAi(
      '/advice',
      lang: normalizedLang,
      headers: accountId == null ? null : {'X-IronCoach-Account': accountId},
      data: {
        'mode': 'weekly',
        if (nutritionReceipt != null) ...{
          'nutrition_receipt': nutritionReceipt,
          'consent': true,
        },
      },
      onDelta: onDelta,
      cancelToken: cancelToken,
    );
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

  /// Requests rules-based daily home recommendation (`GET /advice/daily?lang=ar|en`).
  Future<DailyRecommendation> getDailyAdvice({String lang = 'en'}) async {
    final normalizedLang = lang == 'ar' ? 'ar' : 'en';
    final response = await _client.get<Map<String, dynamic>>(
      '/advice/daily',
      queryParameters: <String, dynamic>{'lang': normalizedLang},
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'Empty AI response',
        isEmptyResponse: true,
      );
    }
    return DailyRecommendation.fromJson(data);
  }

  /// Sends a chat turn to the AI coach (`POST /chat?lang=ar|en|auto`).
  ///
  /// - When [conversationId] is provided, continues that server conversation
  ///   (the server uses its stored history and bound `recommendation_id`).
  /// - When [save] is `true` and [conversationId] is null, starts a new
  ///   server-saved conversation (optionally linked to [recommendationId]).
  /// - Otherwise uses legacy stateless mode with [history] (capped at 20 turns).
  Future<ChatReply> sendChat({
    required String message,
    List<ChatTurn> history = const <ChatTurn>[],
    String lang = 'auto',
    int? recommendationId,
    bool save = false,
    int? conversationId,
    bool sharePersonalContext = false,
    String? experienceLevel,
    String? nutritionReceipt,
    void Function(String)? onDelta,
    CancelToken? cancelToken,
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

    final Map<String, dynamic> payload;
    if (conversationId != null) {
      payload = <String, dynamic>{
        'message': boundedMessage,
        'conversation_id': conversationId,
      };
    } else if (save) {
      payload = <String, dynamic>{
        'message': boundedMessage,
        'save': true,
        'recommendation_id': ?recommendationId,
      };
    } else {
      final boundedHistory = _sanitizeTurns(history);
      payload = <String, dynamic>{
        'message': boundedMessage,
        'recommendation_id': ?recommendationId,
        'history': boundedHistory
            .map((turn) => turn.toJson())
            .toList(growable: false),
      };
    }

    if (sharePersonalContext) {
      payload['share_personal_context'] = true;
      if (experienceLevel != null) {
        payload['experience_level'] = experienceLevel;
      }
      if (nutritionReceipt != null) {
        payload['nutrition_receipt'] = nutritionReceipt;
      }
    }

    final data = await _postAi(
      '/chat',
      lang: normalizedLang,
      data: payload,
      onDelta: onDelta,
      cancelToken: cancelToken,
    );
    return _parseReply(data);
  }

  Future<ChatReply> discussNutrition({
    required int accountId,
    required int recordId,
    required bool consent,
    required String message,
    required List<ChatTurn> history,
    required String lang,
    void Function(String)? onDelta,
    CancelToken? cancelToken,
  }) async {
    if (!consent || message.trim().isEmpty) {
      throw const ApiException(
        message: 'Consent and a question are required',
        statusCode: 422,
      );
    }
    final lastExchange = history.length <= 2
        ? history
        : history.sublist(history.length - 2);
    final data = await _postAi(
      '/chat/nutrition/$recordId',
      headers: {'X-IronCoach-Account': accountId},
      lang: lang,
      onDelta: onDelta,
      cancelToken: cancelToken,
      data: {
        'message': _clampContent(message.trim()),
        'consent': consent,
        'history': _sanitizeTurns(lastExchange).map((t) => t.toJson()).toList(),
      },
    );
    return _parseReply(data);
  }

  Future<Map<String, dynamic>?> _postAi(
    String path, {
    required String lang,
    Map<String, dynamic>? data,
    Map<String, dynamic>? headers,
    void Function(String)? onDelta,
    CancelToken? cancelToken,
  }) async {
    if (onDelta == null) {
      final response = await _client.post<Map<String, dynamic>>(
        path,
        queryParameters: {'lang': lang},
        options: Options(headers: headers),
        data: data,
        cancelToken: cancelToken,
      );
      return response.data;
    }

    final response = await _client.post<ResponseBody>(
      path,
      queryParameters: {'lang': lang, 'stream': true},
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          ...?headers,
          'Accept': 'application/x-ndjson, application/json',
        },
      ),
      data: data,
      cancelToken: cancelToken,
    );
    final body = response.data;
    if (body == null) return null;

    final chunks = utf8.decoder.bind(
      body.stream.timeout(
        _client.dio.options.receiveTimeout ?? const Duration(seconds: 45),
      ),
    );
    try {
      final contentType = response.headers.value(Headers.contentTypeHeader);
      if (contentType?.split(';').first.trim() != 'application/x-ndjson') {
        if (jsonDecode(await chunks.join())
            case final Map<String, dynamic> result) {
          return result;
        }
        throw const FormatException('Expected an AI response object');
      }

      await for (final line in chunks.transform(const LineSplitter())) {
        if (line.trim().isEmpty) continue;
        switch (jsonDecode(line)) {
          case {'type': 'delta', 'text': final String text}:
            onDelta(text);
          case {'type': 'done', 'result': final Map<String, dynamic> result}:
            return result;
          case {
            'type': 'error',
            'status_code': final int statusCode,
            'detail': final detail,
          }:
            throw ApiException.fromHttpError(statusCode, detail);
          default:
            throw const FormatException('Unknown stream event');
        }
      }
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(message: 'Request timed out.', isTimeout: true);
    } on FormatException {
      throw const ApiException(
        message: 'Invalid AI response.',
        statusCode: 502,
      );
    } on Exception {
      throw const ApiException(
        message: 'The AI response was interrupted.',
        isNetworkError: true,
      );
    }
    throw const ApiException(
      message: 'The AI response was interrupted.',
      statusCode: 502,
    );
  }

  ChatReply _parseReply(Map<String, dynamic>? data) {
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

  /// Lists server-saved coach conversations (`GET /chat/conversations`).
  Future<ChatConversationPage> listConversations({
    int limit = 20,
    int offset = 0,
  }) async {
    final boundedLimit = limit.clamp(1, 100);
    final boundedOffset = offset < 0 ? 0 : offset;
    final response = await _client.get<Map<String, dynamic>>(
      '/chat/conversations',
      queryParameters: <String, dynamic>{
        'limit': boundedLimit,
        'offset': boundedOffset,
      },
    );
    final data = response.data;
    if (data == null) {
      return const ChatConversationPage(items: <ChatConversationSummary>[]);
    }
    return ChatConversationPage.fromJson(data);
  }

  /// Loads a saved conversation and a page of chronological messages
  /// (`GET /chat/conversations/{id}`).
  Future<ChatConversationDetail> getConversationDetail(
    int conversationId, {
    int limit = 20,
    int? beforeId,
  }) async {
    final boundedLimit = limit.clamp(1, 100);
    final response = await _client.get<Map<String, dynamic>>(
      '/chat/conversations/$conversationId',
      queryParameters: <String, dynamic>{
        'limit': boundedLimit,
        if (beforeId != null && beforeId > 0) 'before_id': beforeId,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'Empty server response',
        isEmptyResponse: true,
      );
    }
    return ChatConversationDetail.fromJson(data);
  }

  /// Renames a saved conversation (`PATCH /chat/conversations/{id}`).
  ///
  /// Normalizes whitespace to a single line and caps at 100 chars.
  Future<ChatConversationSummary> renameConversation(
    int conversationId,
    String title,
  ) async {
    final sanitized = sanitizeConversationTitle(title);
    if (sanitized.isEmpty) {
      throw const ApiException(
        message: 'Title cannot be empty',
        statusCode: 422,
      );
    }
    final response = await _client.patch<Map<String, dynamic>>(
      '/chat/conversations/$conversationId',
      data: <String, dynamic>{'title': sanitized},
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(
        message: 'Empty server response',
        isEmptyResponse: true,
      );
    }
    return ChatConversationSummary.fromJson(data);
  }

  /// Deletes a saved conversation (`DELETE /chat/conversations/{id}`, 204 No Content).
  Future<void> deleteConversation(int conversationId) async {
    await _client.delete<void>('/chat/conversations/$conversationId');
  }

  /// Sanitizes a conversation title to match backend single-line 1..100 char rules.
  static String sanitizeConversationTitle(String rawTitle) {
    final stripped = rawTitle
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F\u2028\u2029]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (stripped.length <= 100) {
      return stripped;
    }
    return stripped.substring(0, 100).trimRight();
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
