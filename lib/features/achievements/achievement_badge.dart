import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/models.dart';
import 'achievement_catalog.dart';

/// Grayscale filter applied to badges that are still locked.
const ColorFilter _lockedFilter = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 0.55, 0,
]);

/// Shows a single achievement badge, grayed out with a lock icon when locked.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({super.key, required this.achievement, this.size = 72});

  final Achievement achievement;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget svg = SvgPicture.asset(
      badgeAsset(achievement.code),
      width: size,
      height: size,
    );
    if (!achievement.unlocked) {
      svg = ColorFiltered(colorFilter: _lockedFilter, child: svg);
    }
    return Semantics(
      label:
          '${achievement.name}${achievement.unlocked ? '' : ' (bloqueada)'}',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            svg,
            if (!achievement.unlocked)
              Positioned(
                right: size * 0.08,
                bottom: size * 0.08,
                child: CircleAvatar(
                  radius: size * 0.14,
                  backgroundColor: Colors.black87,
                  child: Icon(
                    Icons.lock,
                    size: size * 0.16,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Celebration dialog shown when a badge is newly unlocked.
Future<void> showAchievementUnlocked(
  BuildContext context,
  Achievement achievement,
) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Conquista desbloqueada!', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.3, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
            child: AchievementBadge(achievement: achievement, size: 140),
          ),
          const SizedBox(height: 16),
          Text(achievement.name, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(achievement.description, textAlign: TextAlign.center),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Bora correr!'),
        ),
      ],
    ),
  );
}
