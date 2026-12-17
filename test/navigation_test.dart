import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/core/session_store.dart';
import 'package:correai_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStore implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> delete() async => value = null;
}

class DeleteFailingStore extends MemoryStore {
  @override
  Future<void> delete() async => throw Exception('storage unavailable');
}

class WriteFailingStore extends MemoryStore {
  @override
  Future<void> write(String value) async =>
      throw Exception('storage unavailable');
}

void main() {
  testWidgets(
    'expired legacy session requires confirmation before replacement',
    (tester) async {
      SharedPreferences.setMockInitialValues({'access_token': 'legacy'});
      var anonymousRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/auth/anonymous') anonymousRequests++;
        return http.Response('', 401);
      });
      final store = MemoryStore();
      await tester.pumpWidget(
        CorreAiApp(
          api: ApiClient(client: client, sessionStore: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('A sessão anterior expirou'), findsOneWidget);
      await tester.tap(find.text('Entrar anonimamente'));
      await tester.pumpAndSettle();
      expect(find.text('Substituir sessão expirada?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(anonymousRequests, 0);
      expect(jsonDecode(store.value!)['accessToken'], 'legacy');
      await tester.tap(find.text('Cadastrar usuário'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome'),
        'Teste',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'test@example.test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha'),
        'password123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar senha'),
        'password123',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Cadastrar'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(find.text('Substituir sessão expirada?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(jsonDecode(store.value!)['accessToken'], 'legacy');
    },
  );

  testWidgets(
    'registration validates passwords, handles conflicts and opens home',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryStore();
      var registrations = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/users') {
          registrations++;
          expect(request.method, 'POST');
          expect(request.headers['authorization'], isNull);
          expect(jsonDecode(request.body), {
            'name': 'Teste',
            'email': 'new@example.test',
            'password': 'password123',
          });
          if (registrations == 1) return http.Response('', 409);
          return http.Response(
            jsonEncode({'accessToken': 'access', 'refreshToken': 'refresh'}),
            201,
          );
        }
        if (request.url.path == '/users/me/photo') {
          return http.Response('', 404);
        }
        final body = switch (request.url.path) {
          '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
          '/goals' ||
          '/goals/badges' ||
          '/stats/records' ||
          '/achievements/me' => <Object>[],
          '/users/me' => {
            'name': 'Teste',
            'email': 'new@example.test',
            'anonymous': false,
          },
          '/stats/summary' => {
            'kmWeek': 0,
            'kmMonth': 0,
            'activitiesWeek': 0,
            'streak': 0,
            'longestDistance': 0,
          },
          '/stats/evolution' => {'items': []},
          _ => throw StateError('Unexpected path: ${request.url.path}'),
        };
        return http.Response(jsonEncode(body), 200);
      });
      await tester.pumpWidget(
        CorreAiApp(
          api: ApiClient(client: client, sessionStore: store),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cadastrar usuário'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'invalid',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha'),
        'short',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar senha'),
        'different',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Cadastrar'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(find.text('Informe seu nome.'), findsOneWidget);
      expect(find.text('Informe um e-mail válido.'), findsOneWidget);
      expect(find.text('Use entre 8 e 72 caracteres.'), findsOneWidget);
      expect(find.text('As senhas não coincidem.'), findsOneWidget);
      expect(registrations, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome'),
        ' Teste ',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        ' new@example.test ',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha'),
        'password123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar senha'),
        'different',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Cadastrar'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(find.text('As senhas não coincidem.'), findsOneWidget);
      expect(registrations, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar senha'),
        'password123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Este e-mail já está cadastrado. Tente entrar.'),
        findsOneWidget,
      );
      expect(store.value, isNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(registrations, 2);
      expect(jsonDecode(store.value!)['accessToken'], 'access');
      expect(find.text('CorreAI • Início'), findsOneWidget);
    },
  );

  testWidgets('created account with storage failure offers login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var registrations = 0;
    final client = MockClient((request) async {
      expect(request.url.path, '/users');
      registrations++;
      return http.Response(
        jsonEncode({'accessToken': 'access', 'refreshToken': 'refresh'}),
        201,
      );
    });
    await tester.pumpWidget(
      CorreAiApp(
        api: ApiClient(client: client, sessionStore: WriteFailingStore()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cadastrar usuário'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Nome'), 'Teste');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'test@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      'password123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmar senha'),
      'password123',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Cadastrar'));
    await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
    await tester.pumpAndSettle();
    expect(registrations, 1);
    expect(
      find.textContaining('Cadastro realizado, mas não foi possível iniciar'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Voltar para login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar para login'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, 'E-mail'))
          .controller!
          .text,
      'test@example.test',
    );
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
  });

  testWidgets('coach opens from home button and drawer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStore()
      ..value = jsonEncode({'accessToken': 'access', 'refreshToken': 'r'});
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/photo') return http.Response('', 404);
      final body = switch (request.url.path) {
        '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
        '/goals' ||
        '/goals/badges' ||
        '/stats/records' ||
        '/achievements/me' => <Object>[],
        '/users/me' => {'anonymous': true},
        '/stats/summary' => {
          'kmWeek': 0,
          'kmMonth': 0,
          'activitiesWeek': 0,
          'streak': 0,
          'longestDistance': 0,
        },
        '/stats/evolution' => {'items': []},
        _ => throw StateError('Unexpected path: ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });
    await tester.pumpWidget(
      CorreAiApp(
        api: ApiClient(client: client, sessionStore: store),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Coach'));
    await tester.pumpAndSettle();
    expect(find.text('Pergunte ao coach'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Coach'));
    await tester.pumpAndSettle();
    expect(find.text('Pergunte ao coach'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Atividades').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FloatingActionButton, 'Coach'), findsNothing);
  });

  for (final failDelete in [false, true]) {
    testWidgets(
      failDelete
          ? 'logout failure keeps the user on the current session'
          : 'logout confirms anonymous data risk and returns to login',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = failDelete ? DeleteFailingStore() : MemoryStore();
        store.value = jsonEncode({
          'accessToken': 'access',
          'refreshToken': 'refresh',
        });
        final client = MockClient((request) async {
          if (request.url.path == '/users/me/photo') {
            return http.Response('', 404);
          }
          final body = switch (request.url.path) {
            '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
            '/goals' ||
            '/goals/badges' ||
            '/stats/records' ||
            '/achievements/me' => <Object>[],
            '/users/me' => {'anonymous': true},
            '/stats/summary' => {
              'kmWeek': 0,
              'kmMonth': 0,
              'activitiesWeek': 0,
              'streak': 0,
              'longestDistance': 0,
            },
            '/stats/evolution' => {'items': []},
            _ => throw StateError('Unexpected path: ${request.url.path}'),
          };
          return http.Response(jsonEncode(body), 200);
        });
        await tester.pumpWidget(
          CorreAiApp(
            api: ApiClient(client: client, sessionStore: store),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        final drawerItems = tester
            .widgetList<ListTile>(
              find.descendant(
                of: find.byType(Drawer),
                matching: find.byType(ListTile),
              ),
            )
            .map((item) => (item.title as Text).data)
            .toList();
        expect(drawerItems, ['CorreAI', 'Coach', 'Configurações', 'Sair']);
        await tester.tap(find.text('Sair').last);
        await tester.pumpAndSettle();
        expect(find.text('Sair da conta?'), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(store.value, isNotNull);

        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Configurações').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Sair'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Sair'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('você pode perder o acesso'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(store.value, isNotNull);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Sair'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
        await tester.pumpAndSettle();
        if (failDelete) {
          expect(
            find.text('Não foi possível sair. Tente novamente.'),
            findsOneWidget,
          );
          expect(find.text('CorreAI • Configurações'), findsOneWidget);
          expect(store.value, isNotNull);
        } else {
          expect(find.text('Entrar anonimamente'), findsOneWidget);
          expect(store.value, isNull);
        }
      },
    );
  }

  testWidgets('login errors remain on login and success opens home', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var valid = false;
    final client = MockClient((request) async {
      if (request.url.path == '/auth/login') {
        if (!valid) return http.Response('', 401);
        return http.Response(
          jsonEncode({'accessToken': 'access', 'refreshToken': 'refresh'}),
          200,
        );
      }
      if (request.url.path == '/users/me/photo') return http.Response('', 404);
      final body = switch (request.url.path) {
        '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
        '/goals' ||
        '/goals/badges' ||
        '/stats/records' ||
        '/achievements/me' => <Object>[],
        '/users/me' => {
          'name': 'Teste',
          'email': 'test@example.test',
          'anonymous': false,
        },
        '/stats/summary' => {
          'kmWeek': 0,
          'kmMonth': 0,
          'activitiesWeek': 0,
          'streak': 0,
          'longestDistance': 0,
        },
        '/stats/evolution' => {'items': []},
        _ => throw StateError('Unexpected path: ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });
    await tester.pumpWidget(
      CorreAiApp(
        api: ApiClient(client: client, sessionStore: MemoryStore()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'test@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      'password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('E-mail ou senha inválidos.'), findsOneWidget);
    valid = true;
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('CorreAI • Início'), findsOneWidget);
    expect(find.text('Teste'), findsOneWidget);
    await tester.tap(find.byTooltip('Abrir dados pessoais'));
    await tester.pumpAndSettle();
    expect(find.text('CorreAI • Configurações'), findsOneWidget);
    expect(find.text('Dados pessoais'), findsOneWidget);
    expect(find.text('Editar dados pessoais'), findsOneWidget);
    await tester.tap(find.text('Editar dados pessoais'));
    await tester.pumpAndSettle();
    final name = find.widgetWithText(TextFormField, 'Nome');
    await tester.enterText(name, 'Edição pendente');
    await tester.ensureVisible(find.text('Vibrante'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Abrir dados pessoais'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(name).controller!.text,
      'Edição pendente',
    );
    expect(tester.getTopLeft(name).dy, lessThan(300));
  });

  testWidgets(
    'anonymous entry opens home without creating a session beforehand',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      var anonymousRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/auth/anonymous') {
          anonymousRequests++;
          return http.Response(
            jsonEncode({'accessToken': 'access', 'refreshToken': 'refresh'}),
            200,
          );
        }
        if (request.url.path == '/users/me/photo') {
          return http.Response('', 404);
        }
        final body = switch (request.url.path) {
          '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
          '/goals' ||
          '/goals/badges' ||
          '/stats/records' ||
          '/achievements/me' => <Object>[],
          '/users/me' => {'anonymous': true},
          '/stats/summary' => {
            'kmWeek': 0,
            'kmMonth': 0,
            'activitiesWeek': 0,
            'streak': 0,
            'longestDistance': 0,
          },
          '/stats/evolution' => {'items': []},
          _ => throw StateError('Unexpected path: ${request.url.path}'),
        };
        return http.Response(jsonEncode(body), 200);
      });
      await tester.pumpWidget(
        CorreAiApp(
          api: ApiClient(client: client, sessionStore: MemoryStore()),
        ),
      );
      await tester.pumpAndSettle();
      expect(anonymousRequests, 0);
      expect(find.text('Entrar anonimamente'), findsOneWidget);
      await tester.tap(find.text('Entrar anonimamente'));
      await tester.pumpAndSettle();
      expect(anonymousRequests, 1);
      expect(find.text('CorreAI • Início'), findsOneWidget);
      await tester.tap(find.text('Atividades').last);
      await tester.pumpAndSettle();
      expect(find.text('Adicionar'), findsOneWidget);
    },
  );

  testWidgets('saves the selected theme', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    SharedPreferences.setMockInitialValues({'access_token': 'test-token'});
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/photo') return http.Response('', 404);
      final body = switch (request.url.path) {
        '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
        '/goals' ||
        '/goals/badges' ||
        '/stats/records' ||
        '/achievements/me' => <Object>[],
        '/users/me' => {'anonymous': true},
        '/stats/summary' => {
          'kmWeek': 0,
          'kmMonth': 0,
          'activitiesWeek': 0,
          'streak': 0,
          'longestDistance': 0,
        },
        '/stats/evolution' => {'items': []},
        _ => throw StateError('Unexpected path: ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });
    await tester.pumpWidget(
      CorreAiApp(
        api: ApiClient(client: client, sessionStore: MemoryStore()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Desafios'), findsOneWidget);
    expect(find.text('Configurações'), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('Configurações')).maxLines, 1);
    await tester.tap(find.text('Configurações').last);
    await tester.pumpAndSettle();
    final logoutButton = find.widgetWithText(OutlinedButton, 'Sair');
    await tester.ensureVisible(logoutButton);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(logoutButton).dy, lessThanOrEqualTo(796));
    await tester.ensureVisible(find.text('Escuro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escuro'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(
      (await SharedPreferences.getInstance()).getString('theme_mode'),
      'dark',
    );
    await tester.ensureVisible(find.text('Vibrante'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vibrante'));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getBool('vibrant_theme'),
      isTrue,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('CorreAI • Início'), findsOneWidget);
    await tester.tap(find.text('Desafios').last);
    await tester.pumpAndSettle();
    expect(find.text('CorreAI • Desafios'), findsOneWidget);
    expect(find.text('Nenhum desafio ativo. Crie o primeiro!'), findsOneWidget);
    await tester.tap(find.text('Novo desafio'));
    await tester.pumpAndSettle();
    expect(find.text('Novo desafio'), findsNWidgets(2));
    expect(find.text('Objetivo (km)'), findsOneWidget);
  });

  testWidgets('manual entry is opened from activities', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/photo') return http.Response('', 404);
      final body = switch (request.url.path) {
        '/activities' => {'content': [], 'page': 0, 'totalPages': 0},
        '/goals' ||
        '/goals/badges' ||
        '/stats/records' ||
        '/achievements/me' => <Object>[],
        '/users/me' => {'anonymous': true},
        '/stats/summary' => {
          'kmWeek': 0,
          'kmMonth': 0,
          'activitiesWeek': 0,
          'streak': 0,
          'longestDistance': 0,
        },
        '/stats/evolution' => {'items': []},
        _ => throw StateError('Unexpected path: ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          state: state,
          themeMode: ThemeMode.system,
          onThemeChanged: (_) async {},
          vibrantTheme: false,
          onVibrantThemeChanged: (_) async {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atividades').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar atividade'), findsOneWidget);
    expect(find.text('Distância (km)'), findsOneWidget);
  });
}
