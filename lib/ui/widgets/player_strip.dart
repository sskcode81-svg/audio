import 'package:flutter/material.dart';

import '../../game/model/player.dart';
import '../theme.dart';

class PlayerStrip extends StatelessWidget {
  const PlayerStrip({
    super.key,
    required this.players,
    required this.colors,
    required this.scores,
    required this.winTarget,
    required this.lockedOut,
    required this.answeringId,
  });

  final List<Player> players;
  final Map<String, Color> colors;
  final Map<String, int> scores;
  final int winTarget;
  final Set<String> lockedOut;
  final String? answeringId;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final p in players)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _PlayerCard(
                player: p,
                color: colors[p.id]!,
                score: scores[p.id] ?? 0,
                winTarget: winTarget,
                isLockedOut: lockedOut.contains(p.id),
                isAnswering: answeringId == p.id,
              ),
            ),
          ),
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.player,
    required this.color,
    required this.score,
    required this.winTarget,
    required this.isLockedOut,
    required this.isAnswering,
  });

  final Player player;
  final Color color;
  final int score;
  final int winTarget;
  final bool isLockedOut;
  final bool isAnswering;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: isAnswering ? color.withValues(alpha: 0.18) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isAnswering ? color : AppColors.outline,
          width: isAnswering ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isLockedOut ? AppColors.textMuted : AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < winTarget; i++)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < score ? color : AppColors.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 14,
            child: isLockedOut
                ? const Text(
                    'おてつき',
                    style: TextStyle(fontSize: 10, color: AppColors.otetsuki),
                  )
                : isAnswering
                    ? Text(
                        '回答中',
                        style: TextStyle(fontSize: 10, color: color),
                      )
                    : null,
          ),
        ],
      ),
    );
  }
}
