/// Request payload for `POST /intelligence/training/{exercise_id}` (`ProgressionRequest`).
class ProgressionRequest {
  const ProgressionRequest({
    required this.weightKg,
    required this.incrementKg,
    required this.targetMin,
    required this.targetMax,
    required this.workingSets,
    this.allLoggedSetsAreWorkingSets = false,
    this.techniqueOkInBothSessions = false,
    this.rirAtLeastTwoInBothSessions = false,
    this.pain = false,
  });

  final double weightKg;
  final double incrementKg;
  final int targetMin;
  final int targetMax;
  final int workingSets;
  final bool allLoggedSetsAreWorkingSets;
  final bool techniqueOkInBothSessions;
  final bool rirAtLeastTwoInBothSessions;
  final bool pain;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'weight_kg': weightKg,
      'increment_kg': incrementKg,
      'target_min': targetMin,
      'target_max': targetMax,
      'working_sets': workingSets,
      'all_logged_sets_are_working_sets': allLoggedSetsAreWorkingSets,
      'technique_ok_in_both_sessions': techniqueOkInBothSessions,
      'rir_at_least_two_in_both_sessions': rirAtLeastTwoInBothSessions,
      'pain': pain,
    };
  }
}

/// Request payload for `POST /intelligence/training/{exercise_id}/recorded`
/// (`RecordedProgressionRequest`).
class RecordedProgressionRequest {
  const RecordedProgressionRequest({
    required this.weightKg,
    required this.incrementKg,
    required this.targetMin,
    required this.targetMax,
    required this.workingSets,
  });

  final double weightKg;
  final double incrementKg;
  final int targetMin;
  final int targetMax;
  final int workingSets;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'weight_kg': weightKg,
      'increment_kg': incrementKg,
      'target_min': targetMin,
      'target_max': targetMax,
      'working_sets': workingSets,
    };
  }
}

/// Response returned by ATES training progression endpoints (`ProgressionResponse`).
class ProgressionResponse {
  const ProgressionResponse({
    required this.decision,
    required this.triggeredRules,
    required this.reason,
    required this.currentWeightKg,
    this.recommendedWeightKg,
    required this.requiresUserApproval,
    required this.source,
    required this.ruleVersion,
  });

  final String decision;
  final List<String> triggeredRules;
  final String reason;
  final double currentWeightKg;
  final double? recommendedWeightKg;
  final bool requiresUserApproval;
  final String source;
  final String ruleVersion;

  factory ProgressionResponse.fromJson(Map<String, dynamic> json) {
    final rawRules =
        (json['triggered_rules'] as List<dynamic>? ?? const <dynamic>[]);
    return ProgressionResponse(
      decision: json['decision'] as String,
      triggeredRules: rawRules.map((e) => e.toString()).toList(growable: false),
      reason: json['reason'] as String,
      currentWeightKg: (json['current_weight_kg'] as num).toDouble(),
      recommendedWeightKg: (json['recommended_weight_kg'] as num?)?.toDouble(),
      requiresUserApproval: json['requires_user_approval'] as bool,
      source: json['source'] as String,
      ruleVersion: json['rule_version'] as String,
    );
  }
}

/// Immutable ATES decision with the user's optional feedback.
class RecommendationRecord {
  const RecommendationRecord({
    required this.id,
    required this.createdAt,
    required this.recommendation,
    this.feedback,
  });

  final int id;
  final DateTime createdAt;
  final ProgressionResponse recommendation;
  final RecommendationFeedback? feedback;

  factory RecommendationRecord.fromJson(Map<String, dynamic> json) {
    return RecommendationRecord(
      id: (json['id'] as num).toInt(),
      createdAt: DateTime.parse(json['created_at'] as String),
      recommendation: ProgressionResponse.fromJson(
        json['recommendation'] as Map<String, dynamic>,
      ),
      feedback: switch (json['feedback']) {
        'accepted' => RecommendationFeedback.accepted,
        'rejected' => RecommendationFeedback.rejected,
        _ => null,
      },
    );
  }
}

enum RecommendationFeedback { accepted, rejected }
