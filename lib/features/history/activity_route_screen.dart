import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../track/gpx.dart';
import '../track/track_calculator.dart';
import '../track/track_map.dart';
import 'activity_photo_carousel.dart';
import '../register/register_screen.dart';
import '../../models/models.dart';

class ActivityRouteScreen extends StatelessWidget {
  const ActivityRouteScreen({super.key, required this.state, required this.id});

  final AppState state;
  final String id;

  Future<List<List<TrackPoint>>?> _load() async {
    final bytes = await state.repository.activityRoute(id);
    if (bytes == null) return null;
    try {
      return decodeGpx(bytes);
    } on Exception {
      throw const FormatException('Não foi possível ler o percurso GPX.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detalhes da atividade'),
      actions: [
        IconButton(
          tooltip: 'Editar atividade',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                appBar: AppBar(title: const Text('Editar atividade')),
                body: AsyncView<Activity>(
                  load: () => state.repository.activity(id),
                  builder: (context, activity, _) => RegisterScreen(
                    state: state,
                    activity: activity,
                    onSaved: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(
              height: 280,
              child: ActivityPhotoCarousel(state: state, id: id),
            ),
            const Divider(height: 1),
            SizedBox(
              height: (constraints.maxHeight - 281).clamp(
                260.0,
                double.infinity,
              ),
              child: AsyncView<List<List<TrackPoint>>?>(
                load: _load,
                builder: (context, segments, _) => segments == null
                    ? const Center(
                        child: Text('Esta atividade não possui percurso.'),
                      )
                    : TrackMap(segments: segments, fitRoute: true),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
