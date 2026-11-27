import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/photo.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/register/activity_photo_picker.dart';
import 'package:correai_app/features/register/register_screen.dart';
import 'package:correai_app/features/track/track_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';

import 'track_save_test.dart' show FakeTrackController;

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
);

class CameraPicker extends ImagePicker {
  CameraPicker({this.cancel = false, this.fail = false, Uint8List? bytes})
    : bytes = bytes ?? _png;

  bool cancel;
  final bool fail;
  final Uint8List bytes;
  ImageSource? source;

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
    expect(requestFullMetadata, isFalse);
    if (fail) throw PlatformException(code: 'camera_access_denied');
    return cancel ? null : XFile.fromData(bytes, name: 'moment.png');
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  if (find.text(label).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(label),
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _fillManual(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Distância (km)'),
    '5',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Duração (mm:ss ou h:mm:ss)'),
    '30:00',
  );
}

void main() {
  test(
    'accepts JPEG and PNG and rejects unsupported or oversized photos',
    () async {
      expect(
        (await PhotoAttachment.fromFile(XFile.fromData(_png))).contentType,
        'image/png',
      );
      expect(
        (await PhotoAttachment.fromFile(
          XFile.fromData(Uint8List.fromList([255, 216, 255, 1])),
        )).contentType,
        'image/jpeg',
      );
      await expectLater(
        PhotoAttachment.fromFile(XFile.fromData(Uint8List.fromList([1, 2, 3]))),
        throwsFormatException,
      );
      await expectLater(
        PhotoAttachment.fromFile(XFile.fromData(Uint8List(0))),
        throwsFormatException,
      );
      final atLimit = Uint8List(15 * 1024 * 1024);
      atLimit.setAll(0, [255, 216, 255]);
      expect(
        (await PhotoAttachment.fromFile(XFile.fromData(atLimit))).bytes.length,
        atLimit.length,
      );
      await expectLater(
        PhotoAttachment.fromFile(
          XFile.fromData(Uint8List(15 * 1024 * 1024 + 1)),
        ),
        throwsFormatException,
      );
    },
  );

  for (final mode in ['cancel', 'invalid', 'denied']) {
    testWidgets(
      'camera $mode preserves the activity without selecting a photo',
      (tester) async {
        final picker = CameraPicker(
          cancel: mode == 'cancel',
          fail: mode == 'denied',
          bytes: mode == 'invalid' ? Uint8List.fromList([1, 2, 3]) : null,
        );
        final busy = <bool>[];
        var selections = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ActivityPhotoPicker(
                photos: const [],
                enabled: true,
                picker: picker,
                onChanged: (_) => selections++,
                onBusyChanged: busy.add,
              ),
            ),
          ),
        );
        await _tap(tester, 'Tirar foto');
        expect(picker.source, ImageSource.camera);
        expect(selections, 0);
        expect(busy, [true, false]);
        if (mode == 'invalid') {
          expect(find.text('Selecione uma foto JPEG ou PNG.'), findsOneWidget);
        }
        if (mode == 'denied') {
          expect(
            find.text('Não foi possível tirar a foto. Tente novamente.'),
            findsOneWidget,
          );
        }
        expect(
          tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
          isNotNull,
        );
      },
    );
  }

  for (final mode in ['photo', 'none', 'removed', 'retry', 'skip']) {
    testWidgets(
      'manual registration handles $mode without duplicating activity',
      (tester) async {
        var creates = 0;
        var uploads = 0;
        final uploadPaths = <String>[];
        http.Request? photoRequest;
        var saved = false;
        final picker = CameraPicker();
        final client = MockClient((request) async {
          if (request.url.path == '/activities') {
            creates++;
            expect(request.method, 'POST');
            return http.Response(jsonEncode({'id': 'activity-id'}), 200);
          }
          if (request.url.path.startsWith('/activities/activity-id/photos/')) {
            uploads++;
            uploadPaths.add(request.url.path);
            photoRequest = request;
            if ((uploads == 2 && mode == 'retry') ||
                (uploads == 1 && mode == 'skip')) {
              return http.Response('', 500);
            }
            return http.Response('', 204);
          }
          throw StateError('Unexpected request: ${request.url}');
        });
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RegisterScreen(
                state: AppState(CorreAiRepository(ApiClient(client: client))),
                picker: picker,
                onSaved: () => saved = true,
              ),
            ),
          ),
        );
        await _fillManual(tester);
        if (mode != 'none') {
          await _tap(tester, 'Tirar foto');
          expect(picker.source, ImageSource.camera);
          expect(find.byType(Image), findsOneWidget);
          if (mode == 'removed') await _tap(tester, 'Remover foto');
          if (mode == 'retry') await _tap(tester, 'Tirar outra foto');
        }
        await _tap(tester, 'Salvar atividade');
        if (mode == 'retry' || mode == 'skip') {
          expect(saved, isFalse);
          expect(
            find.textContaining('Atividade salva, mas há fotos não enviadas'),
            findsOneWidget,
          );
          expect(
            tester.widget<PopScope>(find.byType(PopScope)).canPop,
            isFalse,
          );
          await _tap(
            tester,
            mode == 'retry'
                ? 'Tentar enviar fotos novamente'
                : 'Concluir sem fotos pendentes',
          );
        }
        expect(saved, isTrue);
        expect(creates, 1);
        if (photoRequest case final request?) {
          expect(request.method, 'PUT');
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data;'),
          );
          final body = latin1.decode(request.bodyBytes);
          expect(body, contains('name="file"; filename="photo.png"'));
          expect(body.toLowerCase(), contains('content-type: image/png'));
          expect(request.bodyBytes, containsAllInOrder(_png));
        }
        expect(
          uploads,
          mode == 'none' || mode == 'removed'
              ? 0
              : mode == 'retry'
              ? 3
              : 1,
        );
        if (mode == 'retry') {
          expect(uploadPaths[0], isNot(uploadPaths[1]));
          expect(uploadPaths[1], uploadPaths[2]);
        }
      },
    );
  }

  testWidgets('additional captures preserve previous photos and cancellation', (
    tester,
  ) async {
    final picker = CameraPicker();
    List<PhotoAttachment> photos = [];
    var selections = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return ActivityPhotoPicker(
                photos: photos,
                enabled: true,
                picker: picker,
                onChanged: (value) => setState(() {
                  photos = value;
                  selections++;
                }),
                onBusyChanged: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await _tap(tester, 'Tirar foto');
    expect(find.byType(Image), findsOneWidget);
    expect(selections, 1);
    picker.cancel = true;
    await _tap(tester, 'Tirar outra foto');
    expect(find.byType(Image), findsOneWidget);
    expect(selections, 1);
    picker.cancel = false;
    await _tap(tester, 'Tirar outra foto');
    expect(selections, 2);
    expect(photos, hasLength(2));
    expect(photos[0].id, isNot(photos[1].id));
    await tester.tap(find.text('Remover foto').first);
    await tester.pumpAndSettle();
    expect(photos, hasLength(1));
  });

  testWidgets('creation failure preserves the photo and does not upload it', (
    tester,
  ) async {
    var creates = 0;
    var photos = 0;
    var saved = false;
    final client = MockClient((request) async {
      if (request.url.path == '/activities') {
        creates++;
        return creates == 1
            ? http.Response('', 500)
            : http.Response(jsonEncode({'id': 'activity-id'}), 200);
      }
      photos++;
      return http.Response('', 204);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RegisterScreen(
            state: AppState(CorreAiRepository(ApiClient(client: client))),
            picker: CameraPicker(),
            onSaved: () => saved = true,
          ),
        ),
      ),
    );
    await _fillManual(tester);
    await _tap(tester, 'Tirar foto');
    await _tap(tester, 'Salvar atividade');
    expect(saved, isFalse);
    expect(photos, 0);
    expect(find.textContaining('Erro 500'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await _tap(tester, 'Salvar atividade');
    expect(creates, 2);
    expect(photos, 1);
    expect(saved, isTrue);
  });

  for (final mode in ['photo', 'route', 'skip']) {
    testWidgets('GPS handles $mode failure without duplicate uploads', (
      tester,
    ) async {
      var creates = 0;
      var routes = 0;
      var photos = 0;
      final uploadPaths = <String>[];
      var saved = false;
      final controller = FakeTrackController();
      addTearDown(controller.dispose);
      final client = MockClient((request) async {
        if (request.url.path.startsWith('/activities/activity-id/photos/')) {
          photos++;
          uploadPaths.add(request.url.path);
          return http.Response(
            '',
            (mode == 'photo' && photos == 2) || (mode == 'skip' && photos == 1)
                ? 500
                : 204,
          );
        }
        switch (request.url.path) {
          case '/activities':
            creates++;
            return http.Response(jsonEncode({'id': 'activity-id'}), 200);
          case '/activities/activity-id/route':
            routes++;
            if (mode == 'route' && routes == 1) return http.Response('', 500);
            return http.Response('', 204);
          default:
            throw StateError('Unexpected request: ${request.url}');
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TrackScreen(
              state: AppState(CorreAiRepository(ApiClient(client: client))),
              controller: controller,
              picker: CameraPicker(),
              isVisible: false,
              onSaved: () => saved = true,
            ),
          ),
        ),
      );
      await _tap(tester, 'Finalizar');
      await _tap(tester, 'Tirar foto');
      if (mode == 'photo') await _tap(tester, 'Tirar outra foto');
      await _tap(tester, 'Salvar atividade');
      expect(saved, isFalse);
      if (mode == 'route') {
        expect(
          find.textContaining('o percurso não foi enviado'),
          findsOneWidget,
        );
        expect(photos, 0);
        expect(
          find.text('Concluir sem percurso e fotos pendentes'),
          findsOneWidget,
        );
      } else {
        expect(find.textContaining('há fotos não enviadas'), findsOneWidget);
        expect(find.text('Concluir sem fotos pendentes'), findsOneWidget);
      }
      await _tap(
        tester,
        mode == 'skip' ? 'Concluir sem fotos pendentes' : 'Salvar atividade',
      );
      expect(creates, 1);
      expect(routes, mode == 'route' ? 2 : 1);
      expect(photos, mode == 'photo' ? 3 : 1);
      if (mode == 'photo') {
        expect(uploadPaths[0], isNot(uploadPaths[1]));
        expect(uploadPaths[1], uploadPaths[2]);
      }
      expect(saved, isTrue);
    });
  }
}
