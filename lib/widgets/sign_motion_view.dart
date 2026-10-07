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

  /// The hand seen for more of the sign is the main one (drawn white).
  late final _rightIsMain =
      widget.motion.frames.where((f) => f.right != null).length >
      widget.motion.frames.where((f) => f.left != null).length;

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
            // Blended between recorded frames, so it moves smoothly at the
            // screen's frame rate rather than stepping at the recording's.
            final pose = _controller.isAnimating
                ? motion.poseAt(_controller.value * _controller.duration!.inMicroseconds / 1e6)
                : motion.keyFrame;
            return CustomPaint(
              painter: _FigurePainter(pose, _bounds, rightIsMain: _rightIsMain),
              size: Size.infinite,
            );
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
  _FigurePainter(this.pose, this.bounds, {required this.rightIsMain});

  /// Dark outline around the arms.
  static const _outline = Color(0xFF0F172A);

  /// The helper hand's colour, so two hands touching stay apart.
  static const _helperHand = Color(0xFFFFE7A8);

  final MotionPose pose;
  final Rect bounds;

  /// Which hand is drawn white; the other is cream.
  final bool rightIsMain;

  static const _fingers = [
    [0, 1, 2, 3, 4],
    [0, 5, 6, 7, 8],
    [9, 10, 11, 12],
    [13, 14, 15, 16],
    [0, 17, 18, 19, 20],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Arms can reach past the card's edge; keep them on the card.
    canvas.clipRect(Offset.zero & size);
    // Fit the figure's area with some margin, keeping proportions.
    final pad = bounds.inflate(bounds.shortestSide * 0.12);
    final scale = math.min(size.width / pad.width, size.height / pad.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-pad.center.dx, -pad.center.dy);

    final unit = 1 / scale; // one logical pixel in figure units
    // Arms are white with a dark outline, so they stand out on any topic
    // colour and when they cross the face or body.
    final outlineWidth = 2.6 * unit;
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width;
    final b = pose.body;
    final armWidth = math.max(0.09, 3.5 * unit);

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
      Paint()..color = Colors.white.withValues(alpha: 0.2),
    );

    // Neck, shoulders and head: soft, so the hands are what you look at.
    final (headCentre, r) = _head(pose);
    final neck = Offset((ls.dx + rs.dx) / 2, (ls.dy + rs.dy) / 2);
    final soft = line(Colors.white.withValues(alpha: 0.6), armWidth);
    canvas.drawLine(neck, headCentre + Offset(0, r * 0.8), soft);
    canvas.drawLine(rs, ls, soft);
    canvas.drawCircle(headCentre, r, Paint()..color = Colors.white.withValues(alpha: 0.4));
    canvas.drawCircle(headCentre, r, line(_outline.withValues(alpha: 0.25), 1.5 * unit));

    // Arms reach to the drawn hand when there is one: outlines first, then white.
    Path arm(int shoulder, int elbow, int wrist, List<Offset>? hand) {
      final end = hand?.first ?? b[wrist];
      return Path()
        ..moveTo(b[shoulder].dx, b[shoulder].dy)
        ..lineTo(b[elbow].dx, b[elbow].dy)
        ..lineTo(end.dx, end.dy);
    }

    final arms = [arm(_lShoulder, _lElbow, _lWrist, pose.left), arm(_rShoulder, _rElbow, _rWrist, pose.right)];
    for (final a in arms) {
      canvas.drawPath(a, line(_outline.withValues(alpha: 0.45), armWidth + outlineWidth));
    }
    for (final a in arms) {
      canvas.drawPath(a, line(Colors.white.withValues(alpha: 0.9), armWidth));
    }

    // Hands on top at their real size, with thin fingers and no outline; the
    // helper hand is cream, so two hands touching don't merge.
    for (final (hand, colour) in [
      (pose.left, rightIsMain ? _helperHand : Colors.white),
      (pose.right, rightIsMain ? Colors.white : _helperHand),
    ]) {
      if (hand == null) continue;
      final size = (hand[0] - hand[9]).distance;
      final boneWidth = math.max(size * 0.13, 2 * unit);
      final bone = line(colour, boneWidth);

      final palm = Path()..addPolygon([hand[0], hand[1], hand[5], hand[9], hand[13], hand[17]], true);
      canvas.drawPath(palm, Paint()..color = colour);
      for (final f in _fingers) {
        canvas.drawPath(Path()..addPolygon([for (final i in f) hand[i]], false), bone);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.pose != pose || old.rightIsMain != rightIsMain;
}
