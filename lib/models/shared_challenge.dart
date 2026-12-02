class ApiPage<T> {
  const ApiPage({
    required this.content,
    required this.page,
    required this.totalPages,
  });

  final List<T> content;
  final int page;
  final int totalPages;

  factory ApiPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) => ApiPage(
    content: (json['content'] as List)
        .map((item) => parse(item as Map<String, dynamic>))
        .toList(),
    page: json['page'] as int,
    totalPages: json['totalPages'] as int,
  );
}

class SharedChallenge {
  const SharedChallenge({
    required this.id,
    required this.name,
    required this.description,
    required this.audience,
    required this.groupId,
    required this.metric,
    required this.target,
    required this.startDate,
    required this.endDate,
    required this.timeZone,
    required this.badgeTemplateId,
  });

  final String id;
  final String name;
  final String description;
  final String audience;
  final String? groupId;
  final String metric;
  final double target;
  final String startDate;
  final String endDate;
  final String timeZone;
  final String badgeTemplateId;

  factory SharedChallenge.fromJson(Map<String, dynamic> json) =>
      SharedChallenge(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        audience: json['audience'] as String,
        groupId: json['groupId'] as String?,
        metric: json['metric'] as String,
        target: (json['target'] as num).toDouble(),
        startDate: json['startDate'] as String,
        endDate: json['endDate'] as String,
        timeZone: json['timeZone'] as String,
        badgeTemplateId: json['badgeTemplateId'] as String,
      );
}

class BadgeTemplate {
  const BadgeTemplate({
    required this.id,
    required this.name,
    required this.description,
  });
  final String id;
  final String name;
  final String description;

  factory BadgeTemplate.fromJson(Map<String, dynamic> json) => BadgeTemplate(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
  );
}

class ChallengeDetails {
  const ChallengeDetails({
    required this.challenge,
    this.current,
    this.achievedAt,
  });

  final SharedChallenge challenge;
  final double? current;
  final DateTime? achievedAt;

  factory ChallengeDetails.fromJson(Map<String, dynamic> json) {
    final participation = json['participation'] as Map<String, dynamic>?;
    final progress = participation?['progress'] as Map<String, dynamic>?;
    final achieved = progress?['achievedAt'] as String?;
    return ChallengeDetails(
      challenge: SharedChallenge.fromJson(
        json['challenge'] as Map<String, dynamic>,
      ),
      current: (progress?['current'] as num?)?.toDouble(),
      achievedAt: achieved == null ? null : DateTime.parse(achieved),
    );
  }
}

class ChallengeBadge {
  const ChallengeBadge({
    required this.id,
    required this.name,
    required this.description,
    required this.achievedAt,
  });

  final String id;
  final String name;
  final String description;
  final DateTime achievedAt;

  factory ChallengeBadge.fromJson(Map<String, dynamic> json) {
    final badge = json['badge'] as Map<String, dynamic>;
    return ChallengeBadge(
      id: badge['id'] as String,
      name: badge['name'] as String,
      description: badge['description'] as String,
      achievedAt: DateTime.parse(json['achievedAt'] as String),
    );
  }
}
