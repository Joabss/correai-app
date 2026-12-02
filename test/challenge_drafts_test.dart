import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/challenges/challenge_drafts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final draft = {
  'id': 'draft-1',
  'name': 'Caminhada',
  'description': 'Caminhar',
  'audience': 'FRIENDS',
  'groupId': null,
  'metric': 'DISTANCE_KM',
  'target': 10,
  'startDate': '2026-06-01',
  'endDate': '2026-06-30',
  'timeZone': 'America/Sao_Paulo',
  'badgeTemplateId': 'badge-1',
};

Map<String, dynamic> page(List<Object> content) => {
  'content': content,
  'page': 0,
  'size': 20,
  'totalPages': 1,
};

void main() {
  testWidgets('requires confirmation before publishing and refreshes drafts', (
    tester,
  ) async {
    var published = false;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/challenge-drafts') {
          return http.Response(jsonEncode(page(published ? [] : [draft])), 200);
        }
        if (request.url.path == '/challenge-drafts/draft-1') {
          return http.Response(jsonEncode(draft), 200);
        }
        if (request.url.path == '/challenge-drafts/draft-1/publish') {
          expect(request.method, 'POST');
          published = true;
          return http.Response('{}', 200);
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChallengeDraftsScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Após publicado, o desafio não poderá ser editado.'),
      findsOneWidget,
    );
    expect(find.textContaining('DISTANCE_KM'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(published, isFalse);
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Publicar'));
    await tester.pumpAndSettle();
    expect(published, isTrue);
    expect(find.text('Nenhum rascunho encontrado.'), findsOneWidget);
  });

  testWidgets('creates a draft after selecting a badge', (tester) async {
    Map<String, dynamic>? saved;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/challenge-drafts') {
          if (request.method == 'POST') {
            saved = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          return http.Response(jsonEncode(page([])), 200);
        }
        if (request.url.path == '/admin/role') {
          return http.Response('{"role":"USER"}', 200);
        }
        if (request.url.path == '/badge-templates') {
          return http.Response(
            jsonEncode(
              page([
                {'id': 'badge-1', 'name': 'Passos', 'description': 'Caminhar'},
              ]),
            ),
            200,
          );
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChallengeDraftsScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar desafio'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome'),
      'Desafio',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descrição'),
      'Caminhar',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Meta'), '10');
    await tester.scrollUntilVisible(
      find.text('Passos'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('challenge-draft-form')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Passos'));
    await tester.ensureVisible(find.text('Salvar rascunho'));
    await tester.tap(find.text('Salvar rascunho'));
    await tester.pumpAndSettle();
    expect(saved?['name'], 'Desafio');
    expect(saved?['badgeTemplateId'], 'badge-1');
    expect(saved?['audience'], 'FRIENDS');
    expect(saved?['timeZone'], 'America/Sao_Paulo');
  });

  testWidgets('admin creates a badge model and refreshes the catalog', (
    tester,
  ) async {
    Map<String, dynamic>? created;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/challenge-drafts') {
          return http.Response(jsonEncode(page([])), 200);
        }
        if (request.url.path == '/admin/role') {
          return http.Response('{"role":"ADMIN"}', 200);
        }
        if (request.url.path == '/badge-templates') {
          if (request.method == 'POST') {
            created = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          return http.Response(
            jsonEncode(
              page(
                created == null
                    ? []
                    : [
                        {
                          'id': 'badge-new',
                          'name': created!['name'],
                          'description': created!['description'],
                        },
                      ],
              ),
            ),
            200,
          );
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChallengeDraftsScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar desafio'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Criar modelo de badge'));
    await tester.tap(find.text('Criar modelo de badge'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome'),
      'Maratona',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descrição'),
      'Conquista',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Cor hexadecimal'),
      'invalid',
    );
    await tester.tap(find.text('Criar modelo'));
    await tester.pumpAndSettle();
    expect(created, isNull);
    expect(find.text('Informe uma cor no formato #RRGGBB.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Cor hexadecimal'),
      '#112233',
    );
    await tester.tap(find.text('Criar modelo'));
    await tester.pumpAndSettle();
    expect(created, {
      'name': 'Maratona',
      'description': 'Conquista',
      'icon': 'FOOTPRINT',
      'color': '#112233',
    });
    expect(find.text('Maratona'), findsOneWidget);
  });
}
