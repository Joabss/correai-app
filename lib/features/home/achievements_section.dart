import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../core/format.dart';
import '../../models/models.dart';

/// Personal records section shown on the home tab. Challenge badges were moved to the
/// independent "Conquistas" tab (see `features/achievements`).
class AchievementsSection extends StatelessWidget {
  const AchievementsSection({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => AsyncView<List<PersonalRecord>>(
    reloadOn: state,
    load: state.repository.personalRecords,
    builder: (context, records, _) => Card(
      child: ExpansionTile(
        initiallyExpanded: true,
        title: const Text('Recordes pessoais'),
        subtitle: const Text('Melhores trechos GPS • 5 km a maratona'),
        leading: const Icon(Icons.emoji_events_outlined),
        children: [
          for (final record in records) _RecordRow(record: record),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              'Um melhor trecho por atividade e distância, sem atravessar pausas. '
              'Percursos antigos sem horários não participam.',
            ),
          ),
        ],
      ),
    ),
  );
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});

  final PersonalRecord record;

  static const _colors = [
    Color(0xFFD4AF37),
    Color(0xFF9EA7AD),
    Color(0xFFB87333),
  ];
  static const _names = ['Ouro', 'Prata', 'Bronze'];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(record.label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Semantics(
                  label: '${record.label}, ${_names[i]}',
                  child: Column(
                    children: [
                      Icon(Icons.military_tech, color: _colors[i], size: 24),
                      Text(
                        _names[i],
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(
                        i < record.efforts.length
                            ? formatDuration(
                                record.efforts[i].durationSeconds.round(),
                              )
                            : '—',
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
