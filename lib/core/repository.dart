import 'dart:typed_data';

import '../models/models.dart';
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

  Future<List<Goal>> badges() async => (await _api.get('/goals/badges') as List)
      .map((e) => Goal.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<Uint8List> badgeImage(String id) async {
    final bytes = await _api.getBytes(
      '/goals/${Uri.encodeComponent(id)}/badge',
    );
    if (bytes == null) throw ApiException('A medalha não está disponível.');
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
