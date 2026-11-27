import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/photo.dart';
import '../../core/async_view.dart';
import '../../models/models.dart';
import 'activity_photo_picker.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.state,
    required this.onSaved,
    this.picker,
    this.activity,
  });

  final AppState state;
  final VoidCallback onSaved;
  final ImagePicker? picker;
  final Activity? activity;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _distance = TextEditingController();
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  ActivityType _type = ActivityType.run;
  String? _training;
  String? _effort;
  bool _saving = false;
  bool _capturing = false;
  List<PhotoAttachment> _photos = [];
  final _uploadedPhotos = <String>{};
  String? _activityId;
  String? _error;
  bool _allowPop = false;
  List<String> _existingPhotos = [];
  final _removedPhotos = <String>{};
  bool _loadingPhotos = false;
  String? _photoLoadError;

  bool get _editable => !_saving && !_capturing && _activityId == null;

  @override
  void initState() {
    super.initState();
    if (widget.activity case final activity?) {
      _type = activity.type;
      _distance.text = activity.distanceKm.toString();
      _duration.text = formatDuration(activity.durationSeconds);
      _training = activity.trainingType;
      _effort = activity.perceivedEffort;
      _notes.text = activity.notes ?? '';
      _loadPhotos();
    }
  }

  Future<void> _loadPhotos() async {
    setState(() {
      _loadingPhotos = true;
      _photoLoadError = null;
    });
    try {
      final photos = await widget.state.repository.activityPhotos(
        widget.activity!.id,
      );
      if (mounted) setState(() => _existingPhotos = photos);
    } on Exception catch (error) {
      if (mounted) setState(() => _photoLoadError = '$error');
    } finally {
      if (mounted) setState(() => _loadingPhotos = false);
    }
  }

  Future<void> _removePhoto(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar foto?'),
        content: const Text('A foto será apagada ao salvar as alterações.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Manter foto'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apagar foto'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) setState(() => _removedPhotos.add(id));
  }

  @override
  void dispose() {
    _distance.dispose();
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_activityId == null && !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final activity = widget.activity;
      if (_activityId == null && activity != null) {
        await widget.state.repository.updateActivity(
          id: activity.id,
          type: _type,
          distanceKm: double.parse(_distance.text.replaceAll(',', '.')),
          durationSeconds: parseDuration(_duration.text)!,
          trainingType: _training,
          perceivedEffort: _effort,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        );
        _activityId = activity.id;
        widget.state.dataChanged();
      }
      for (final id in _removedPhotos.toList()) {
        await widget.state.repository.deleteActivityPhoto(_activityId!, id);
        _removedPhotos.remove(id);
        _existingPhotos.remove(id);
        widget.state.dataChanged();
      }
      if (_activityId == null) {
        _activityId = await widget.state.repository.createActivity(
          type: _type,
          distanceKm: double.parse(_distance.text.replaceAll(',', '.')),
          durationSeconds: parseDuration(_duration.text)!,
          startedAt: DateTime.now(),
          trainingType: _training,
          perceivedEffort: _effort,
          notes: _notes.text.trim(),
        );
        widget.state.dataChanged();
      }
      for (final photo in _photos) {
        if (_uploadedPhotos.contains(photo.id)) continue;
        await widget.state.repository.saveActivityPhoto(
          _activityId!,
          photo.bytes,
          photo.contentType,
          photoId: photo.id,
        );
        _uploadedPhotos.add(photo.id);
        if (widget.activity != null) widget.state.dataChanged();
      }
      if (!mounted) return;
      _complete();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = _activityId == null
              ? '$e'
              : widget.activity != null
              ? 'Atividade salva, mas há alterações de fotos pendentes: $e'
              : 'Atividade salva, mas há fotos não enviadas: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _complete() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _distance.clear();
      _duration.clear();
      _notes.clear();
      setState(() {
        _training = null;
        _effort = null;
        _photos = [];
        _uploadedPhotos.clear();
        _activityId = null;
        _error = null;
        _removedPhotos.clear();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.activity == null
                  ? 'Atividade registrada!'
                  : 'Atividade atualizada!',
            ),
          ),
        );
      }
      widget.onSaved();
      if (mounted) setState(() => _allowPop = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop || (!_saving && !_capturing && _activityId == null),
      child: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: [
            SegmentedButton<ActivityType>(
              segments: [
                for (final t in ActivityType.values)
                  ButtonSegment(value: t, label: Text(t.label)),
              ],
              selected: {_type},
              onSelectionChanged: _editable
                  ? (s) => setState(() => _type = s.first)
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _distance,
              enabled: _editable,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Distância (km)',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || !n.isFinite || n < 0.01
                    ? 'Informe uma distância válida'
                    : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _duration,
              enabled: _editable,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(
                labelText: 'Duração (mm:ss ou h:mm:ss)',
                border: OutlineInputBorder(),
              ),
              validator: (v) => parseDuration(v ?? '') == null
                  ? 'Use o formato 45:30 ou 1:05:30'
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _training,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Tipo de treino',
                border: OutlineInputBorder(),
              ),
              items: [
                if (widget.activity != null)
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Sem tipo de treino'),
                  ),
                for (final e in trainingTypes.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: _editable
                  ? (v) => setState(() => _training = v)
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _effort,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Esforço percebido',
                border: OutlineInputBorder(),
              ),
              items: [
                if (widget.activity != null)
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Sem esforço informado'),
                  ),
                for (final e in efforts.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: _editable ? (v) => setState(() => _effort = v) : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notes,
              enabled: _editable,
              maxLength: widget.activity == null ? null : 255,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notas',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            if (widget.activity != null) ...[
              Text(
                'Fotos da atividade',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_loadingPhotos) const LinearProgressIndicator(),
              if (_photoLoadError != null) ...[
                Text(_photoLoadError!),
                TextButton(
                  onPressed: _loadPhotos,
                  child: const Text('Tentar carregar fotos novamente'),
                ),
              ],
              if (_existingPhotos.isNotEmpty)
                SizedBox(
                  height: 224,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final id in _existingPhotos)
                        SizedBox(
                          width: 200,
                          child: Column(
                            children: [
                              SizedBox(
                                height: 160,
                                child: _removedPhotos.contains(id)
                                    ? const Center(
                                        child: Text('Foto marcada para apagar'),
                                      )
                                    : SingleChildScrollView(
                                        child: AsyncView<Uint8List>(
                                          load: () => widget.state.repository
                                              .activityPhoto(
                                                widget.activity!.id,
                                                id,
                                              ),
                                          builder: (context, bytes, _) =>
                                              Image.memory(
                                                bytes,
                                                cacheWidth: 384,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, _, _) =>
                                                    const Text(
                                                      'Não foi possível exibir a foto.',
                                                    ),
                                              ),
                                        ),
                                      ),
                              ),
                              TextButton(
                                onPressed: !_editable
                                    ? null
                                    : () {
                                        if (_removedPhotos.contains(id)) {
                                          setState(
                                            () => _removedPhotos.remove(id),
                                          );
                                        } else {
                                          _removePhoto(id);
                                        }
                                      },
                                child: Text(
                                  _removedPhotos.contains(id)
                                      ? 'Desfazer remoção'
                                      : 'Apagar foto',
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            ActivityPhotoPicker(
              photos: _photos,
              enabled: _editable,
              picker: widget.picker,
              onChanged: (photos) => setState(() => _photos = photos),
              onBusyChanged: (busy) => setState(() => _capturing = busy),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving || _capturing || _loadingPhotos ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(
                _activityId != null
                    ? widget.activity != null
                          ? 'Tentar salvar fotos novamente'
                          : 'Tentar enviar fotos novamente'
                    : widget.activity != null
                    ? 'Salvar alterações'
                    : 'Salvar atividade',
              ),
            ),
            if (_activityId != null)
              TextButton(
                onPressed: _saving ? null : _complete,
                child: const Text('Concluir sem fotos pendentes'),
              ),
          ],
        ),
      ),
    );
  }
}
