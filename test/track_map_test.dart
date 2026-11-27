import 'package:correai_app/features/track/track_calculator.dart';
import 'package:correai_app/features/track/track_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows a waiting message until a location is available', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(height: 300, child: TrackMap(segments: [])),
      ),
    );
    expect(
      find.text('Aguardando localização para mostrar o mapa.'),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('shows the map from a preview without recording a route', (
    tester,
  ) async {
    const preview = TrackPoint(-23, -46, 5);
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          height: 300,
          child: TrackMap(segments: [], preview: preview),
        ),
      ),
    );
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(
      tester.widget<PolylineLayer>(find.byType(PolylineLayer)).polylines,
      isEmpty,
    );
    expect(
      tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers
          .single
          .point
          .latitude,
      preview.latitude,
    );
  });

  testWidgets('shows separate recorded segments and the latest location', (
    tester,
  ) async {
    const first = TrackPoint(-23, -46, 5);
    const second = TrackPoint(-23.001, -46, 5);
    const resumed = TrackPoint(-23.01, -46, 5);
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          height: 300,
          child: TrackMap(
            segments: [
              [first, second],
              [resumed],
            ],
          ),
        ),
      ),
    );
    final lines = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(lines.polylines, hasLength(1));
    expect(lines.polylines.single.points, hasLength(2));
    final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(markers.markers.single.point.latitude, resumed.latitude);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

    const next = TrackPoint(-23.011, -46, 5);
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          height: 300,
          child: TrackMap(
            segments: [
              [first, second],
              [resumed, next],
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final updatedLines = tester.widget<PolylineLayer>(
      find.byType(PolylineLayer),
    );
    expect(updatedLines.polylines.map((line) => line.points.length), [2, 2]);
    final updatedMarkers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(updatedMarkers.markers.single.point.latitude, next.latitude);
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.mapController!.camera.center.latitude, next.latitude);
  });
}
