class UserProfile {
  const UserProfile({this.name, this.email, required this.anonymous});

  final String? name;
  final String? email;
  final bool anonymous;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    name: json['name'] as String?,
    email: json['email'] as String?,
    anonymous: json['anonymous'] as bool,
  );
}

enum ActivityType { run, walk }

extension ActivityTypeX on ActivityType {
  String get api => name.toUpperCase();
  String get label => this == ActivityType.run ? 'Corrida' : 'Caminhada';

  static ActivityType parse(String v) =>
      v == 'WALK' ? ActivityType.walk : ActivityType.run;
}

const trainingTypes = {
  'EASY': 'Leve',
  'TEMPO': 'Ritmo',
  'INTERVAL': 'Intervalado',
  'LONG': 'Longo',
};

const efforts = {'EASY': 'Fácil', 'OK': 'Ok', 'HARD': 'Difícil'};

class Activity {
  Activity({
    required this.id,
    required this.type,
    required this.date,
    this.startTime,
    required this.distanceKm,
    required this.durationSeconds,
    required this.avgPace,
    this.trainingType,
    this.perceivedEffort,
    this.notes,
  });

  final String id;
  final ActivityType type;
  final DateTime date;
  final String? startTime;
  final double distanceKm;
  final int durationSeconds;
  final String avgPace;
  final String? trainingType;
  final String? perceivedEffort;
  final String? notes;

  factory Activity.fromJson(Map<String, dynamic> j) {
    final startedAtValue = j['startedAt'] as String?;
    final localStartedAt = startedAtValue == null
        ? null
        : DateTime.parse(startedAtValue).toLocal();
    final localTime = localStartedAt == null
        ? null
        : '${localStartedAt.hour.toString().padLeft(2, '0')}:'
              '${localStartedAt.minute.toString().padLeft(2, '0')}:'
              '${localStartedAt.second.toString().padLeft(2, '0')}';
    return Activity(
      id: j['id'] as String,
      type: ActivityTypeX.parse(j['type'] as String),
      date: localStartedAt ?? DateTime.parse(j['date'] as String),
      startTime: localTime ?? j['startTime'] as String?,
      distanceKm: (j['distanceKm'] as num).toDouble(),
      durationSeconds: j['durationSeconds'] as int,
      avgPace: j['avgPace'] as String? ?? '--:--',
      trainingType: j['trainingType'] as String?,
      perceivedEffort: j['perceivedEffort'] as String?,
      notes: j['notes'] as String?,
    );
  }
}

class ActivityPage {
  ActivityPage(this.content, this.page, this.totalPages);

  final List<Activity> content;
  final int page;
  final int totalPages;

  bool get hasMore => page + 1 < totalPages;

  factory ActivityPage.fromJson(Map<String, dynamic> j) => ActivityPage(
    (j['content'] as List)
        .map((e) => Activity.fromJson(e as Map<String, dynamic>))
        .toList(),
    j['page'] as int,
    j['totalPages'] as int,
  );
}

class StatsSummary {
  StatsSummary({
    required this.kmWeek,
    required this.kmMonth,
    required this.activitiesWeek,
    required this.streak,
    required this.longestDistance,
  });

  final double kmWeek;
  final double kmMonth;
  final int activitiesWeek;
  final int streak;
  final double longestDistance;

  factory StatsSummary.fromJson(Map<String, dynamic> j) => StatsSummary(
    kmWeek: (j['kmWeek'] as num).toDouble(),
    kmMonth: (j['kmMonth'] as num).toDouble(),
    activitiesWeek: j['activitiesWeek'] as int,
    streak: j['streak'] as int,
    longestDistance: (j['longestDistance'] as num).toDouble(),
  );
}

class WeekEvolution {
  WeekEvolution(this.weekStart, this.km, this.activities, this.avgPace);

  final DateTime weekStart;
  final double km;
  final int activities;
  final String? avgPace;

