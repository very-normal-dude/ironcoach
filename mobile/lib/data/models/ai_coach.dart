/// Coaching advice returned by `POST /advice` (`AdviceOut`).
class AdviceResult {
  const AdviceResult({
    required this.summary,
    required this.advice,
    required this.isMock,
  });

  final Map<String, dynamic> summary;
  final String advice;
  final bool isMock;

  factory AdviceResult.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['summary'];
    return AdviceResult(
      summary: rawSummary is Map
          ? Map<String, dynamic>.from(rawSummary)
          : const <String, dynamic>{},
      advice: (json['advice'] as String?) ?? '',
      isMock: (json['is_mock'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'summary': summary,
      'advice': advice,
      'is_mock': isMock,
    };
  }
}

/// Single conversation turn sent in `POST /chat` `history` (`ChatTurn`).
class ChatTurn {
  const ChatTurn({required this.role, required this.content});

  /// Must be `'user'` or `'assistant'`.
  final String role;

  /// Max 1000 characters per `docs/openapi.json`.
  final String content;

  factory ChatTurn.fromJson(Map<String, dynamic> json) {
    return ChatTurn(
      role: (json['role'] as String?) == 'assistant' ? 'assistant' : 'user',
      content: (json['content'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'role': role, 'content': content};
  }
}

/// AI coach reply returned by `POST /chat` (`ChatOut`).
class ChatReply {
  const ChatReply({
    required this.reply,
    required this.isMock,
    this.conversationId,
  });

  final String reply;
  final bool isMock;
  final int? conversationId;

  factory ChatReply.fromJson(Map<String, dynamic> json) {
    return ChatReply(
      reply: (json['reply'] as String?) ?? '',
      isMock: (json['is_mock'] as bool?) ?? false,
      conversationId: (json['conversation_id'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'reply': reply,
      'is_mock': isMock,
      if (conversationId != null) 'conversation_id': conversationId,
    };
  }
}

/// Server-persisted coach conversation summary (`ChatConversationOut`).
class ChatConversationSummary {
  const ChatConversationSummary({
    required this.id,
    required this.title,
    this.recommendationId,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final int? recommendationId;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ChatConversationSummary.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse((json['created_at'] as String?) ?? '');
    final updated = DateTime.tryParse((json['updated_at'] as String?) ?? '');
    return ChatConversationSummary(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      recommendationId: (json['recommendation_id'] as num?)?.toInt(),
      createdAt: (created ?? DateTime.now()).toUtc(),
      updatedAt: (updated ?? created ?? DateTime.now()).toUtc(),
    );
  }

  ChatConversationSummary copyWith({
    int? id,
    String? title,
    int? recommendationId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatConversationSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      recommendationId: recommendationId ?? this.recommendationId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Paginated response from `GET /chat/conversations` (`ChatConversationPage`).
class ChatConversationPage {
  const ChatConversationPage({required this.items, this.nextOffset});

  final List<ChatConversationSummary> items;
  final int? nextOffset;

  factory ChatConversationPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const <dynamic>[];
    return ChatConversationPage(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(ChatConversationSummary.fromJson)
          .toList(growable: false),
      nextOffset: (json['next_offset'] as num?)?.toInt(),
    );
  }
}

/// Single message inside a server-persisted coach conversation (`ChatMessageOut`).
class ChatMessageOut {
  const ChatMessageOut({
    required this.id,
    required this.role,
    required this.content,
    this.isMock,
    required this.createdAt,
  });

  final int id;
  final String role;
  final String content;
  final bool? isMock;
  final DateTime createdAt;

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  ChatTurn toChatTurn() => ChatTurn(role: role, content: content);

  factory ChatMessageOut.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse((json['created_at'] as String?) ?? '');
    return ChatMessageOut(
      id: (json['id'] as num).toInt(),
      role: (json['role'] as String?) == 'assistant' ? 'assistant' : 'user',
      content: (json['content'] as String?) ?? '',
      isMock: json['is_mock'] as bool?,
      createdAt: (created ?? DateTime.now()).toUtc(),
    );
  }
}

/// Detailed conversation payload from `GET /chat/conversations/{id}` (`ChatConversationDetail`).
class ChatConversationDetail {
  const ChatConversationDetail({
    required this.conversation,
    required this.messages,
    this.nextBeforeId,
  });

  final ChatConversationSummary conversation;
  final List<ChatMessageOut> messages;
  final int? nextBeforeId;

  factory ChatConversationDetail.fromJson(Map<String, dynamic> json) {
    final rawMessages =
        json['messages'] as List<dynamic>? ?? const <dynamic>[];
    return ChatConversationDetail(
      conversation: ChatConversationSummary.fromJson(json),
      messages: rawMessages
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageOut.fromJson)
          .toList(growable: false),
      nextBeforeId: (json['next_before_id'] as num?)?.toInt(),
    );
  }
}

/// Rules-based daily recommendation kinds from `GET /advice/daily`.
enum DailyRecommendationKind {
  getStarted('get_started'),
  logWorkout('log_workout'),
  logMeal('log_meal'),
  reviewDay('review_day');

  const DailyRecommendationKind(this.apiValue);
  final String apiValue;

  static DailyRecommendationKind fromApi(String? value) {
    return DailyRecommendationKind.values.firstWhere(
      (kind) => kind.apiValue == value,
      orElse: () => DailyRecommendationKind.getStarted,
    );
  }
}

/// Daily rules-based home recommendation returned by `GET /advice/daily` (`DailyRecommendationOut`).
class DailyRecommendation {
  const DailyRecommendation({
    required this.date,
    required this.timezone,
    required this.source,
    required this.kind,
    required this.title,
    required this.recommendation,
  });

  final String date;
  final String timezone;
  final String source;
  final DailyRecommendationKind kind;
  final String title;
  final String recommendation;

  factory DailyRecommendation.fromJson(Map<String, dynamic> json) {
    return DailyRecommendation(
      date: (json['date'] as String?) ?? '',
      timezone: (json['timezone'] as String?) ?? 'UTC',
      source: (json['source'] as String?) ?? 'rules',
      kind: DailyRecommendationKind.fromApi(json['kind'] as String?),
      title: (json['title'] as String?) ?? '',
      recommendation: (json['recommendation'] as String?) ?? '',
    );
  }
}

/// Single persisted message inside a local [ChatSession].
class ChatSessionMessage {
  const ChatSessionMessage({
    required this.role,
    required this.content,
    this.isMock = false,
  });

  final String role;
  final String content;
  final bool isMock;

  ChatTurn toChatTurn() => ChatTurn(role: role, content: content);

  factory ChatSessionMessage.fromJson(Map<String, dynamic> json) {
    return ChatSessionMessage(
      role: (json['role'] as String?) == 'assistant' ? 'assistant' : 'user',
      content: (json['content'] as String?) ?? '',
      isMock: (json['is_mock'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'role': role,
      'content': content,
      'is_mock': isMock,
    };
  }
}

/// Locally persisted multi-turn AI coach conversation session.
class ChatSession {
  const ChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.turns,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<ChatSessionMessage> turns;

  /// Generates a concise session title from the first user message.
  static String titleFromFirstMessage(
    String rawMessage, {
    String fallback = 'Coach Conversation',
  }) {
    final collapsed = rawMessage.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.isEmpty) {
      return fallback;
    }
    const maxLen = 40;
    if (collapsed.length <= maxLen) {
      return collapsed;
    }
    return '${collapsed.substring(0, maxLen - 1).trimRight()}…';
  }

  ChatSession copyWith({
    String? id,
    String? title,
    DateTime? updatedAt,
    List<ChatSessionMessage>? turns,
  }) {
    return ChatSession(
      id: id ?? this.id,
      title: title ?? this.title,
      updatedAt: updatedAt ?? this.updatedAt,
      turns: turns ?? this.turns,
    );
  }

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    final rawTurns = json['turns'] as List<dynamic>? ?? const <dynamic>[];
    final parsedUpdated = DateTime.tryParse(
      (json['updated_at'] as String?) ?? '',
    );
    return ChatSession(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      updatedAt: (parsedUpdated ?? DateTime.now()).toUtc(),
      turns: rawTurns
          .whereType<Map<String, dynamic>>()
          .map(ChatSessionMessage.fromJson)
          .where((m) => m.content.trim().isNotEmpty)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'turns': turns.map((t) => t.toJson()).toList(growable: false),
    };
  }
}
