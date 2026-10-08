import 'dart:async';

import 'package:flutter/material.dart';

import '../services/coop_sprint_game.dart';
import '../services/duel_service.dart';
import 'duel_widgets.dart';
import 'user_avatar.dart';

/// Slides a "your friend finished the duel" banner down from the top of the
/// screen for a few seconds. Tapping it calls [onTap]. Completes when gone.
Future<void> showDuelToast(BuildContext context, Duel duel, {required VoidCallback onTap}) {
  final done = Completer<void>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _DuelToast(
      duel: duel,
      onTap: onTap,
      onGone: () {
        entry.remove();
        if (!done.isCompleted) done.complete();
      },
    ),
  );
  Overlay.of(context).insert(entry);
  return done.future;
}

class _DuelToast extends StatefulWidget {
  const _DuelToast({required this.duel, required this.onTap, required this.onGone});

  final Duel duel;
  final VoidCallback onTap;
  final VoidCallback onGone;

  @override
  State<_DuelToast> createState() => _DuelToastState();
}

class _DuelToastState extends State<_DuelToast> with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _slide.forward();
    _hide = Timer(const Duration(seconds: 5), _dismiss);
  }

  Future<void> _dismiss() async {
    _hide?.cancel();
    if (!mounted) return;
    await _slide.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duel = widget.duel;
    final them = duel.opponent;
    final me = duel.me;
    final name = them?.name ?? 'Your friend';
    final (headline, emoji) = switch (duel.outcome) {
      DuelOutcome.won when duel.isCoop => ('Team goal reached! 🎯', '🤝'),
      DuelOutcome.lost when duel.isCoop => ('$name played — so close!', '🤝'),
      DuelOutcome.won => ('You won! 🏆', '🎉'),
      DuelOutcome.lost => ('$name won this time', '💪'),
      DuelOutcome.draw => ('It\'s a draw!', '🤝'),
      DuelOutcome.waiting => ('See the result', '⚔️'),
    };
    final score = duel.isCoop
        ? 'Team ${duel.teamTotal}/${CoopSprint.goal} signs'
        : me?.score != null && them?.score != null
        ? '${duel.game.scoreText(me!.score!)} vs ${duel.game.scoreText(them!.score!)}'
        : duel.game.title;
    return Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.paddingOf(context).top + 8,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, -1.6),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _slide, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn)),
        child: Material(
          color: Colors.transparent,
          child: Dismissible(
            key: const ValueKey('duel-toast'),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onGone(),
            child: GestureDetector(
              onTap: () {
                widget.onTap();
                _dismiss();
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: duelGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: duelPurple.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: UserAvatar(name: name, url: them?.avatarUrl, size: 44),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$name finished your ${duel.game.emoji} duel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            headline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                          ),
                          Text(score, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12)),
                        ],
                      ),
                    ),
                    Text(emoji, style: const TextStyle(fontSize: 26)),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
