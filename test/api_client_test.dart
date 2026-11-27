import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemorySessionStore implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> delete() async => value = null;
}

class FailingSessionStore implements SessionStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async =>
      throw Exception('storage unavailable');
  @override
  Future<void> delete() async => throw Exception('storage unavailable');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('login saves tokens and authenticates subsequent requests', () async {
    final store = MemorySessionStore();
    final client = MockClient((request) async {
      if (request.url.path == '/auth/login') {
        expect(jsonDecode(request.body), {
          'email': 'test@example.test',
          'password': 'password',
        });
        return http.Response(
          jsonEncode({'accessToken': 'access', 'refreshToken': 'refresh'}),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer access');
      return http.Response('{}', 200);
    });
    final api = ApiClient(client: client, sessionStore: store);
    await api.init();
    expect(api.hasSession, isFalse);
    await api.login('test@example.test', 'password');
    expect(api.hasSession, isTrue);
    expect(jsonDecode(store.value!)['refreshToken'], 'refresh');
    await api.get('/users/me');
  });

  test(
    'migrates existing anonymous token without creating another user',
    () async {
      SharedPreferences.setMockInitialValues({'access_token': 'legacy'});
      final store = MemorySessionStore();
      final api = ApiClient(
        client: MockClient((_) async => throw StateError('Unexpected request')),
        sessionStore: store,
      );
      await api.init();
      expect(api.hasSession, isTrue);
      expect(jsonDecode(store.value!)['accessToken'], 'legacy');
      expect(
        (await SharedPreferences.getInstance()).getString('access_token'),
        isNull,
      );
    },
  );

  test('refreshes once for concurrent expired requests', () async {
    final store = MemorySessionStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    var refreshes = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/auth/refresh') {
        refreshes++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return http.Response(
          jsonEncode({'accessToken': 'new', 'refreshToken': 'rotated'}),
          200,
        );
      }
      return request.headers['authorization'] == 'Bearer new'
          ? http.Response('{}', 200)
          : http.Response('', 401);
    });

    final api = ApiClient(client: client, sessionStore: store);
    await api.init();
    await Future.wait([api.get('/one'), api.get('/two')]);
    expect(refreshes, 1);
    expect(jsonDecode(store.value!)['refreshToken'], 'rotated');
  });

  test('does not remove old token if secure migration fails', () async {
    SharedPreferences.setMockInitialValues({'access_token': 'legacy'});
    final api = ApiClient(sessionStore: FailingSessionStore());
    await expectLater(api.init(), throwsException);
    expect(
      (await SharedPreferences.getInstance()).getString('access_token'),
      'legacy',
    );
  });

  test('failed login does not replace existing session', () async {
    final store = MemorySessionStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    final api = ApiClient(
      sessionStore: store,
      client: MockClient((_) async => http.Response('', 401)),
    );
    await api.init();
    await expectLater(
      api.login('test@example.test', 'bad'),
      throwsA(isA<ApiException>()),
    );
    expect(jsonDecode(store.value!)['accessToken'], 'old');
  });

  test(
    'registration does not send or replace an old session on failure',
    () async {
      final store = MemorySessionStore()
        ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
      final api = ApiClient(
        sessionStore: store,
        client: MockClient((request) async {
          expect(request.url.path, '/users');
          expect(request.headers['authorization'], isNull);
          return http.Response('', 409);
        }),
      );
      await api.init();
      await expectLater(
        api.register('Teste', 'test@example.test', 'password123'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );
      expect(jsonDecode(store.value!)['accessToken'], 'old');
    },
  );

  test(
    'registration reports a malformed success response as recoverable',
    () async {
      final api = ApiClient(
        client: MockClient((_) async => http.Response('{', 201)),
      );
      await expectLater(
        api.register('Teste', 'test@example.test', 'password123'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('tente entrar'),
          ),
        ),
      );
      expect(api.hasSession, isFalse);
    },
  );

  test('logout removes the session and prevents restoration', () async {
    final store = MemorySessionStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    final api = ApiClient(sessionStore: store);
    await api.init();
    await api.logout();
    expect(api.hasSession, isFalse);
    expect(store.value, isNull);
    final restarted = ApiClient(sessionStore: store);
    await restarted.init();
    expect(restarted.hasSession, isFalse);
  });

  test('failed logout keeps the current session', () async {
    final store = _DeleteFailingStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    final api = ApiClient(sessionStore: store);
    await api.init();
    await expectLater(api.logout(), throwsException);
    expect(api.hasSession, isTrue);
    expect(store.value, isNotNull);
  });

  test('logout waits for an ongoing refresh before deleting tokens', () async {
    final started = Completer<void>();
    final finish = Completer<void>();
    final store = MemorySessionStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    final client = MockClient((request) async {
      if (request.url.path == '/auth/refresh') {
        started.complete();
        await finish.future;
        return http.Response(
          jsonEncode({'accessToken': 'new', 'refreshToken': 'rotated'}),
          200,
        );
      }
      return http.Response('', 401);
    });
    final api = ApiClient(client: client, sessionStore: store);
    await api.init();
    final request = api.get('/users/me');
    final requestResult = expectLater(request, throwsA(isA<ApiException>()));
    await started.future;
    final logout = api.logout();
    finish.complete();
    await logout;
    await requestResult;
    expect(api.hasSession, isFalse);
    expect(store.value, isNull);
  });

  test('old requests cannot refresh or retry using a new session', () async {
    final started = Completer<void>();
    final finish = Completer<void>();
    final store = MemorySessionStore()
      ..value = jsonEncode({'accessToken': 'old', 'refreshToken': 'refresh'});
    var requests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/auth/login') {
        return http.Response(
          jsonEncode({'accessToken': 'new', 'refreshToken': 'new-refresh'}),
          200,
        );
      }
      requests++;
      started.complete();
      await finish.future;
      return http.Response('', 401);
    });
    final api = ApiClient(client: client, sessionStore: store);
    await api.init();
    final requestResult = expectLater(
      api.get('/users/me'),
      throwsA(isA<ApiException>()),
    );
    await started.future;
    await api.logout();
    await api.login('test@example.test', 'password');
    finish.complete();
    await requestResult;
    expect(requests, 1);
    expect(jsonDecode(store.value!)['accessToken'], 'new');
  });

  test('uploads media with the bearer token and multipart file', () async {
    final store = MemorySessionStore()
      ..value = jsonEncode({
        'accessToken': 'access',
        'refreshToken': 'refresh',
      });
    final client = MockClient((request) async {
      expect(request.url.path, '/users/me/photo');
      expect(request.method, 'PUT');
      expect(request.headers['authorization'], 'Bearer access');
      expect(
        request.headers['content-type'],
        startsWith('multipart/form-data;'),
      );
      expect(request.body, contains('name="file"; filename="photo.png"'));
      expect(request.body.toLowerCase(), contains('content-type: image/png'));
      return http.Response('', 204);
    });
    final api = ApiClient(client: client, sessionStore: store);
    await api.init();
    await api.putFile(
      '/users/me/photo',
      Uint8List.fromList([1, 2, 3]),
      filename: 'photo.png',
      contentType: 'image/png',
    );
  });
}

class _DeleteFailingStore extends MemorySessionStore {
  @override
  Future<void> delete() async => throw Exception('storage unavailable');
}
