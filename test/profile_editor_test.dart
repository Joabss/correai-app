import 'dart:convert';
import 'dart:typed_data';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/profile/profile_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';

class FakeImagePicker extends ImagePicker {
  FakeImagePicker({this.invalid = false});

  ImageSource? source;
  final bool invalid;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    this.source = source;
    return XFile.fromData(
      Uint8List.fromList(
        invalid ? [1, 2, 3] : [137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3],
      ),
      name: 'synthetic.png',
    );
  }
}

void main() {
  testWidgets('converts an anonymous user without replacing the session', (
    tester,
  ) async {
    Map<String, dynamic>? converted;
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/account') {
        converted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      return http.Response(
        jsonEncode({'name': 'Teste', 'anonymous': true}),
        200,
      );
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProfileEditor(state: state)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar dados pessoais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar conta e preservar atividades'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'new@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nova senha'),
      'password123',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Criar conta'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Criar conta'));
    await tester.pumpAndSettle();
    expect(converted, {
      'name': 'Teste',
      'email': 'new@example.test',
      'password': 'password123',
    });
    expect(find.text('Dados atualizados.'), findsOneWidget);
  });

  testWidgets('uploads a selected profile photo', (tester) async {
    final picker = FakeImagePicker();
    var uploaded = false;
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/photo') {
        if (request.method == 'GET') return http.Response('', 404);
        expect(request.method, 'PUT');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data;'),
        );
        uploaded = request.method == 'PUT';
        return http.Response('', 204);
      }
      return http.Response(
        jsonEncode({'name': 'Teste', 'anonymous': true}),
        200,
      );
    });

    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileEditor(state: state, picker: picker),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Visualizar e alterar foto de perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escolher da galeria'));
    await tester.pumpAndSettle();
    expect(picker.source, ImageSource.gallery);
    expect(uploaded, isTrue);
    expect(find.text('Foto atualizada.'), findsOneWidget);
  });

  testWidgets('rejects unsupported camera images before upload', (
    tester,
  ) async {
    final picker = FakeImagePicker(invalid: true);
    var uploaded = false;
    final client = MockClient((request) async {
      if (request.url.path == '/users/me/photo' && request.method == 'PUT') {
        uploaded = true;
      }
      return http.Response(
        jsonEncode({'name': 'Teste', 'anonymous': true}),
        200,
      );
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileEditor(state: state, picker: picker),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Visualizar e alterar foto de perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tirar nova foto'));
    await tester.pumpAndSettle();
    expect(picker.source, ImageSource.camera);
    expect(uploaded, isFalse);
    expect(find.text('Selecione uma foto JPEG ou PNG.'), findsOneWidget);
  });

  testWidgets('sends email and password when changing a registered profile', (
    tester,
  ) async {
    Map<String, dynamic>? updated;
    final client = MockClient((request) async {
      if (request.method == 'PUT') {
        updated = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      return http.Response(
        jsonEncode({
          'name': 'Teste',
          'email': 'old@example.test',
          'anonymous': false,
        }),
        200,
      );
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProfileEditor(state: state)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar dados pessoais'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'new@example.test',
    );
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha atual'),
      'secret',
    );
    await tester.tap(find.text('Salvar dados'));
    await tester.pumpAndSettle();
    expect(updated, {
      'name': 'Teste',
      'email': 'new@example.test',
      'currentPassword': 'secret',
    });
    expect(find.text('Dados atualizados.'), findsOneWidget);
  });

  testWidgets('includes existing email when only the name changes', (
    tester,
  ) async {
    Map<String, dynamic>? updated;
    final client = MockClient((request) async {
      if (request.method == 'PUT') {
        updated = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      return http.Response(
        jsonEncode({
          'name': 'Teste',
          'email': 'old@example.test',
          'anonymous': false,
        }),
        200,
      );
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProfileEditor(state: state)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar dados pessoais'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome'),
      'Novo nome',
    );
    await tester.tap(find.text('Salvar dados'));
    await tester.pumpAndSettle();
    expect(updated, {'name': 'Novo nome', 'email': 'old@example.test'});
    expect(find.text('Editar dados pessoais'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, 'Nome'))
          .enabled,
      isFalse,
    );
  });

  testWidgets('requires editing and cancel restores the saved values', (
    tester,
  ) async {
    var updates = 0;
    final client = MockClient((request) async {
      if (request.method == 'PUT') updates++;
      return http.Response(
        jsonEncode({
          'name': 'Teste',
          'email': 'old@example.test',
          'anonymous': false,
        }),
        200,
      );
    });
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProfileEditor(state: state)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final name = find.widgetWithText(TextFormField, 'Nome');
    final email = find.widgetWithText(TextFormField, 'E-mail');
    expect(tester.widget<TextFormField>(name).enabled, isFalse);
    expect(tester.widget<TextFormField>(email).enabled, isFalse);
    expect(find.text('Escolher foto'), findsNothing);
    expect(find.text('Tirar foto'), findsNothing);
    await tester.tap(find.text('Editar dados pessoais'));
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Alterado');
    await tester.enterText(email, 'new@example.test');
    await tester.pump();
    await tester.tap(find.text('Cancelar edição'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(name).controller!.text, 'Teste');
    expect(
      tester.widget<TextFormField>(email).controller!.text,
      'old@example.test',
    );
    expect(tester.widget<TextFormField>(name).enabled, isFalse);
    expect(find.text('Senha atual'), findsNothing);
    expect(updates, 0);
  });
}