  factory WeekEvolution.fromJson(Map<String, dynamic> j) => WeekEvolution(
    DateTime.parse(j['weekStart'] as String),
    (j['km'] as num).toDouble(),
    j['activities'] as int,
    j['avgPace'] as String?,
  );
}

enum GoalType { distanceKm, activities, avgPace }

extension GoalTypeX on GoalType {
  String get api => switch (this) {
    GoalType.distanceKm => 'DISTANCE_KM',
    GoalType.activities => 'ACTIVITIES',
    GoalType.avgPace => 'AVG_PACE',
  };
  String get label => switch (this) {
    GoalType.distanceKm => 'Distância (km)',
    GoalType.activities => 'Atividades',
    GoalType.avgPace => 'Pace médio',
  };

  static GoalType parse(String v) => switch (v) {
    'ACTIVITIES' => GoalType.activities,
    'AVG_PACE' => GoalType.avgPace,
    _ => GoalType.distanceKm,
  };
}

enum GoalPeriod { weekly, monthly }

extension GoalPeriodX on GoalPeriod {
  String get api => name.toUpperCase();
  String get label => this == GoalPeriod.weekly ? 'Semanal' : 'Mensal';

  static GoalPeriod parse(String v) =>
      v == 'MONTHLY' ? GoalPeriod.monthly : GoalPeriod.weekly;
}

class Goal {
  Goal({
    required this.id,
    required this.type,
    required this.period,
    required this.target,
    this.targetPace,
    this.current,
    this.currentPace,
    this.percentage,
    required this.achieved,
    this.achievedAt,
  });

  final String id;
  final GoalType type;
  final GoalPeriod period;
  final double target;
  final String? targetPace;
  final double? current;
  final String? currentPace;
  final double? percentage;
  final bool achieved;
  final DateTime? achievedAt;
  bool get hasBadge => achievedAt != null;

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
    id: j['id'] as String,
    type: GoalTypeX.parse(j['type'] as String),
    period: GoalPeriodX.parse(j['period'] as String),
    target: (j['target'] as num).toDouble(),
    targetPace: j['targetPace'] as String?,
    current: (j['current'] as num?)?.toDouble(),
    currentPace: j['currentPace'] as String?,
    percentage: (j['percentage'] as num?)?.toDouble(),
    achieved: j['achieved'] as bool,
    achievedAt: j['achievedAt'] == null
        ? null
        : DateTime.parse(j['achievedAt'] as String).toLocal(),
  );
}

class PersonalRecord {
  const PersonalRecord({required this.distanceKm, required this.efforts});

  final double distanceKm;
  final List<PersonalEffort> efforts;

  String get label => switch (distanceKm) {
    21.0975 => 'Meia maratona',
    42.195 => 'Maratona',
    _ => '${distanceKm.toInt()} km',
  };

  factory PersonalRecord.fromJson(Map<String, dynamic> json) => PersonalRecord(
    distanceKm: (json['distanceKm'] as num).toDouble(),
    efforts: (json['efforts'] as List)
        .map((e) => PersonalEffort.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class PersonalEffort {
  const PersonalEffort({
    required this.activityId,
    required this.durationSeconds,
  });

  final String activityId;
  final double durationSeconds;

  factory PersonalEffort.fromJson(Map<String, dynamic> json) => PersonalEffort(
    activityId: json['activityId'] as String,
    durationSeconds: (json['durationSeconds'] as num).toDouble(),
  );
}

class Achievement {
  const Achievement({
    required this.code,
    required this.name,
    required this.description,
    required this.unlocked,
    this.unlockedAt,
  });

  final String code;
  final String name;
  final String description;
  final bool unlocked;
  final DateTime? unlockedAt;

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
    code: json['code'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    unlocked: json['unlocked'] as bool,
    unlockedAt: json['unlockedAt'] == null
        ? null
        : DateTime.parse(json['unlockedAt'] as String).toLocal(),
  );
}
