import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';

class ActivityPhotoCarousel extends StatefulWidget {
  const ActivityPhotoCarousel({
    super.key,
    required this.state,
    required this.id,
  });

  final AppState state;
  final String id;

  @override
  State<ActivityPhotoCarousel> createState() => _ActivityPhotoCarouselState();
}

class _ActivityPhotoCarouselState extends State<ActivityPhotoCarousel> {
  final _controller = PageController(keepPage: false);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AsyncView<List<String>>(
    reloadOn: widget.state,
    load: () async {
      final ids = await widget.state.repository.activityPhotos(widget.id);
      _page = 0;
      return ids;
    },
    builder: (context, ids, _) => ids.isEmpty
        ? const Center(child: Text('Esta atividade não possui fotos.'))
        : Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: ids.length,
                  onPageChanged: (page) => setState(() => _page = page),
                  itemBuilder: (context, index) => AsyncView<Uint8List>(
                    key: ValueKey(ids[index]),
                    load: () => widget.state.repository.activityPhoto(
                      widget.id,
                      ids[index],
                    ),
                    builder: (context, bytes, _) => Image.memory(
                      bytes,
                      cacheWidth: 1200,
                      fit: BoxFit.contain,
                      semanticLabel:
                          'Foto ${index + 1} de ${ids.length} da atividade',
                      errorBuilder: (_, _, _) => const Center(
                        child: Text('Não foi possível exibir a foto.'),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Foto anterior',
                    onPressed: _page == 0
                        ? null
                        : () => _controller.previousPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                          ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('${_page + 1} / ${ids.length}'),
                  IconButton(
                    tooltip: 'Próxima foto',
                    onPressed: _page == ids.length - 1
                        ? null
                        : () => _controller.nextPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                          ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          ),
  );
}
