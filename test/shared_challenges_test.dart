import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/challenges/shared_challenges_screen.dart';
import 'package:correai_app/models/shared_challenge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final challenge = {
  'id': 'challenge-1',
  'name': 'Caminhada',
  'description': 'Caminhar juntos',
  'audience': 'FRIENDS',
  'metric': 'DISTANCE_KM',
  'target': 10,
  'startDate': '2026-06-01',
  'endDate': '2026-06-30',
  'timeZone': 'America/Sao_Paulo',
  'badgeTemplateId': 'badge-1',
};

Map<String, dynamic> page(
  List<Object> content, {
  int index = 0,
  int pages = 1,
}) => {'content': content, 'page': index, 'size': 20, 'totalPages': pages};

AppState stateFor(Future<http.Response> Function(http.Request) handler) =>
    AppState(CorreAiRepository(ApiClient(client: MockClient(handler))));

void main() {
  test('parses participation and permanent badge', () {
    final details = ChallengeDetails.fromJson({
      'challenge': challenge,
      'participation': {
        'progress': {'current': 10, 'achievedAt': '2026-06-02T12:00:00Z'},
      },
    });
    expect(details.challenge.name, 'Caminhada');
    expect(details.current, 10);
    expect(details.achievedAt, DateTime.utc(2026, 6, 2, 12));
    final badge = ChallengeBadge.fromJson({
      'badge': {'id': 'badge-1', 'name': 'Passos', 'description': 'Caminhar'},
      'achievedAt': '2026-06-02T12:00:00Z',
    });
    expect(badge.id, 'badge-1');
    expect(badge.achievedAt, DateTime.utc(2026, 6, 2, 12));
    expect(
      ChallengeDetails.fromJson({'challenge': challenge, 'participation': null})
          .current,
      isNull,
    );
  });

  testWidgets('lists, joins and shows progress and badge', (tester) async {
    var joined = false;
    final state = stateFor((request) async {
      final path = request.url.path;
      if (path == '/challenges') {
        return http.Response(jsonEncode(page([challenge])), 200);
      }
      if (path == '/challenges/challenge-1' ||
          path == '/challenges/challenge-1/participation') {
        if (path.endsWith('/participation')) {
          expect(request.method, 'PUT');
          joined = true;
        }
        return http.Response(
          jsonEncode({
            'challenge': challenge,
            'participation': joined
                ? {
                    'progress': {
                      'current': 10,
                      'achievedAt': '2026-06-02T12:00:00Z',
                    },
                  }
                : null,
          }),
          200,
        );
      }
      if (path == '/challenge-badges/me') {
        return http.Response(
          jsonEncode(
            page(
              joined
                  ? [
                      {
                        'badge': {
                          'id': 'badge-1',
                          'name': 'Passos',
                          'description': 'Caminhar',
                        },
                        'achievedAt': '2026-06-02T12:00:00Z',
                      },
                    ]
                  : [],
            ),
          ),
          200,
        );
      }
      if (path == '/badge-templates/badge-1/image') {
        return http.Response(
          '<svg xmlns="http://www.w3.org/2000/svg"></svg>',
          200,
        );
      }
      throw StateError('Unexpected path $path');
    });
    await tester.pumpWidget(
      MaterialApp(home: SharedChallengesScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Caminhada'));
    await tester.pumpAndSettle();
    expect(find.text('Aderir'), findsOneWidget);
    await tester.tap(find.text('Aderir'));
    await tester.pumpAndSettle();
    expect(find.text('Badge conquistada!'), findsOneWidget);
    expect(find.text('Seu progresso: 10.0 km'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Minhas badges'));
    await tester.pumpAndSettle();
    expect(find.text('Passos'), findsOneWidget);
    expect(find.text('Caminhar'), findsOneWidget);
  });

  testWidgets('displays errors and permits retrying challenge list', (
    tester,
  ) async {
    var attempts = 0;
    final state = stateFor((request) async {
      if (request.url.path == '/challenges') {
        attempts++;
        if (attempts == 1) return http.Response('', 500);
        return http.Response(jsonEncode(page([])), 200);
      }
      if (request.url.path == '/challenge-badges/me') {
        return http.Response(jsonEncode(page([])), 200);
      }
      throw StateError('Unexpected path ${request.url.path}');
    });
    await tester.pumpWidget(
      MaterialApp(home: SharedChallengesScreen(state: state)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Erro 500'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhum desafio compartilhado disponível.'),
      findsOneWidget,
    );
    expect(attempts, 2);
  });

  testWidgets('moves between pages', (tester) async {
    final requested = <String>[];
    final state = stateFor((request) async {
      if (request.url.path == '/challenges') {
        final index = request.url.queryParameters['page']!;
        requested.add(index);
        return http.Response(
          jsonEncode(
            page(
              [
                index == '0'
                    ? challenge
                    : {...challenge, 'name': 'Segundo desafio'},
              ],
              index: int.parse(index),
              pages: 2,
            ),
          ),
          200,
        );
      }
      if (request.url.path == '/challenge-badges/me') {
        return http.Response(jsonEncode(page([])), 200);
      }
      throw StateError('Unexpected path ${request.url.path}');
    });
    await tester.pumpWidget(
      MaterialApp(home: SharedChallengesScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Próxima'));
    await tester.pumpAndSettle();
    expect(requested, ['0', '1']);
    expect(find.text('Segundo desafio'), findsOneWidget);
  });
}
