import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'track_calculator.dart';

const maxGpxBytes = 5 * 1024 * 1024;

Uint8List encodeGpx(List<List<TrackPoint>> segments) {
  final count = segments.fold<int>(
    0,
    (total, segment) => total + segment.length,
  );
  if (count < 2 || count > 100000) {
    throw const FormatException(
      'O percurso deve ter entre 2 e 100.000 pontos.',
    );
  }
  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element(
    'gpx',
    nest: () {
      builder.attribute('xmlns', 'http://www.topografix.com/GPX/1/1');
      builder.attribute('version', '1.1');
      builder.attribute('creator', 'CorreAI');
      builder.element(
        'trk',
        nest: () {
          for (final segment in segments) {
            if (segment.isEmpty) continue;
            builder.element(
              'trkseg',
              nest: () {
                for (final point in segment) {
                  builder.element(
                    'trkpt',
                    nest: () {
                      builder.attribute('lat', point.latitude.toString());
                      builder.attribute('lon', point.longitude.toString());
                      if (point.time != null) {
                        builder.element(
                          'time',
                          nest: point.time!.toUtc().toIso8601String(),
                        );
                      }
                    },
                  );
                }
              },
            );
          }
        },
      );
    },
  );
  final bytes = Uint8List.fromList(
    utf8.encode(builder.buildDocument().toXmlString()),
  );
  if (bytes.length > maxGpxBytes) {
    throw const FormatException('O percurso excede o limite de 5 MiB.');
  }
  return bytes;
}

List<List<TrackPoint>> decodeGpx(Uint8List bytes) {
  if (bytes.length > maxGpxBytes) {
    throw const FormatException('O percurso excede o limite de 5 MiB.');
  }
  final text = utf8.decode(bytes);
  if (text.toUpperCase().contains('<!DOCTYPE')) {
    throw const FormatException('Arquivo GPX inválido.');
  }
  final document = XmlDocument.parse(text);
  final root = document.rootElement;
  if (root.name.local != 'gpx' ||
      !{'1.0', '1.1'}.contains(root.getAttribute('version'))) {
    throw const FormatException('Arquivo GPX inválido.');
  }
  final segments = <List<TrackPoint>>[];
  for (final element in root.descendants.whereType<XmlElement>()) {
    if (element.name.local != 'trkseg' && element.name.local != 'rte') continue;
    final points = <TrackPoint>[];
    for (final point in element.childElements) {
      if (point.name.local != 'trkpt' && point.name.local != 'rtept') continue;
      final lat = double.tryParse(point.getAttribute('lat') ?? '');
      final lon = double.tryParse(point.getAttribute('lon') ?? '');
      if (lat == null ||
          lon == null ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat < -90 ||
          lat > 90 ||
          lon < -180 ||
          lon > 180) {
        throw const FormatException('Coordenadas inválidas no percurso.');
      }
      final timeText = point.getElement('time')?.innerText;
      DateTime? time;
      if (timeText != null) {
        if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(timeText.trim())) {
          throw const FormatException('Horário GPS sem fuso.');
        }
        time = DateTime.parse(timeText.trim()).toUtc();
      }
      points.add(TrackPoint(lat, lon, 0, time: time));
    }
    if (points.isNotEmpty) segments.add(points);
  }
  if (segments.isEmpty) {
    throw const FormatException('O percurso não contém pontos.');
  }
  return segments;
}
