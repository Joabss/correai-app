import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/history/history_screen.dart';
import 'package:correai_app/features/register/register_screen.dart';
import 'package:correai_app/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'activity_photo_test.dart' show CameraPicker;

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
);

final _activityJson = <String, dynamic>{
  'id': 'activity-id',
  'type': 'RUN',
  'distanceKm': 5.0,
  'durationSeconds': 1800,
  'avgPace': '06:00',
  'date': '2026-11-27',
  'startedAt': '2026-11-28T01:00:00Z',
  'trainingType': 'EASY',
  'perceivedEffort': 'OK',
  'notes': 'Before',
};

Future<void> _save(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Salvar alterações'),
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text('Salvar alterações'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Salvar alterações'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'photo edits stage deletion and retry only unfinished media operations',
    (tester) async {
      var edits = 0;
      var deletes = 0;
      var uploads = 0;
      var saved = false;
      final uploadIds = <String>[];
      final state = AppState(
        CorreAiRepository(
          ApiClient(
            client: MockClient((request) async {
              final path = request.url.path;
              if (path.endsWith('/photos')) {
                return http.Response('["legacy"]', 200);
              }
              if (path == '/activities/activity-id') {
                edits++;
                return http.Response('{}', 200);
              }
              if (request.method == 'DELETE') {
                deletes++;
                return http.Response('', deletes == 1 ? 500 : 204);
              }
              if (request.method == 'PUT') {
                uploads++;
                uploadIds.add(path);
                return http.Response('', uploads == 1 ? 500 : 204);
              }
              return http.Response.bytes(_png, 200);
            }),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RegisterScreen(
              state: state,
              activity: Activity.fromJson(_activityJson),
              picker: CameraPicker(),
              onSaved: () => saved = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Apagar foto'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Apagar foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manter foto'));
      await tester.pumpAndSettle();
      expect(deletes, 0);
      await tester.tap(find.text('Apagar foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Apagar foto'));
      await tester.pumpAndSettle();
      expect(find.text('Foto marcada para apagar'), findsOneWidget);
      expect(deletes, 0);
      await tester.ensureVisible(find.text('Tirar foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tirar foto'));
      await tester.pumpAndSettle();
      await _save(tester);
      expect(saved, isFalse);
      expect(edits, 1);
      expect(deletes, 1);
      expect(uploads, 0);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
      for (var attempt = 0; attempt < 2; attempt++) {
        await tester.ensureVisible(find.text('Tentar salvar fotos novamente'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tentar salvar fotos novamente'));
        await tester.pumpAndSettle();
      }
      expect(saved, isTrue);
      expect(edits, 1);
      expect(deletes, 2);
      expect(uploads, 2);
      expect(uploadIds[0], uploadIds[1]);
    },
  );

  testWidgets('photo loading failures are visible and retryable', (
    tester,
  ) async {
    var loads = 0;
    final state = AppState(
      CorreAiRepository(
        ApiClient(
          client: MockClient((request) async {
            loads++;
            return http.Response(
              loads == 1 ? '' : '[]',
              loads == 1 ? 500 : 200,
            );
          }),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RegisterScreen(
            state: state,
            activity: Activity.fromJson(_activityJson),
            onSaved: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Tentar carregar fotos novamente'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Tentar carregar fotos novamente'));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.textContaining('Erro 500'), findsNothing);
  });

  testWidgets(
    'editing prefills fields, clears optional data and retries without POST',
    (tester) async {
      var saved = false;
      var attempts = 0;
      var changes = 0;
      final bodies = <Map<String, dynamic>>[];
      final state = AppState(
        CorreAiRepository(
          ApiClient(
            client: MockClient((request) async {
              if (request.url.path.endsWith('/photos')) {
                return http.Response('[]', 200);
              }
              expect(request.method, 'PUT');
              expect(request.url.path, '/activities/activity-id');
              bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
              attempts++;
              return http.Response('', attempts == 1 ? 500 : 200);
            }),
          ),
        ),
      );
      state.addListener(() => changes++);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RegisterScreen(
              state: state,
              activity: Activity.fromJson(_activityJson),
              onSaved: () => saved = true,
            ),
          ),
        ),
      );
      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('30:00'), findsOneWidget);
      expect(find.text('Before'), findsOneWidget);
      await tester.tap(find.text('Caminhada'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Distância (km)'),
        '2,5',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Duração (mm:ss ou h:mm:ss)'),
        '20:00',
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sem tipo de treino').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sem esforço informado').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Notas'), '');
      await _save(tester);
      expect(saved, isFalse);
      expect(changes, 0);
      expect(find.textContaining('Erro 500'), findsOneWidget);
      await _save(tester);
      expect(saved, isTrue);
      expect(changes, 1);
      expect(bodies, hasLength(2));
      expect(bodies[0], {
        'type': 'WALK',
        'distanceKm': 2.5,
        'durationSeconds': 1200,
        'trainingType': null,
        'perceivedEffort': null,
        'notes': null,
      });
      expect(bodies[1], bodies[0]);
    },
  );

  testWidgets('invalid edits do not reach the server', (tester) async {
    var requests = 0;
    final state = AppState(
      CorreAiRepository(
        ApiClient(
          client: MockClient((request) async {
            if (request.url.path.endsWith('/photos')) {
              return http.Response('[]', 200);
            }
            requests++;
            return http.Response('', 200);
          }),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RegisterScreen(
            state: state,
            activity: Activity.fromJson(_activityJson),
            onSaved: () {},
          ),
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Distância (km)'),
      '0',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duração (mm:ss ou h:mm:ss)'),
      '00:00',
    );
    await _save(tester);
    expect(requests, 0);
    expect(find.text('Informe uma distância válida'), findsOneWidget);
    expect(find.text('Use o formato 45:30 ou 1:05:30'), findsOneWidget);
  });

  testWidgets('save button stays above the bottom system navigation inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    var saved = false;
    final state = AppState(
      CorreAiRepository(
        ApiClient(
          client: MockClient((request) async {
            if (request.url.path.endsWith('/photos')) {
              return http.Response('[]', 200);
            }
            return http.Response('', 200);
          }),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RegisterScreen(
            state: state,
            activity: Activity.fromJson(_activityJson),
            onSaved: () => saved = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final saveButton = find.widgetWithText(FilledButton, 'Salvar alterações');
    await tester.scrollUntilVisible(
      saveButton,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(saveButton).dy, lessThanOrEqualTo(592));
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(saved, isTrue);
  });

  testWidgets(
    'edit navigation loads latest data and refreshes history after save',
    (tester) async {
      var edited = false;
      var lists = 0;
      final state = AppState(
        CorreAiRepository(
          ApiClient(
            client: MockClient((request) async {
              switch (request.url.path) {
                case '/activities':
                  lists++;
                  return http.Response(
                    jsonEncode({
                      'content': [
                        {..._activityJson, 'distanceKm': edited ? 2.0 : 5.0},
                      ],
                      'page': 0,
                      'totalPages': 1,
                    }),
                    200,
                  );
                case '/activities/activity-id/photos':
                  return http.Response('[]', 200);
                case '/activities/activity-id/route':
                  return http.Response('', 404);
                case '/activities/activity-id':
                  if (request.method == 'PUT') {
                    edited = true;
                    return http.Response('', 200);
                  }
                  return http.Response(jsonEncode(_activityJson), 200);
                default:
                  throw StateError('Unexpected request');
              }
            }),
          ),
        ),
      );
      await tester.pumpWidget(MaterialApp(home: HistoryScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Editar atividade'));
      await tester.pumpAndSettle();
      expect(find.text('Editar atividade'), findsOneWidget);
      expect(find.text('5.0'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Distância (km)'),
        '2',
      );
      await _save(tester);
      expect(find.text('Detalhes da atividade'), findsOneWidget);
      expect(lists, 2);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('2 km'), findsOneWidget);
      expect(edited, isTrue);
    },
  );
}
