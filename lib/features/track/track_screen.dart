import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/photo.dart';
import '../../models/models.dart';
import '../register/activity_photo_picker.dart';
import 'track_calculator.dart';
import 'track_controller.dart';
import 'gpx.dart';
import 'track_map.dart';

class TrackScreen extends StatefulWidget {
  const TrackScreen({
    super.key,
    required this.state,
    required this.controller,
    required this.onSaved,
    required this.isVisible,
    this.picker,
  });

  final AppState state;
  final TrackController controller;
  final VoidCallback onSaved;
  final bool isVisible;
  final ImagePicker? picker;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  TrackController get c => widget.controller;
  TrackPoint? _preview;
  bool _loadingPreview = false;

  @override
  void initState() {
    super.initState();
    if (widget.isVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isVisible) _loadPreview();
      });
    }
  }

  @override
  void didUpdateWidget(covariant TrackScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible && c.segments.isEmpty) {
      _loadPreview();
    }
  }

  Future<void> _loadPreview() async {
    if (_loadingPreview) return;
    _loadingPreview = true;
    final location = await c.previewLocation();
    if (mounted) setState(() => _preview = location);
    _loadingPreview = false;
  }

  Future<void> _finish() async {
    c.pause();
    if (c.km < 0.01 || c.elapsedSeconds < 1) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Atividade muito curta'),
          content: const Text('Nenhuma distância foi registrada. Descartar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Continuar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Descartar'),
            ),
          ],
        ),
      );
      if (discard == true) {
        c.discard();
        _loadPreview();
      } else {
        c.resume();
      }

      return;
    }
    c.finish();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) =>
          _SaveSheet(state: widget.state, controller: c, picker: widget.picker),
    );
    if (saved == true) {
      c.discard();
      _loadPreview();
      widget.onSaved();
    } else {
      c.resume();
    }
  }

  Future<void> _cancel() async {
    final wasRunning = c.status == TrackStatus.running;
    c.pause();
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar gravação?'),
        content: const Text(
          'O tempo e o percurso serão descartados. Nenhuma atividade será salva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Manter gravação'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar gravação'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (discard == true) {
      c.discard();
      _loadPreview();
    } else if (wasRunning) {
      c.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final valueStyle = Theme.of(context).textTheme.headlineSmall;
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Expanded(
                child: TrackMap(segments: c.segments, preview: _preview),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          formatDuration(c.elapsedSeconds),
                          style: valueStyle,
                        ),
                        const Text('tempo'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(c.km.toStringAsFixed(2), style: valueStyle),
                        const Text('km'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(formatPace(c.paceSeconds), style: valueStyle),
                        const Text('pace (min/km)'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (c.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    c.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (c.error != null && c.segments.isEmpty)
                TextButton(
                  onPressed: _loadPreview,
                  child: const Text('Tentar localizar novamente'),
                ),
              _buttons(),
            ],
          ),
        );
      },
    );
  }

  Widget _buttons() {
    switch (c.status) {
      case TrackStatus.idle:
        return FilledButton.icon(
          onPressed: c.start,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Iniciar'),
        );
      case TrackStatus.running:
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            OutlinedButton.icon(
              onPressed: c.pause,
              icon: const Icon(Icons.pause),
              label: const Text('Pausar'),
            ),
            FilledButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.stop),
              label: const Text('Finalizar'),
            ),
            TextButton(
              onPressed: _cancel,
              child: const Text('Cancelar gravação'),
            ),
          ],
        );
      case TrackStatus.paused:
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            OutlinedButton.icon(
              onPressed: c.resume,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Retomar'),
            ),
            FilledButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.stop),
              label: const Text('Finalizar'),
            ),
            TextButton(
              onPressed: _cancel,
              child: const Text('Cancelar gravação'),
            ),
          ],
        );
    }
  }
}

class _SaveSheet extends StatefulWidget {
  const _SaveSheet({
    required this.state,
    required this.controller,
    this.picker,
  });

  final AppState state;
  final TrackController controller;
  final ImagePicker? picker;

  @override
  State<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<_SaveSheet> {
  ActivityType _type = ActivityType.run;
  String? _training;
  String? _effort;
  bool _saving = false;
  String? _error;
  String? _activityId;
  bool _allowPop = false;
  bool _capturing = false;
  bool _routeUploaded = false;
  final _uploadedPhotos = <String>{};
  List<PhotoAttachment> _photos = [];

  void _close(bool saved) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, saved);
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final route = encodeGpx(widget.controller.segments);
      if (_activityId == null) {
        _activityId = await widget.state.repository.createActivity(
          type: _type,
          distanceKm: double.parse(widget.controller.km.toStringAsFixed(2)),
          durationSeconds: widget.controller.elapsedSeconds,
          startedAt: widget.controller.startedAt,
          trainingType: _training,
          perceivedEffort: _effort,
        );
        widget.state.dataChanged();
      }
      if (!_routeUploaded) {
        await widget.state.repository.saveActivityRoute(_activityId!, route);
        _routeUploaded = true;
      }
      for (final photo in _photos) {
        if (!_uploadedPhotos.contains(photo.id)) {
          await widget.state.repository.saveActivityPhoto(
            _activityId!,
            photo.bytes,
            photo.contentType,
            photoId: photo.id,
          );
          _uploadedPhotos.add(photo.id);
        }
      }
      if (mounted) _close(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _activityId == null
              ? '$e'
              : !_routeUploaded
              ? 'Atividade salva, mas o percurso não foi enviado: $e'
              : 'Atividade salva, mas há fotos não enviadas: $e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final media = MediaQuery.of(context);
    return PopScope(
      canPop: _allowPop || (!_saving && !_capturing && _activityId == null),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          24 +
              (media.viewInsets.bottom > media.viewPadding.bottom
                  ? media.viewInsets.bottom
                  : media.viewPadding.bottom),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${c.km.toStringAsFixed(2)} km em ${formatDuration(c.elapsedSeconds)}',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SegmentedButton<ActivityType>(
                segments: [
                  for (final t in ActivityType.values)
                    ButtonSegment(value: t, label: Text(t.label)),
                ],
                selected: {_type},
                onSelectionChanged:
                    _activityId == null && !_saving && !_capturing
                    ? (s) => setState(() => _type = s.first)
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _training,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Tipo de treino',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final e in trainingTypes.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: _activityId == null && !_saving && !_capturing
                    ? (v) => setState(() => _training = v)
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _effort,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Esforço percebido',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final e in efforts.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: _activityId == null && !_saving && !_capturing
                    ? (v) => setState(() => _effort = v)
                    : null,
              ),
              const SizedBox(height: 12),
              ActivityPhotoPicker(
                photos: _photos,
                enabled: _activityId == null && !_saving && !_capturing,
                picker: widget.picker,
                onChanged: (photos) => setState(() => _photos = photos),
                onBusyChanged: (busy) => setState(() => _capturing = busy),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving || _capturing ? null : _save,
                child: const Text('Salvar atividade'),
              ),
              TextButton(
                onPressed: _saving || _capturing
                    ? null
                    : () => _close(_activityId != null),
                child: Text(
                  _activityId == null
                      ? 'Voltar'
                      : _routeUploaded
                      ? 'Concluir sem fotos pendentes'
                      : 'Concluir sem percurso${_photos.isNotEmpty ? ' e fotos pendentes' : ''}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
