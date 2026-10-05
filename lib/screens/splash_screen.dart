import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/mascot.dart';

/// Opening screen: Bimo drops in, bounces, says hi and celebrates while the
/// app name pops in letter by letter. Then it fades into [next].
/// Tap anywhere to skip.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});

  final Widget next;

  /// Matches the Android launch background (res/values*/colors.xml), so the
  /// native splash hands over without a flash.
  static const lightBackground = BimColors.lightBlue;
  static const darkBackground = BimColors.darkBackground;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  // One timeline for the intro; the bubbles drift on their own loop.
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  late final _bubbles = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  final _bimo = MascotController();
  final _timers = <Timer>[];
  bool _left = false;

  static const _title = 'BIM Sign';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final calm = MediaQuery.disableAnimationsOf(context);
      if (calm) {
        _intro.value = 1;
        _bubbles.stop();
        _timers.add(Timer(const Duration(milliseconds: 1200), _leave));
        return;
      }
      _intro.forward();
      // Celebrate right after landing, then wave goodbye.
      _timers.add(Timer(const Duration(milliseconds: 750), _bimo.celebrate));
      _timers.add(Timer(const Duration(milliseconds: 2300), _bimo.wave));
      _timers.add(Timer(const Duration(milliseconds: 3200), _leave));
    });
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => widget.next,
        transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _intro.dispose();
    _bubbles.dispose();
    super.dispose();
  }

  /// The part of the intro between [start] and [end] (fractions of 2 s).
  Animation<double> _step(double start, double end, [Curve curve = Curves.easeOut]) =>
      CurvedAnimation(parent: _intro, curve: Interval(start, end, curve: curve));

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final drop = _step(0, 0.4, Curves.bounceOut);
    final hello = _step(0.38, 0.55, Curves.elasticOut);
    final tagline = _step(0.75, 0.95);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _leave,
      child: Scaffold(
        backgroundColor: dark ? SplashScreen.darkBackground : SplashScreen.lightBackground,
        body: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _BubblesPainter(_bubbles, dark: dark)),
            ),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 250,
                      width: 260,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          // Bimo falls from above and bounces on landing.
                          AnimatedBuilder(
                            animation: drop,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(0, -320 * (1 - drop.value)),
                              child: child,
                            ),
                            child: Mascot(size: 210, mood: MascotMood.happy, controller: _bimo),
                          ),
                          // "Hai!" speech bubble pops out after landing.
                          Positioned(
                            top: 4,
                            right: 0,
                            child: ScaleTransition(
                              scale: hello,
                              alignment: Alignment.bottomLeft,
                              child: _SpeechBubble(dark: dark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _BouncyTitle(
                      text: _title,
                      intro: _intro,
                      style: theme.textTheme.displaySmall!.copyWith(
                        fontWeight: FontWeight.w900,
                        color: dark ? Colors.white : BimColors.navy,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FadeTransition(
                      opacity: tagline,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(tagline),
                        child: Text(
                          bimTagline,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: dark ? Colors.white70 : BimColors.navy.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),
                    FadeTransition(opacity: tagline, child: _LoadingDots(animation: _bubbles)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded "Hai! 👋" bubble with a little tail pointing at Bimo.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? BimColors.darkSurface : Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: BimColors.navy.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Text(
            'Hai! 👋',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: dark ? Colors.white : BimColors.navy),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: CustomPaint(size: const Size(14, 10), painter: _TailPainter(color)),
        ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

/// Each letter pops up one after another with a springy overshoot.
class _BouncyTitle extends StatelessWidget {
  const _BouncyTitle({required this.text, required this.intro, required this.style});

  final String text;
  final Animation<double> intro;
  final TextStyle style;

  // Letters cycle through the brand colours.
  static const _colors = [BimColors.blue, BimColors.teal, Color(0xFFF59E0B), Color(0xFF8B5CF6)];

  @override
  Widget build(BuildContext context) {
    final letters = text.characters.toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < letters.length; i++)
          _letter(i, letters[i], letters.length),
      ],
    );
  }

  Widget _letter(int i, String char, int count) {
    final start = 0.45 + i * 0.3 / count;
    final pop = CurvedAnimation(parent: intro, curve: Interval(start, min(start + 0.2, 1), curve: Curves.elasticOut));
    return AnimatedBuilder(
      animation: pop,
      builder: (context, _) => Opacity(
        opacity: pop.value.clamp(0, 1).toDouble(),
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - pop.value)),
          child: Transform.scale(
            scale: pop.value.clamp(0, 2).toDouble(),
            child: Text(char, style: char == ' ' ? style : style.copyWith(color: i < 3 ? _colors[i % _colors.length] : style.color)),
          ),
        ),
      ),
    );
  }
}

/// Three dots hopping in turn.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    const colors = [BimColors.blue, BimColors.teal, BimColors.yellow];
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Transform.translate(
              // 6 hops per bubble loop, staggered per dot.
              offset: Offset(0, -10 * max(0, sin((animation.value * 6 - i * 0.18) * 2 * pi))),
              child: Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(color: colors[i], shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}

/// Soft coloured bubbles and hearts drifting up the background.
class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t, {required this.dark}) : super(repaint: t);

  final Animation<double> t;
  final bool dark;

  // (x fraction, size, speed, phase, colour, heart?)
  static const _items = [
    (0.10, 26.0, 1.0, 0.00, BimColors.blue, false),
    (0.85, 34.0, 1.0, 0.35, BimColors.teal, false),
    (0.25, 16.0, 2.0, 0.60, BimColors.yellow, false),
    (0.70, 18.0, 1.0, 0.80, Color(0xFFFB7185), true),
    (0.50, 12.0, 2.0, 0.15, Color(0xFF8B5CF6), false),
    (0.92, 14.0, 2.0, 0.55, Color(0xFFFB7185), true),
    (0.05, 20.0, 1.0, 0.70, Color(0xFFFB7185), true),
    (0.38, 22.0, 1.0, 0.45, BimColors.teal, false),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, r, speed, phase, color, heart) in _items) {
      final p = (t.value * speed + phase) % 1;
      final cx = x * size.width + sin(p * 2 * pi * 2) * 14;
      final cy = size.height * (1.1 - p * 1.25);
      // Fade in at the bottom, out at the top.
      final alpha = sin(p * pi) * (dark ? 0.35 : 0.3);
      final paint = Paint()..color = color.withValues(alpha: alpha);
      if (heart) {
        _heart(canvas, Offset(cx, cy), r, paint);
      } else {
        canvas.drawCircle(Offset(cx, cy), r, paint);
      }
    }
  }

  void _heart(Canvas canvas, Offset c, double s, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy + s * 0.8)
        ..cubicTo(c.dx - s * 1.4, c.dy - s * 0.2, c.dx - s * 0.6, c.dy - s * 1.2, c.dx, c.dy - s * 0.4)
        ..cubicTo(c.dx + s * 0.6, c.dy - s * 1.2, c.dx + s * 1.4, c.dy - s * 0.2, c.dx, c.dy + s * 0.8)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.dark != dark;
}
