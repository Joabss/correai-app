import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../models/models.dart';
import 'achievement_badge.dart';

/// "Conquistas" tab: full badge catalog with unlocked state, independent from challenges.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Achievement>>(
      reloadOn: state,
      load: state.repository.achievements,
      builder: (context, achievements, refresh) {
        final unlockedCount = achievements.where((a) => a.unlocked).length;
        return RefreshIndicator(
          onRefresh: () async {
            await refresh();
            state.dataChanged();
          },
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: achievements.length + 1,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) {
              if (index == 0) {
                return GridTile(
                  child: Center(
                    child: Text(
                      '$unlockedCount/${achievements.length}\nconquistadas',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                );
              }
              final achievement = achievements[index - 1];
              return _AchievementTile(achievement: achievement);
            },
          ),
        );
      },
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showDetails(context),
      borderRadius: BorderRadius.circular(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AchievementBadge(achievement: achievement, size: 64),
          const SizedBox(height: 6),
          Text(
            achievement.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final unlockedAt = achievement.unlockedAt;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(achievement.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AchievementBadge(achievement: achievement, size: 96),
            const SizedBox(height: 12),
            Text(achievement.description),
            if (achievement.unlocked && unlockedAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Conquistada em '
                '${unlockedAt.day.toString().padLeft(2, '0')}/'
                '${unlockedAt.month.toString().padLeft(2, '0')}/'
                '${unlockedAt.year}',
                style: Theme.of(ctx).textTheme.labelMedium,
              ),
            ] else if (!achievement.unlocked) ...[
              const SizedBox(height: 8),
              Text(
                'Ainda bloqueada',
                style: Theme.of(ctx).textTheme.labelMedium,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}
