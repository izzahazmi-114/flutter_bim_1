import 'dart:math';

import 'package:flutter/material.dart';

import 'mascot.dart';

/// Shared look for the mini games, in Memory Match's style: a gradient hero
/// with soft bubbles and floating art, pastel how-to tiles, gradient option
/// tiles, HUD pills and a results header with a counting score.

/// Bobs [child] up and down (and tilts it a little) forever. Still when the
/// phone asks for reduced motion.
class GameFloat extends StatefulWidget {
  const GameFloat({super.key, required this.child, this.phase = 0, this.amplitude = 6, this.tilt = 0});

  final Widget child;

  /// Offset in the cycle (radians), so neighbours don't move together.
  final double phase;
  final double amplitude;

  /// Resting angle (radians); it wobbles a little around this.
  final double tilt;

  @override
  State<GameFloat> createState() => _GameFloatState();
}

class _GameFloatState extends State<GameFloat> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_anim.isAnimating) _anim.repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _anim,
    builder: (context, child) {
      final t = _anim.value * 2 * pi + widget.phase;
      return Transform.translate(
        offset: Offset(0, widget.amplitude * sin(t)),
        child: Transform.rotate(angle: widget.tilt + 0.04 * sin(t), child: child),
      );
    },
    child: widget.child,
  );
}

/// A white card with a soft shadow, for floating art in a hero.
class GameArtCard extends StatelessWidget {
  const GameArtCard({super.key, required this.child, this.width = 58, this.height = 72, this.color = Colors.white});

  final Widget child;
  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
    ),
    clipBehavior: Clip.antiAlias,
    child: Center(child: child),
  );
}

/// Soft translucent circles behind a gradient panel's content.
class GameBubbles extends StatelessWidget {
  const GameBubbles({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bubble(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.12)),
    );
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(right: -30, top: -30, child: bubble(120)),
            Positioned(left: -24, bottom: -44, child: bubble(104)),
            Positioned(right: 40, bottom: 18, child: bubble(26)),
          ],
        ),
      ),
    );
  }
}

/// The intro banner: [art] over the game's [title] and [tagline].
class GameHero extends StatelessWidget {
  const GameHero({super.key, required this.colors, required this.title, required this.tagline, required this.art});

  final List<Color> colors;
  final String title;
  final String tagline;
  final Widget art;

  /// The narrowest the art is laid out; narrower screens scale it down.
  static const _artWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const GameBubbles(),
          // Full width, so the art and title stay centred on wide screens.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
            child: Column(
              children: [
                // Laid out at least [_artWidth] wide (art may size itself to the
                // width), then scaled down to fit on narrow phones.
                LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(width: max(box.maxWidth, _artWidth), child: art),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  tagline,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Three (or so) pastel tiles explaining the game at a glance.
class GameHowTo extends StatelessWidget {
  const GameHowTo({super.key, required this.color, required this.steps});

  final Color color;

  /// Emoji and a few words each.
  final List<(String, String)> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (emoji, text)) in steps.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 24)),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A choice that lights up with the game's gradient when selected.
class GameOptionTile extends StatelessWidget {
  const GameOptionTile({
    super.key,
    required this.emoji,
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
    this.detail,
  });

  final String emoji;
  final String label;
  final String? detail;
  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedScale(
      scale: selected ? 1 : 0.95,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              gradient: selected ? LinearGradient(colors: colors) : null,
              color: selected ? null : theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? Colors.transparent : theme.colorScheme.outline),
              boxShadow: selected
                  ? [BoxShadow(color: colors.last.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 6))]
                  : null,
            ),
            child: Column(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: selected ? Colors.white : theme.colorScheme.onSurface,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: selected ? Colors.white.withValues(alpha: 0.9) : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "🏆 Best score: 120" under the options.
class GameBest extends StatelessWidget {
  const GameBest(this.best, {super.key});

  final int best;

  @override
  Widget build(BuildContext context) {
    if (best <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFACC15).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '🏆 Best score: $best',
            style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF854D0E)),
          ),
        ),
      ),
    );
  }
}

/// A small rounded counter for in-game bars: "⭐ 40", "Round 3", hearts.
/// [onDark] for gradient or dark panels; otherwise tinted with [color].
class HudPill extends StatelessWidget {
  const HudPill({super.key, required this.child, this.onDark = false, this.color = const Color(0xFF6366F1)});

  /// A pill with just [text].
  HudPill.text(String text, {Key? key, bool onDark = false, Color color = const Color(0xFF6366F1)})
    : this(
        key: key,
        onDark: onDark,
        color: color,
        child: Text(
          text,
          style: TextStyle(color: onDark ? Colors.white : color, fontWeight: FontWeight.w900, fontSize: 14),
        ),
      );

  final Widget child;
  final bool onDark;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: onDark ? Colors.black.withValues(alpha: 0.22) : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: child,
  );
}

/// Hearts for lives left out of [total].
class HudLives extends StatelessWidget {
  const HudLives({super.key, required this.left, required this.total, this.onDark = false});

  final int left;
  final int total;
  final bool onDark;

  @override
  Widget build(BuildContext context) => HudPill(
    onDark: onDark,
    color: const Color(0xFFEF4444),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < total; i++)
          AnimatedScale(
            scale: i < left ? 1 : 0.75,
            duration: const Duration(milliseconds: 300),
            child: Icon(
              Icons.favorite_rounded,
              size: 17,
              color: i < left ? const Color(0xFFEF4444) : (onDark ? Colors.white24 : Colors.black12),
            ),
          ),
      ],
    ),
  );
}

/// One stat under a results header: emoji, value, label.
class GameStat extends StatelessWidget {
  const GameStat({super.key, required this.emoji, required this.value, required this.label});

  final String emoji;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// Results banner: Bimo, a headline, the score counting up, a subtitle,
/// then a row of [stats].
class GameResultHeader extends StatelessWidget {
  const GameResultHeader({
    super.key,
    required this.colors,
    required this.headline,
    required this.score,
    required this.happy,
    required this.celebrate,
    this.stats = const [],
    this.host = MascotCharacter.bimo,
  });

  final List<Color> colors;
  final String headline;

  /// Who presents the results (Sang Kancil hosts the puzzle games).
  final MascotCharacter host;
  final int score;
  final bool happy;
  final bool celebrate;
  final List<GameStat> stats;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const GameBubbles(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  children: [
                    Mascot(
                      size: 110,
                      character: host,
                      mood: celebrate
                          ? MascotMood.proud
                          : happy
                          ? MascotMood.happy
                          : MascotMood.oops,
                      celebrateOnStart: celebrate,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      headline,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: score.toDouble()),
                      duration: const Duration(milliseconds: 1200),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => Text(
                        '${v.round()}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 3))],
                        ),
                      ),
                    ),
                    Text('points', style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, s) in stats.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: s)],
            ],
          ),
        ],
      ],
    );
  }
}
