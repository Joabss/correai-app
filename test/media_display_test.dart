import 'dart:async';
import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/history/activity_photo_carousel.dart';
import 'package:correai_app/features/history/activity_route_screen.dart';
import 'package:correai_app/features/history/history_screen.dart';
import 'package:correai_app/features/profile/profile_editor.dart';
import 'package:correai_app/features/profile/profile_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'activity_photo_test.dart' show CameraPicker;

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
);

AppState _state(Future<http.Response> Function(http.Request) handler) =>
    AppState(CorreAiRepository(ApiClient(client: MockClient(handler))));

void main() {
  testWidgets(
    'profile viewer expands photo, preserves it on cancel and exposes upload failures',
    (tester) async {
      var uploads = 0;
      final picker = CameraPicker(cancel: true);
      final state = _state((request) async {
        if (request.method == 'PUT') {
          uploads++;
          return http.Response('', uploads == 1 ? 500 : 204);
        }
        return http.Response.bytes(_png, 200);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfilePhoto(state: state, picker: picker),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Visualizar e alterar foto de perfil'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.text('Tirar nova foto'), findsOneWidget);
      expect(find.text('Escolher da galeria'), findsOneWidget);
      await tester.tap(find.text('Tirar nova foto'));
      await tester.pumpAndSettle();
      expect(uploads, 0);
      expect(find.byType(Image), findsOneWidget);
      picker.cancel = false;
      await tester.tap(find.text('Tirar nova foto'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Erro 500'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.text('Escolher da galeria'));
      await tester.pumpAndSettle();
      expect(uploads, 2);
      expect(find.text('Foto atualizada.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
    },
  );

  testWidgets('activity details remain scrollable on a short display', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = _state((request) async {
      if (request.url.path.endsWith('/photos')) return http.Response('[]', 200);
      if (request.url.path.endsWith('/route')) return http.Response('', 404);
      return http.Response('{}', 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ActivityRouteScreen(state: state, id: 'id'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(
      find.text('Esta atividade não possui percurso.'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping an activity opens photos with horizontal navigation', (
    tester,
  ) async {
    final paths = <String>[];
    final state = _state((request) async {
      paths.add(request.url.path);
      switch (request.url.path) {
        case '/activities':
          return http.Response(
            jsonEncode({
              'content': [
                {
                  'id': 'activity-id',
                  'type': 'RUN',
                  'distanceKm': 5,
                  'durationSeconds': 1800,
                  'avgPaceSeconds': 360,
                  'date': '2026-11-27',
                },
              ],
              'totalPages': 1,
              'page': 0,
            }),
            200,
          );
        case '/activities/activity-id/photos':
          return http.Response('["legacy", "second"]', 200);
        case '/activities/activity-id/route':
          return http.Response('', 404);
        case '/activities/activity-id':
          return http.Response('{}', 200);
        default:
          return http.Response.bytes(_png, 200);
      }
    });
    await tester.pumpWidget(MaterialApp(home: HistoryScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Detalhes da atividade'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Esta atividade não possui percurso.'), findsOneWidget);
    expect(paths, contains('/activities/activity-id/photos/legacy'));
    await tester.tap(find.byTooltip('Próxima foto'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(paths, contains('/activities/activity-id/photos/second'));
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('gallery shows loading, an error, retry and empty state', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    var attempts = 0;
    final state = _state((request) async {
      attempts++;
      return attempts == 1 ? pending.future : http.Response('[]', 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 280,
            child: ActivityPhotoCarousel(state: state, id: 'id'),
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(http.Response('', 500));
    await tester.pumpAndSettle();
    expect(find.textContaining('Erro 500'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Esta atividade não possui fotos.'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets(
    'photo download errors can be retried without reloading the gallery',
    (tester) async {
      var lists = 0;
      var downloads = 0;
      final state = _state((request) async {
        if (request.url.path.endsWith('/photos')) {
          lists++;
          return http.Response('["photo"]', 200);
        }
        downloads++;
        return downloads == 1
            ? http.Response('', 404)
            : http.Response.bytes(_png, 200);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 280,
              child: ActivityPhotoCarousel(state: state, id: 'id'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A foto não está mais disponível.'), findsOneWidget);
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(lists, 1);
      expect(downloads, 2);
    },
  );

  testWidgets('settings profile displays and refreshes the profile photo', (
    tester,
  ) async {
    var photoRequests = 0;
    var hasPhoto = true;
    final state = _state((request) async {
      if (request.url.path == '/users/me/photo') {
        photoRequests++;
        return hasPhoto
            ? http.Response.bytes(_png, 200)
            : http.Response('', 404);
      }
      return http.Response('{"name":"Teste","anonymous":true}', 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProfileEditor(state: state)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhoto), findsOneWidget);
    expect(
      tester.widget<Image>(find.byType(Image)).semanticLabel,
      'Foto de perfil',
    );
    hasPhoto = false;
    state.dataChanged();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.person), findsOneWidget);
    expect(photoRequests, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile photo errors are explicit and retryable', (
    tester,
  ) async {
    var attempts = 0;
    final state = _state((request) async {
      attempts++;
      return attempts == 1
          ? http.Response('', 500)
          : http.Response.bytes(_png, 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePhoto(state: state)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Erro 500'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
  });
}
