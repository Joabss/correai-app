import 'package:correai_app/core/api_client.dart';
import 'package:correai_app/core/app_state.dart';
import 'package:correai_app/core/repository.dart';
import 'package:correai_app/features/history/activity_route_screen.dart';
import 'package:correai_app/features/track/gpx.dart';
import 'package:correai_app/features/track/track_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('loads and displays the saved route', (tester) async {
    final gpx = encodeGpx([
      [const TrackPoint(-23, -46, 5), const TrackPoint(-23.001, -46, 5)],
    ]);
    final client = MockClient(
      (request) async => request.url.path.endsWith('/photos')
          ? http.Response('[]', 200)
          : http.Response.bytes(gpx, 200),
    );
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: ActivityRouteScreen(state: state, id: 'id'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final lines = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(lines.polylines.single.points, hasLength(2));
  });

  testWidgets('reports when an existing activity has no route', (tester) async {
    final client = MockClient(
      (request) async => request.url.path.endsWith('/route')
          ? http.Response('', 404)
          : request.url.path.endsWith('/photos')
          ? http.Response('[]', 200)
          : http.Response('{}', 200),
    );
    final state = AppState(CorreAiRepository(ApiClient(client: client)));
    await tester.pumpWidget(
      MaterialApp(
        home: ActivityRouteScreen(state: state, id: 'id'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Esta atividade não possui percurso.'), findsOneWidget);
  });
}
