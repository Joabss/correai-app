import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/goals/goals_screen.dart';
import 'package:correai_app/features/home/achievements_section.dart';
import 'package:correai_app/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _badge = {
  'id': 'challenge-id',
  'type': 'DISTANCE_KM',
  'period': 'WEEKLY',
  'target': 5,
  'current': 5,
  'percentage': 100,
  'achieved': true,
  'achievedAt': '2026-11-27T12:00:00Z',
};

AppState _state(Future<http.Response> Function(http.Request) handler) =>
    AppState(CorreAiRepository(ApiClient(client: MockClient(handler))));

Widget _home(AppState state) => MaterialApp(
  home: Scaffold(
    body: ListView(children: [AchievementsSection(state: state)]),
  ),
);

void main() {
  test('parses permanent achievement and official record distances', () {
    final goal = Goal.fromJson(_badge);
    expect(goal.hasBadge, isTrue);
    expect(goal.achievedAt!.toUtc(), DateTime.utc(2026, 11, 27, 12));
    final record = PersonalRecord.fromJson({
      'distanceKm': 21.0975,
      'efforts': [
        {'activityId': 'walking-activity', 'durationSeconds': 3600.25},
      ],
    });
    expect(record.label, 'Meia maratona');
    expect(record.efforts.single.durationSeconds, 3600.25);
    expect(record.efforts.single.activityId, 'walking-activity');
  });

  test('parses achievement catalog entries, locked and unlocked', () {
    final unlocked = Achievement.fromJson({
      'code': 'corrida_5k',
      'name': '5K',
      'description': 'Complete uma corrida de 5 km.',
      'unlocked': true,
      'unlockedAt': '2026-11-27T12:00:00Z',
    });
    expect(unlocked.unlocked, isTrue);
    expect(unlocked.unlockedAt!.toUtc(), DateTime.utc(2026, 11, 27, 12));

    final locked = Achievement.fromJson({
      'code': 'campeao',
      'name': 'Campeão',
      'description': 'Em breve.',
      'unlocked': false,
      'unlockedAt': null,
    });
    expect(locked.unlocked, isFalse);
    expect(locked.unlockedAt, isNull);
  });

  testWidgets(
    'achievements section only shows personal records, no challenge badges',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = _state((request) async {
        return http.Response(
          jsonEncode([
            {
              'distanceKm': 5,
              'efforts': [
                {'activityId': 'gold', 'durationSeconds': 1500},
                {'activityId': 'silver', 'durationSeconds': 1600},
                {'activityId': 'bronze', 'durationSeconds': 1700},
              ],
            },
            {'distanceKm': 10, 'efforts': []},
            {'distanceKm': 21.0975, 'efforts': []},
            {'distanceKm': 42.195, 'efforts': []},
          ]),
          200,
        );
      });
      await tester.pumpWidget(_home(state));
      await tester.pumpAndSettle();
      expect(find.textContaining('Conquistas'), findsNothing);
      expect(find.text('Recordes pessoais'), findsOneWidget);
      expect(find.text('Ouro'), findsNWidgets(4));
      expect(find.text('25:00'), findsOneWidget);
      await tester.tap(find.text('Recordes pessoais'));
      await tester.pumpAndSettle();
      expect(find.text('Ouro'), findsNothing);
      await tester.tap(find.text('Recordes pessoais'));
      await tester.pumpAndSettle();
      expect(find.text('Ouro'), findsNWidgets(4));
      expect(find.text('Prata'), findsNWidgets(4));
      expect(find.text('Bronze'), findsNWidgets(4));
      final medals = tester
          .widgetList<Icon>(find.byIcon(Icons.military_tech))
          .toList();
      expect(medals.length, 12);
      expect(medals.take(3).map((medal) => medal.color), const [
        Color(0xFFD4AF37),
        Color(0xFF9EA7AD),
        Color(0xFFB87333),
      ]);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('26:40'), findsOneWidget);
      expect(find.text('28:20'), findsOneWidget);
      expect(find.text('Meia maratona'), findsOneWidget);
      expect(find.text('Maratona'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('records failures are retryable without touching badges', (
    tester,
  ) async {
    var recordsCalls = 0;
    final state = _state((request) async {
      recordsCalls++;
      return http.Response('[]', recordsCalls == 1 ? 500 : 200);
    });
    await tester.pumpWidget(_home(state));
    await tester.pumpAndSettle();
    expect(find.textContaining('Erro 500'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Recordes pessoais'), findsOneWidget);
  });

  testWidgets(
    'earned challenge cannot be deleted but unawarded challenge still can',
    (tester) async {
      var deletes = 0;
      final state = _state((request) async {
        if (request.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        return http.Response(
          jsonEncode([
            _badge,
            {
              ..._badge,
              'id': 'unawarded',
              'achieved': false,
              'achievedAt': null,
              'target': 10,
            },
          ]),
          200,
        );
      });
      await tester.pumpWidget(MaterialApp(home: GoalsScreen(state: state)));
      await tester.pumpAndSettle();
      final locked = find.byTooltip('Desafio com medalha não pode ser apagado');
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(of: locked, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.text('Medalha conquistada • desafio protegido'),
        findsOneWidget,
      );
      expect(deletes, 0);
      await tester.tap(find.byTooltip('Apagar desafio'));
      await tester.pumpAndSettle();
      expect(deletes, 1);
    },
  );
}
