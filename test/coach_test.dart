import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/coach/coach_screen.dart';
import 'package:correai_app/models/coach.dart';
import 'package:correai_app/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AppState stateFor(Future<http.Response> Function(http.Request) handler) =>
    AppState(CorreAiRepository(ApiClient(client: MockClient(handler))));

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> pumpCoach(WidgetTester tester, AppState state) =>
    tester.pumpWidget(MaterialApp(home: CoachScreen(state: state)));

void main() {
  test('parses reply with and without suggested goal', () {
    final plain = CoachReply.fromJson({'answer': 'Oi', 'suggestedGoal': null});
    expect(plain.answer, 'Oi');
    expect(plain.suggestedGoal, isNull);

    final reply = CoachReply.fromJson({
      'answer': 'Tente isto',
      'suggestedGoal': {
        'type': 'AVG_PACE',
        'period': 'WEEKLY',
        'target': 330,
        'targetPace': '05:30',
      },
    });
    final goal = reply.suggestedGoal!;
    expect(goal.type, GoalType.avgPace);
    expect(goal.period, GoalPeriod.weekly);
    expect(goal.target, 330);
    expect(suggestionTargetText(goal), 'até 05:30 /km');
  });

  test('sends question with last 10 history messages truncated', () async {
    late Map<String, dynamic> body;
    final repository = CorreAiRepository(
      ApiClient(
        client: MockClient((request) async {
          body = jsonDecode(request.body) as Map<String, dynamic>;
          return json({'answer': 'ok', 'suggestedGoal': null});
        }),
      ),
    );
    final history = [
      for (var i = 0; i < 12; i++)
        CoachMessage(
          i.isEven ? CoachRole.user : CoachRole.assistant,
          i == 11 ? 'x' * 2500 : 'm$i',
        ),
    ];

    await repository.askCoach('E agora?', history);

    expect(body['question'], 'E agora?');
    final sent = body['history'] as List;
    expect(sent, hasLength(10));
    expect(sent.first, {'role': 'USER', 'content': 'm2'});
    expect(sent.last['role'], 'ASSISTANT');
    expect((sent.last['content'] as String).length, 2000);
  });

  testWidgets('asks, shows answer and creates suggested goal', (tester) async {
    final requests = <String>[];
    Map<String, dynamic>? createdGoal;
    final state = stateFor((request) async {
      requests.add('${request.method} ${request.url.path}');
      if (request.url.path == '/coach/ask') {
        return json({
          'answer': 'Boa semana! Que tal 15 km?',
          'suggestedGoal': {
            'type': 'DISTANCE_KM',
            'period': 'WEEKLY',
            'target': 15,
            'targetPace': null,
          },
        });
      }
      createdGoal = jsonDecode(request.body) as Map<String, dynamic>;
      return json({
        'id': 'goal-1',
        'type': 'DISTANCE_KM',
        'period': 'WEEKLY',
        'target': 15,
      }, 201);
    });

    await pumpCoach(tester, state);
    await tester.enterText(find.byType(TextField), 'Como foi minha semana?');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();

    expect(find.text('Como foi minha semana?'), findsOneWidget);
    expect(find.text('Boa semana! Que tal 15 km?'), findsOneWidget);
    expect(find.text('Objetivo: 15 km'), findsOneWidget);

    await tester.tap(find.text('Criar desafio'));
    await tester.pumpAndSettle();

    expect(requests, ['POST /coach/ask', 'POST /goals']);
    expect(createdGoal, containsPair('type', 'DISTANCE_KM'));
    expect(createdGoal, containsPair('period', 'WEEKLY'));
    expect(find.text('Desafio criado'), findsOneWidget);
    expect(find.text('Criar desafio'), findsNothing);
  });

  testWidgets('restores question and shows message when unavailable', (
    tester,
  ) async {
    final state = stateFor(
      (_) async => json({'detail': 'Coach is temporarily unavailable'}, 503),
    );

    await pumpCoach(tester, state);
    await tester.enterText(find.byType(TextField), 'Oi coach');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('O coach está indisponível no momento'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Oi coach');
    expect(find.byType(Card), findsNothing);
  });
}
