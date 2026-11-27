import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'track_calculator.dart';

class TrackMap extends StatelessWidget {
  const TrackMap({
    super.key,
    required this.segments,
    this.preview,
    this.fitRoute = false,
  });

  final List<List<TrackPoint>> segments;
  final TrackPoint? preview;
  final bool fitRoute;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty && preview == null) {
      return const ColoredBox(
        color: Color(0xffeeeeee),
        child: Center(
          child: Text('Aguardando localização para mostrar o mapa.'),
        ),
      );
    }
    return _ActiveTrackMap(
      segments: segments,
      preview: preview,
      fitRoute: fitRoute,
    );
  }
}

class _ActiveTrackMap extends StatefulWidget {
  const _ActiveTrackMap({
    required this.segments,
    required this.preview,
    required this.fitRoute,
  });

  final List<List<TrackPoint>> segments;
  final TrackPoint? preview;
  final bool fitRoute;

  @override
  State<_ActiveTrackMap> createState() => _ActiveTrackMapState();
}

class _ActiveTrackMapState extends State<_ActiveTrackMap> {
  final _mapController = MapController();
  final _tileProvider = NetworkTileProvider();
  bool _ready = false;
  bool _follow = true;
  bool _tileError = false;

  TrackPoint get _lastPoint =>
      widget.segments.isEmpty ? widget.preview! : widget.segments.last.last;
  LatLng get _lastLocation => LatLng(_lastPoint.latitude, _lastPoint.longitude);

  @override
  void didUpdateWidget(covariant _ActiveTrackMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPoint = oldWidget.segments.isEmpty
        ? oldWidget.preview
        : oldWidget.segments.last.last;
    if (!identical(oldPoint, _lastPoint) && _follow && _ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _follow && _ready) {
          _mapController.move(_lastLocation, _mapController.camera.zoom);
        }
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _openAttribution() async {
    try {
      if (await launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
      )) {
        return;
      }
    } on Exception {
      // The message below also covers platforms without a browser.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir os créditos do mapa.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = [
      for (final segment in widget.segments)
        for (final point in segment) LatLng(point.latitude, point.longitude),
    ];
    final canFit =
        widget.fitRoute &&
        points.any(
          (point) =>
              point.latitude != points.first.latitude ||
              point.longitude != points.first.longitude,
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _lastLocation,
              initialZoom: 16,
              initialCameraFit: canFit
                  ? CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.all(32),
                      maxZoom: 16,
                    )
                  : null,
              onMapReady: () => _ready = true,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && _follow) setState(() => _follow = false);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.correai.correai_app',
                tileProvider: _tileProvider,
                errorTileCallback: (_, _, _) {
                  if (mounted && !_tileError) setState(() => _tileError = true);
                },
              ),
              PolylineLayer(
                polylines: [
                  for (final segment in widget.segments)
                    if (segment.length > 1)
                      Polyline(
                        points: [
                          for (final point in segment)
                            LatLng(point.latitude, point.longitude),
                        ],
                        strokeWidth: 5,
                        color: Colors.deepOrange,
                      ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _lastLocation,
                    child: Icon(
                      Icons.location_on,
                      color: Theme.of(context).colorScheme.primary,
                      size: 36,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_tileError)
            const Positioned(
              top: 58,
              left: 8,
              right: 56,
              child: Material(
                color: Colors.white,
                child: Text('Algumas imagens do mapa não carregaram.'),
              ),
            ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              child: IconButton(
                tooltip: 'Centralizar na localização',
                onPressed: () {
                  setState(() => _follow = true);
                  if (_ready) {
                    _mapController.move(
                      _lastLocation,
                      _mapController.camera.zoom,
                    );
                  }
                },
                icon: const Icon(Icons.my_location),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Material(
              color: Colors.white,
              child: InkWell(
                onTap: _openAttribution,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 11, color: Colors.black),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
