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
  const ChatReply({required this.reply, required this.isMock});

  final String reply;
  final bool isMock;

  factory ChatReply.fromJson(Map<String, dynamic> json) {
    return ChatReply(
      reply: (json['reply'] as String?) ?? '',
      isMock: (json['is_mock'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'reply': reply, 'is_mock': isMock};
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
