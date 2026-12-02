import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/challenges/community_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> page(List<Object> content) => {
  'content': content,
  'page': 0,
  'size': 20,
  'totalPages': 1,
};

void main() {
  testWidgets('searches and joins a group and confirms leaving', (
    tester,
  ) async {
    var member = false;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/groups') {
          expect(request.url.queryParameters['name'], 'Run');
          return http.Response(
            jsonEncode(
              page([
                {'id': 'group-id', 'name': 'Runners', 'member': member},
              ]),
            ),
            200,
          );
        }
        if (request.url.path == '/groups/group-id/membership') {
          member = request.method == 'PUT';
          return http.Response('', 204);
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CommunityScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Pesquisar grupos'),
      'Run',
    );
    await tester.tap(find.byTooltip('Pesquisar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(member, isTrue);
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(member, isTrue);
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(member, isFalse);
  });

  testWidgets('accepts a request and blocks a friend', (tester) async {
    var accepted = false;
    var blocked = false;
    final api = ApiClient(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/users/me':
            return http.Response('{"id":"my-id"}', 200);
          case '/friendships':
            return http.Response(
              jsonEncode(
                page(
                  blocked
                      ? []
                      : [
                          {
                            'userId': 'other-id',
                            'state': accepted ? 'ACCEPTED' : 'PENDING',
                            'incoming': true,
                          },
                        ],
                ),
              ),
              200,
            );
          case '/friendships/other-id/accept':
            expect(request.method, 'PUT');
            accepted = true;
            return http.Response('', 204);
          case '/friendships/other-id/block':
            expect(request.method, 'PUT');
            blocked = true;
            return http.Response('', 204);
          case '/friendships/blocks':
            return http.Response(
              jsonEncode(page(blocked ? ['other-id'] : [])),
              200,
            );
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CommunityScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amizades'));
    await tester.pumpAndSettle();
    expect(find.text('Solicitação recebida'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceitar'));
    await tester.pumpAndSettle();
    expect(find.text('Amizade aceita'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(find.text('Nenhuma amizade ou solicitação.'), findsOneWidget);
  });

  testWidgets('blocks by UUID and unblocks from the list', (tester) async {
    var blocked = false;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/friendships/blocks') {
          return http.Response(
            jsonEncode(page(blocked ? ['other-id'] : [])),
            200,
          );
        }
        if (request.url.path == '/friendships/other-id/block') {
          blocked = request.method == 'PUT';
          return http.Response('', 204);
        }
        throw StateError('Unexpected path ${request.url.path}');
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CommunityScreen(state: AppState(CorreAiRepository(api))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloqueios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear por UUID'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'UUID do usuário'),
      'other-id',
    );
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(blocked, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows an error and does not search when creating a group fails',
    (tester) async {
      var searches = 0;
      final api = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/groups' && request.method == 'POST') {
            return http.Response('{"detail":"Falha ao criar grupo"}', 400);
          }
          if (request.url.path == '/groups') {
            searches++;
            return http.Response(jsonEncode(page([])), 200);
          }
          throw StateError('Unexpected path ${request.url.path}');
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CommunityScreen(state: AppState(CorreAiRepository(api))),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Criar grupo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome do grupo'),
        'Run',
      );
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(find.text('Falha ao criar grupo'), findsOneWidget);
      expect(find.text('Pesquise um grupo pelo nome.'), findsOneWidget);
      expect(searches, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
