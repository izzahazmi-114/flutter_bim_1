import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import 'user_avatar.dart';

/// Friend Duel colours: red vs purple.
const duelRed = Color(0xFFEF4444);
const duelPurple = Color(0xFF7C3AED);
const duelGradient = LinearGradient(
  colors: [duelRed, Color(0xFFDB2777), duelPurple],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// What a duel option says: the letter or number, or the Malay word.
String duelMeaning(Sign s) => s.mode == SignMode.word ? s.malay : s.label;

/// A player on the VS header: avatar (with crown for the winner), name and
/// score. An empty side shows "?" while waiting for a friend.
class DuelSide extends StatelessWidget {
  const DuelSide({
    super.key,
    required this.name,
    this.avatarUrl,
    this.score,
    this.winner = false,
    this.isMe = false,
    this.empty = false,
    this.status,
    this.unit,
  });

  final String name;
  final String? avatarUrl;
  final int? score;
  final bool winner;
  final bool isMe;
  final bool empty;

  /// Shown instead of a score, e.g. "Playing…".
  final String? status;

  /// Under the score, e.g. "moves".
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: winner
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.elasticOut,
                  builder: (context, t, child) => Transform.translate(
                    offset: Offset(0, -20 * (1 - t)),
                    child: Opacity(opacity: t.clamp(0, 1), child: child),
                  ),
                  child: const Text('👑', style: TextStyle(fontSize: 26)),
                )
              : null,
        ),
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: winner ? const Color(0xFFFACC15) : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: (winner ? const Color(0xFFFACC15) : Colors.black).withValues(alpha: winner ? 0.7 : 0.2),
                    blurRadius: winner ? 18 : 6,
                  ),
                ],
              ),
              child: UserAvatar(name: name, url: avatarUrl, size: 70, empty: empty),
            ),
            if (isMe)
              Positioned(
                bottom: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: const Text(
                    'YOU',
                    style: TextStyle(color: duelPurple, fontSize: 10, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          empty ? 'Friend?' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 2),
        if (score != null)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: score!.toDouble()),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text(
              '${v.round()}',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
            ),
          ),
        if (score != null && unit != null)
          Text(unit!, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
        if (score == null)
          Text(
            status ?? '…',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w700),
          ),
      ],
    );
  }
}

/// "VS" badge that pulses gently.
class VsBadge extends StatefulWidget {
  const VsBadge({super.key, this.size = 52});

  final double size;

  @override
  State<VsBadge> createState() => _VsBadgeState();
}

class _VsBadgeState extends State<VsBadge> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_pulse.isAnimating) _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Transform.scale(scale: 1 + 0.08 * _pulse.value, child: child),
      child: Container(
        width: widget.size,
        height: widget.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 10)],
        ),
        child: ShaderMask(
          shaderCallback: (r) => duelGradient.createShader(r),
          child: Text(
            'VS',
            style: TextStyle(color: Colors.white, fontSize: widget.size * 0.38, fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }
}
