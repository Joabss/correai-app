import 'dart:typed_data';

import '../models/models.dart';
import '../models/coach.dart';
import '../models/community.dart';
import '../models/shared_challenge.dart';
import 'api_client.dart';

class CorreAiRepository {
  CorreAiRepository(this._api);

  final ApiClient _api;

  Future<UserProfile> profile() async =>
      UserProfile.fromJson(await _api.get('/users/me') as Map<String, dynamic>);

  Future<void> updateProfile({
    required String name,
    String? email,
    String? currentPassword,
  }) async {
    await _api.put('/users/me', {
      'name': name,
      'email': ?email,
      'currentPassword': ?currentPassword,
    });
  }

  Future<void> convertAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    await _api.post('/users/me/account', {
      'name': name,
      'email': email,
      'password': password,
    });
  }

  Future<Uint8List?> profilePhoto() => _api.getBytes('/users/me/photo');

  Future<void> saveProfilePhoto(Uint8List bytes, String contentType) =>
      _api.putFile(
        '/users/me/photo',
        bytes,
        filename: contentType == 'image/png' ? 'photo.png' : 'photo.jpg',
        contentType: contentType,
      );

  Future<Uint8List?> activityRoute(String id) async {
    final path = '/activities/${Uri.encodeComponent(id)}';
    final route = await _api.getBytes('$path/route');
    if (route == null) await _api.get(path);
    return route;
  }

  Future<void> saveActivityPhoto(
    String id,
    Uint8List bytes,
    String contentType, {
    String? photoId,
  }) => _api.putFile(
    photoId == null
        ? '/activities/${Uri.encodeComponent(id)}/photo'
        : '/activities/${Uri.encodeComponent(id)}/photos/${Uri.encodeComponent(photoId)}',
    bytes,
    filename: contentType == 'image/png' ? 'photo.png' : 'photo.jpg',
    contentType: contentType,
  );

  Future<List<String>> activityPhotos(String id) async =>
      (await _api.get('/activities/${Uri.encodeComponent(id)}/photos') as List)
          .map((item) => item as String)
          .toList();

  Future<Uint8List> activityPhoto(String id, String photoId) async {
    final bytes = await _api.getBytes(
      '/activities/${Uri.encodeComponent(id)}/photos/${Uri.encodeComponent(photoId)}',
    );
    if (bytes == null) throw ApiException('A foto não está mais disponível.');
    return bytes;
  }

  Future<void> deleteActivityPhoto(String id, String photoId) => _api.delete(
    '/activities/${Uri.encodeComponent(id)}/photos/${Uri.encodeComponent(photoId)}',
  );

  Future<void> saveActivityRoute(String id, Uint8List bytes) => _api.putFile(
    '/activities/${Uri.encodeComponent(id)}/route',
    bytes,
    filename: 'route.gpx',
    contentType: 'application/gpx+xml',
  );

  Future<StatsSummary> summary() async => StatsSummary.fromJson(
    await _api.get('/stats/summary') as Map<String, dynamic>,
  );

  Future<List<WeekEvolution>> evolution({int weeks = 8}) async {
    final json = await _api.get(
      '/stats/evolution',
      query: {'weeks': '$weeks'},
    ) as Map<String, dynamic>;
    return (json['items'] as List)
        .map((e) => WeekEvolution.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ActivityPage> activities({int page = 0, int size = 20}) async =>
      ActivityPage.fromJson(
        await _api.get('/activities', query: {'page': '$page', 'size': '$size'})
            as Map<String, dynamic>,
      );

  Future<String> createActivity({
    required ActivityType type,
    required double distanceKm,
    required int durationSeconds,
    DateTime? startedAt,
    String? trainingType,
    String? perceivedEffort,
    String? notes,
  }) async {
    final result = await _api.post('/activities', {
      'type': type.api,
      'distanceKm': distanceKm,
      'durationSeconds': durationSeconds,
      if (startedAt != null) 'startedAt': _formatWithOffset(startedAt),
      'trainingType': ?trainingType,
      'perceivedEffort': ?perceivedEffort,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    }) as Map<String, dynamic>;
    return result['id'] as String;
  }

  Future<void> deleteActivity(String id) => _api.delete('/activities/$id');

  Future<Activity> activity(String id) async => Activity.fromJson(
    await _api.get('/activities/${Uri.encodeComponent(id)}')
        as Map<String, dynamic>,
  );

  Future<void> updateActivity({
    required String id,
    required ActivityType type,
    required double distanceKm,
    required int durationSeconds,
    String? trainingType,
    String? perceivedEffort,
    String? notes,
  }) async {
    await _api.put('/activities/${Uri.encodeComponent(id)}', {
      'type': type.api,
      'distanceKm': distanceKm,
      'durationSeconds': durationSeconds,
      'trainingType': trainingType,
      'perceivedEffort': perceivedEffort,
      'notes': notes,
    });
  }

  String _formatWithOffset(DateTime value) {
    if (value.isUtc) return value.toIso8601String();
    final offset = value.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hours = offset.inHours.abs().toString().padLeft(2, '0');
    final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '${value.toIso8601String()}$sign$hours:$minutes';
  }

  Future<List<Goal>> goals() async => (await _api.get('/goals') as List)
      .map((e) => Goal.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<void> createGoal(GoalType type, GoalPeriod period, double target) =>
      _api.post('/goals', {
        'type': type.api,
        'period': period.api,
        'target': target,
      });

  Future<void> deleteGoal(String id) => _api.delete('/goals/$id');

  /// Limits of `POST /coach/ask`.
  static const coachQuestionMaxLength = 500;
  static const coachHistoryMaxMessages = 10;

  /// The API keeps no conversation state, so the last messages go in [history]
  /// (oldest first). The server waits up to 90s for the model.
  Future<CoachReply> askCoach(
    String question,
    List<CoachMessage> history,
  ) async {
    final recent = history.length > coachHistoryMaxMessages
        ? history.sublist(history.length - coachHistoryMaxMessages)
        : history;
    try {
      return CoachReply.fromJson(
        await _api.post('/coach/ask', {
          'question': question,
          'history': [for (final m in recent) m.toJson()],
        }, timeout: const Duration(seconds: 100)) as Map<String, dynamic>,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 503) {
        throw ApiException(
          'O coach está indisponível no momento. Tente novamente em instantes.',
          statusCode: 503,
        );
      }
      rethrow;
    }
  }

  Future<List<Goal>> badges() async => (await _api.get('/goals/badges') as List)
      .map((e) => Goal.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<ApiPage<SharedChallenge>> sharedChallenges({int page = 0}) async =>
      ApiPage.fromJson(
        await _api.get('/challenges', query: {'page': '$page', 'size': '20'})
            as Map<String, dynamic>,
        SharedChallenge.fromJson,
      );

  Future<ApiPage<SharedChallenge>> challengeDrafts({int page = 0}) async =>
      ApiPage.fromJson(
        await _api.get(
          '/challenge-drafts',
          query: {'page': '$page', 'size': '20'},
        ) as Map<String, dynamic>,
        SharedChallenge.fromJson,
      );

  Future<SharedChallenge> challengeDraft(String id) async =>
      SharedChallenge.fromJson(
        await _api.get('/challenge-drafts/${Uri.encodeComponent(id)}')
            as Map<String, dynamic>,
      );

  Future<ApiPage<BadgeTemplate>> badgeTemplates({int page = 0}) async =>
      ApiPage.fromJson(
        await _api.get(
          '/badge-templates',
          query: {'page': '$page', 'size': '20'},
        ) as Map<String, dynamic>,
        BadgeTemplate.fromJson,
      );

  Future<void> createBadgeTemplate({
    required String name,
    required String description,
    required String icon,
    required String color,
  }) async {
    await _api.post('/badge-templates', {
      'name': name,
      'description': description,
      'icon': icon,
      'color': color,
    });
  }

  Future<bool> isAdmin() async =>
      (await _api.get('/admin/role') as Map<String, dynamic>)['role'] ==
      'ADMIN';

  Future<String> currentUserId() async =>
      (await _api.get('/users/me') as Map<String, dynamic>)['id'] as String;

  Future<ApiPage<CommunityGroup>> searchGroups(
    String name, {
    int page = 0,
  }) async => ApiPage.fromJson(
    await _api.get(
      '/groups',
      query: {'name': name, 'page': '$page', 'size': '20'},
    ) as Map<String, dynamic>,
    CommunityGroup.fromJson,
  );

  Future<void> createGroup(String name) async =>
      _api.post('/groups', {'name': name});

  Future<void> joinGroup(String id) async =>
      _api.put('/groups/${Uri.encodeComponent(id)}/membership', {});

  Future<void> leaveGroup(String id) =>
      _api.delete('/groups/${Uri.encodeComponent(id)}/membership');

  Future<ApiPage<Friendship>> friendships({int page = 0}) async =>
      ApiPage.fromJson(
        await _api.get('/friendships', query: {'page': '$page', 'size': '20'})
            as Map<String, dynamic>,
        Friendship.fromJson,
      );

  Future<ApiPage<String>> blockedUsers({int page = 0}) async {
    final json = await _api.get(
      '/friendships/blocks',
      query: {'page': '$page', 'size': '20'},
    ) as Map<String, dynamic>;
    return ApiPage(
      content: (json['content'] as List).cast<String>(),
      page: json['page'] as int,
      totalPages: json['totalPages'] as int,
    );
  }

  Future<void> requestFriendship(String id) async =>
      _api.put('/friendships/${Uri.encodeComponent(id)}/request', {});

  Future<void> acceptFriendship(String id) async =>
      _api.put('/friendships/${Uri.encodeComponent(id)}/accept', {});

  Future<void> removeFriendship(String id) =>
      _api.delete('/friendships/${Uri.encodeComponent(id)}');

  Future<void> blockUser(String id) async =>
      _api.put('/friendships/${Uri.encodeComponent(id)}/block', {});

  Future<void> unblockUser(String id) =>
      _api.delete('/friendships/${Uri.encodeComponent(id)}/block');

  Future<void> saveChallengeDraft(
    Map<String, Object?> data, {
    String? id,
  }) async {
    if (id == null) {
      await _api.post('/challenge-drafts', data);
    } else {
      await _api.put('/challenge-drafts/${Uri.encodeComponent(id)}', data);
    }
  }

  Future<void> publishChallenge(String id) async {
    await _api.post('/challenge-drafts/${Uri.encodeComponent(id)}/publish', {});
  }

  Future<ChallengeDetails> sharedChallenge(String id) async =>
      ChallengeDetails.fromJson(
        await _api.get('/challenges/${Uri.encodeComponent(id)}')
            as Map<String, dynamic>,
      );

  Future<ChallengeDetails> joinSharedChallenge(String id) async =>
      ChallengeDetails.fromJson(
        await _api.put(
          '/challenges/${Uri.encodeComponent(id)}/participation',
          {},
        ) as Map<String, dynamic>,
      );

  Future<ApiPage<ChallengeBadge>> challengeBadges({int page = 0}) async =>
      ApiPage.fromJson(
        await _api.get(
          '/challenge-badges/me',
          query: {'page': '$page', 'size': '20'},
        ) as Map<String, dynamic>,
        ChallengeBadge.fromJson,
      );

  Future<Uint8List> challengeBadgeImage(String id) async {
    final bytes = await _api.getBytes(
      '/badge-templates/${Uri.encodeComponent(id)}/image',
    );
    if (bytes == null) {
      throw ApiException('A imagem da badge não está disponível.');
    }
    return bytes;
  }

  Future<List<PersonalRecord>> personalRecords() async =>
      (await _api.get('/stats/records') as List)
          .map((e) => PersonalRecord.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<List<Achievement>> achievements() async =>
      (await _api.get('/achievements/me') as List)
          .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
          .toList();
}
