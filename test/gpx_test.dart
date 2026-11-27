import 'dart:convert';
import 'dart:typed_data';

import 'package:correai_app/features/track/gpx.dart';
import 'package:correai_app/features/track/track_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('round trips UTC point times independently of device timezone', () {
    final start = DateTime.parse('2026-11-27T22:00:00-03:00');
    final encoded = encodeGpx([
      [
        TrackPoint(0, 0, 5, time: start),
        TrackPoint(0, .05, 5, time: start.add(const Duration(minutes: 20))),
      ],
    ]);
    expect(
      utf8.decode(encoded),
      contains('<time>2026-11-28T01:00:00.000Z</time>'),
    );
    final result = decodeGpx(encoded);
    expect(result.first.first.time, DateTime.utc(2026, 11, 28, 1));
    expect(
      result.first.last.time!.difference(result.first.first.time!),
      const Duration(minutes: 20),
    );
  });

  test('rejects point time without timezone instead of guessing', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        '<gpx version="1.1"><trk><trkseg><trkpt lat="0" lon="0">'
        '<time>2026-11-27T22:00:00</time></trkpt><trkpt lat="0" lon="0.05"/>'
        '</trkseg></trk></gpx>',
      ),
    );
    expect(() => decodeGpx(bytes), throwsFormatException);
  });

  test('round trips points and preserves pauses', () {
    final points = [
      [const TrackPoint(-23, -46, 5), const TrackPoint(-23.001, -46, 5)],
      [const TrackPoint(-23.1, -46, 5), const TrackPoint(-23.101, -46, 5)],
    ];
    final encoded = encodeGpx(points);
    expect(
      utf8.decode(encoded),
      contains('xmlns="http://www.topografix.com/GPX/1/1"'),
    );
    final result = decodeGpx(encoded);
    expect(result.map((segment) => segment.length), [2, 2]);
    expect(result[1].first.latitude, -23.1);
  });

  test('rejects invalid coordinates and GPX without enough points', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        '<gpx version="1.1"><trk><trkseg><trkpt lat="999" lon="0"/></trkseg></trk></gpx>',
      ),
    );
    expect(() => decodeGpx(bytes), throwsFormatException);
    expect(
      () => encodeGpx([
        [const TrackPoint(0, 0, 0)],
      ]),
      throwsFormatException,
    );
  });
}
