import 'dart:convert';

import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/track/track_calculator.dart';
import 'package:correai_app/features/track/track_controller.dart';
import 'package:correai_app/features/track/track_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeTrackController extends TrackController {
  FakeTrackController() {
    status = TrackStatus.running;
  }

  @override
  double get km => 1;
  @override
  int get elapsedSeconds => 300;
  @override
  DateTime? get startedAt => DateTime(2026, 11, 27, 22);
  @override
  List<List<TrackPoint>> get segments => [
    [const TrackPoint(-23, -46, 5), const TrackPoint(-23.001, -46, 5)],
  ];
  @override
  void pause() {
    status = TrackStatus.paused;
    notifyListeners();
  }

  @override
  void finish() {}
  @override
  void discard() {}
  @override
  Future<TrackPoint?> previewLocation() async => null;
}

void main() {
  testWidgets('retries route upload without creating a duplicate activity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    var creates = 0;
    var uploads = 0;
    var saved = false;
    final startedAt = DateTime(2026, 11, 27, 22);
    final offset = startedAt.timeZoneOffset;
    final offsetSign = offset.isNegative ? '-' : '+';
    final offsetHours = offset.inHours.abs().toString().padLeft(2, '0');
    final offsetMinutes = (offset.inMinutes.abs() % 60).toString().padLeft(
      2,
      '0',
    );
    final expectedStartedAt =
        '${startedAt.toIso8601String()}$offsetSign$offsetHours:$offsetMinutes';
    Map<String, dynamic>? activityPayload;
    final client = MockClient((request) async {
      if (request.url.path == '/activities') {
        creates++;
        activityPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'id': 'activity-id'}), 200);
      }
      if (request.url.path == '/activities/activity-id/route') {
        uploads++;
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data;'),
        );
        expect(request.body, contains('<trkpt'));
        return uploads == 1 ? http.Response('', 500) : http.Response('', 204);
      }
      throw StateError('Unexpected path: ${request.url.path}');
    });
    final controller = FakeTrackController();
    addTearDown(controller.dispose);
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TrackScreen(
            state: state,
            controller: controller,
            isVisible: false,
            onSaved: () => saved = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    final saveButton = find.widgetWithText(FilledButton, 'Salvar atividade');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(saveButton).dy, lessThanOrEqualTo(592));
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Atividade salva, mas o percurso não foi enviado'),
      findsOneWidget,
    );
    expect(creates, 1);
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(creates, 1);
    expect(activityPayload!['startedAt'], expectedStartedAt);
    expect(uploads, 2);
    expect(saved, isTrue);
  });
}
