import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/track/track_controller.dart';
import 'package:correai_app/features/track/track_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'track_save_test.dart' show FakeTrackController;

class CancelTrackController extends FakeTrackController {
  var discarded = false;
  var resumed = false;

  @override
  void discard() {
    discarded = true;
    status = TrackStatus.idle;
    notifyListeners();
  }

  @override
  void resume() {
    resumed = true;
    status = TrackStatus.running;
    notifyListeners();
  }
}

void main() {
  test('discard clears recording state', () {
    final controller = TrackController()..status = TrackStatus.running;
    addTearDown(controller.dispose);
    controller.discard();
    expect(controller.status, TrackStatus.idle);
    expect(controller.elapsedSeconds, 0);
    expect(controller.km, 0);
    expect(controller.startedAt, isNull);
    expect(controller.segments, isEmpty);
  });

  for (final status in [TrackStatus.running, TrackStatus.paused]) {
    for (final confirm in [true, false]) {
      testWidgets(
        'cancel from $status with confirmation $confirm does not save activity',
        (tester) async {
          final controller = CancelTrackController()..status = status;
          addTearDown(controller.dispose);
          var requests = 0;
          final state = AppState(
            CorreAiRepository(
              ApiClient(
                client: MockClient((request) async {
                  requests++;
                  return http.Response('{}', 200);
                }),
              ),
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: TrackScreen(
                  state: state,
                  controller: controller,
                  isVisible: false,
                  onSaved: () => fail('Unexpected save'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Cancelar gravação'));
          await tester.pumpAndSettle();
          expect(find.text('Cancelar gravação?'), findsOneWidget);
          expect(controller.status, TrackStatus.paused);
          await tester.tap(
            find.text(confirm ? 'Descartar gravação' : 'Manter gravação'),
          );
          await tester.pumpAndSettle();
          expect(controller.discarded, confirm);
          expect(controller.resumed, !confirm && status == TrackStatus.running);
          expect(controller.status, confirm ? TrackStatus.idle : status);
          expect(requests, 0);
          if (confirm) expect(find.text('Iniciar'), findsOneWidget);
        },
      );
    }
  }
}
