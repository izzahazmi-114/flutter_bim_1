import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/sign_motion.dart';

/// A recorded sign drawn as a simple white figure (head, shoulders, arms and
/// both hands with fingers) on a coloured card. With [animate] it plays the
/// sign in a loop with a short pause; otherwise it shows one still frame.
class SignMotionView extends StatefulWidget {
  const SignMotionView({super.key, required this.motion, required this.color, this.animate = true});

  final SignMotion motion;
  final Color color;
  final bool animate;

  @override
  State<SignMotionView> createState() => _SignMotionViewState();
}

class _SignMotionViewState extends State<SignMotionView> with SingleTickerProviderStateMixin {
  // The sign, then a short hold so the loop is easy to follow.
  static const _hold = Duration(milliseconds: 700);
  late final _controller = AnimationController(vsync: this, duration: widget.motion.duration + _hold);
  late final _bounds = _figureBounds(widget.motion);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final play = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (play && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!play) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = widget.motion;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [widget.color.withValues(alpha: 0.85), widget.color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            MotionPose pose;
            if (_controller.isAnimating) {
              final total = _controller.duration!.inMilliseconds;
              final ms = _controller.value * total;
              final i = (ms * motion.fps / 1000).floor();
              pose = motion.frames[math.min(i, motion.frames.length - 1)];
            } else {
              pose = motion.keyFrame;
            }
            return CustomPaint(painter: _FigurePainter(pose, _bounds), size: Size.infinite);
          },
        ),
      ),
    );
  }
}

// Indices into MotionPose.body.
const _lEar = 3, _rEar = 4, _lShoulder = 7, _rShoulder = 8, _lElbow = 9, _rElbow = 10, _lWrist = 11, _rWrist = 12;

/// Head: between the ears, a bit larger than the ear-to-ear distance.
(Offset, double) _head(MotionPose p) {
  final a = p.body[_lEar], b = p.body[_rEar];
  final r = math.max(0.22, (a - b).distance * 0.62);
  return (Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - r * 0.12), r);
}

/// Area covering the head, shoulders and hands over the whole sign, so the
/// figure keeps one size and position while it moves.
Rect _figureBounds(SignMotion m) {
  var r = Rect.fromLTRB(-0.9, -1.2, 0.9, 0.8);
  for (final f in m.frames) {
    final (c, radius) = _head(f);
    r = r.expandToInclude(Rect.fromCircle(center: c, radius: radius));
    for (final h in [f.left, f.right]) {
      if (h == null) continue;
      for (final p in h) {
        r = r.expandToInclude(Rect.fromCenter(center: p, width: 0.01, height: 0.01));
      }
    }
  }
  return r;
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.pose, this.bounds);

  final MotionPose pose;
  final Rect bounds;

  static const _fingers = [
    [0, 1, 2, 3, 4],
    [0, 5, 6, 7, 8],
    [9, 10, 11, 12],
    [13, 14, 15, 16],
    [0, 17, 18, 19, 20],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Fit the figure's area with some margin, keeping proportions.
    final pad = bounds.inflate(bounds.shortestSide * 0.12);
    final scale = math.min(size.width / pad.width, size.height / pad.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-pad.center.dx, -pad.center.dy);

    final unit = 1 / scale; // one logical pixel in figure units
    final body = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(0.09, 3 * unit);
    final b = pose.body;

    // Shirt: shoulders down past the bottom of the card.
    final ls = b[_lShoulder], rs = b[_rShoulder];
    final drop = pad.bottom + 1;
    canvas.drawPath(
      Path()
        ..moveTo(rs.dx, rs.dy)
        ..lineTo(ls.dx, ls.dy)
        ..lineTo(ls.dx + 0.08, drop)
        ..lineTo(rs.dx - 0.08, drop)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    // Neck and head.
    final (headCentre, r) = _head(pose);
    final neck = Offset((ls.dx + rs.dx) / 2, (ls.dy + rs.dy) / 2);
    canvas.drawLine(neck, headCentre + Offset(0, r * 0.8), body);
    canvas.drawCircle(headCentre, r, Paint()..color = Colors.white.withValues(alpha: 0.35));
    canvas.drawLine(rs, ls, body);

    // Arms reach to the drawn hand when there is one.
    void arm(int shoulder, int elbow, int wrist, List<Offset>? hand) {
      final end = hand?.first ?? b[wrist];
      canvas.drawPath(
        Path()
          ..moveTo(b[shoulder].dx, b[shoulder].dy)
          ..lineTo(b[elbow].dx, b[elbow].dy)
          ..lineTo(end.dx, end.dy),
        body,
      );
    }

    arm(_lShoulder, _lElbow, _lWrist, pose.left);
    arm(_rShoulder, _rElbow, _rWrist, pose.right);

    // Hands on top, solid white so the handshape is easy to read.
    final bone = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final hand in [pose.left, pose.right]) {
      if (hand == null) continue;
      final size = (hand[0] - hand[9]).distance;
      bone.strokeWidth = math.max(size * 0.13, 2 * unit);
      // Palm.
      canvas.drawPath(
        Path()..addPolygon([hand[0], hand[1], hand[5], hand[9], hand[13], hand[17]], true),
        Paint()..color = Colors.white,
      );
      for (final f in _fingers) {
        final path = Path()..moveTo(hand[f.first].dx, hand[f.first].dy);
        for (final i in f.skip(1)) {
          path.lineTo(hand[i].dx, hand[i].dy);
        }
        canvas.drawPath(path, bone);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.pose != pose;
}
