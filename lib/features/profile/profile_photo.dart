import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../core/photo.dart';

class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({
    super.key,
    required this.state,
    this.picker,
    this.enabled = true,
  });

  final AppState state;
  final ImagePicker? picker;
  final bool enabled;

  @override
  Widget build(BuildContext context) => AsyncView<Uint8List?>(
    load: state.repository.profilePhoto,
    reloadOn: state,
    builder: (context, photo, _) => Center(
      child: IconButton(
        tooltip: 'Visualizar e alterar foto de perfil',
        onPressed: !enabled
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _ProfilePhotoViewer(
                    state: state,
                    photo: photo,
                    picker: picker,
                  ),
                ),
              ),
        icon: CircleAvatar(
          radius: 40,
          child: photo == null
              ? const Icon(
                  Icons.person,
                  size: 40,
                  semanticLabel: 'Sem foto de perfil',
                )
              : ClipOval(
                  child: Image.memory(
                    photo,
                    cacheWidth: 160,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    semanticLabel: 'Foto de perfil',
                    errorBuilder: (_, _, _) => const Text('Foto inválida'),
                  ),
                ),
        ),
      ),
    ),
  );
}

class _ProfilePhotoViewer extends StatefulWidget {
  const _ProfilePhotoViewer({
    required this.state,
    required this.photo,
    this.picker,
  });

  final AppState state;
  final Uint8List? photo;
  final ImagePicker? picker;

  @override
  State<_ProfilePhotoViewer> createState() => _ProfilePhotoViewerState();
}

class _ProfilePhotoViewerState extends State<_ProfilePhotoViewer> {
  late Uint8List? _photo = widget.photo;
  bool _saving = false;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final file = await (widget.picker ?? ImagePicker()).pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final photo = await PhotoAttachment.fromFile(file);
      await widget.state.repository.saveProfilePhoto(
        photo.bytes,
        photo.contentType,
      );
      widget.state.dataChanged();
      if (mounted) {
        setState(() => _photo = photo.bytes);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Foto atualizada.')));
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _error = 'Não foi possível atualizar a foto: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Foto de perfil')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _photo == null
                  ? const Center(
                      child: Text('Você ainda não possui foto de perfil.'),
                    )
                  : InteractiveViewer(
                      child: Center(
                        child: Image.memory(
                          _photo!,
                          cacheWidth: 1600,
                          fit: BoxFit.contain,
                          semanticLabel: 'Foto de perfil ampliada',
                          errorBuilder: (_, _, _) =>
                              const Text('Não foi possível exibir a foto.'),
                        ),
                      ),
                    ),
            ),
            if (_saving) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Wrap(
              spacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Tirar nova foto'),
                ),
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Escolher da galeria'),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('A foto é atualizada imediatamente após a seleção.'),
            ),
          ],
        ),
      ),
    ),
  );
}
