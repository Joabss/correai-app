import 'models.dart';

enum CoachRole { user, assistant }

class CoachMessage {
  const CoachMessage(this.role, this.content);

  /// Limit accepted by `POST /coach/ask` for each history message.
  static const maxContentLength = 2000;

  final CoachRole role;
  final String content;

  Map<String, String> toJson() => {
    'role': role.name.toUpperCase(),
    'content': content.length > maxContentLength
        ? content.substring(0, maxContentLength)
        : content,
  };
}

class GoalSuggestion {
  GoalSuggestion({
    required this.type,
    required this.period,
    required this.target,
    this.targetPace,
  });

  final GoalType type;
  final GoalPeriod period;

  /// For [GoalType.avgPace], seconds per km.
  final double target;
  final String? targetPace;

  factory GoalSuggestion.fromJson(Map<String, dynamic> j) => GoalSuggestion(
    type: GoalTypeX.parse(j['type'] as String),
    period: GoalPeriodX.parse(j['period'] as String),
    target: (j['target'] as num).toDouble(),
    targetPace: j['targetPace'] as String?,
  );
}

class CoachReply {
  CoachReply({required this.answer, this.suggestedGoal});

  final String answer;
  final GoalSuggestion? suggestedGoal;

  factory CoachReply.fromJson(Map<String, dynamic> j) => CoachReply(
    answer: j['answer'] as String,
    suggestedGoal: j['suggestedGoal'] == null
        ? null
        : GoalSuggestion.fromJson(j['suggestedGoal'] as Map<String, dynamic>),
  );
}
