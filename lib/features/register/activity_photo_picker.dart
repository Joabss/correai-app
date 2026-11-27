import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/photo.dart';

class ActivityPhotoPicker extends StatefulWidget {
  const ActivityPhotoPicker({
    super.key,
    required this.photos,
    required this.enabled,
    required this.onChanged,
    required this.onBusyChanged,
    this.picker,
  });

  final List<PhotoAttachment> photos;
  final bool enabled;
  final ValueChanged<List<PhotoAttachment>> onChanged;
  final ValueChanged<bool> onBusyChanged;
  final ImagePicker? picker;

  @override
  State<ActivityPhotoPicker> createState() => _ActivityPhotoPickerState();
}

class _ActivityPhotoPickerState extends State<ActivityPhotoPicker> {
  bool _busy = false;
  String? _error;

  Future<void> _capture() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    widget.onBusyChanged(true);
    try {
      final file = await (widget.picker ?? ImagePicker()).pickImage(
        source: ImageSource.camera,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final photo = await PhotoAttachment.fromFile(file);
      if (mounted) widget.onChanged([...widget.photos, photo]);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível tirar a foto. Tente novamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.photos.isNotEmpty) ...[
        SizedBox(
          height: 208,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final photo in widget.photos)
                SizedBox(
                  width: 200,
                  child: Column(
                    children: [
                      Image.memory(
                        photo.bytes,
                        cacheWidth: 384,
                        height: 160,
                        width: 192,
                        fit: BoxFit.contain,
                        semanticLabel: 'Foto da atividade',
                        errorBuilder: (_, _, _) => const SizedBox(
                          height: 160,
                          child: Text('Não foi possível exibir a foto.'),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.enabled && !_busy
                            ? () => widget.onChanged([
                                for (final item in widget.photos)
                                  if (item.id != photo.id) item,
                              ])
                            : null,
                        child: const Text('Remover foto'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      OutlinedButton.icon(
        onPressed: widget.enabled && !_busy ? _capture : null,
        icon: const Icon(Icons.camera_alt_outlined),
        label: Text(widget.photos.isEmpty ? 'Tirar foto' : 'Tirar outra foto'),
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_error != null)
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      const Text('Fotos opcionais. Serão enviadas ao salvar a atividade.'),
    ],
  );
}
