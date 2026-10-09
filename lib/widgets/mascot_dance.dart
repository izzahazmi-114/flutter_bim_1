part of 'mascot.dart';

/// Joint poses in the mascot's 400 × 480 drawing space. Feet are positioned
/// independently of the torso so a planted shoe stays on the floor.
class _DancePose {
  const _DancePose({
    this.energy = 0,
    this.body = Offset.zero,
    this.lean = 0,
    this.stretch = 1,
    this.turn = 1,
    this.travel = 0,
    this.jump = 0,
    this.leftFoot = Offset.zero,
    this.rightFoot = Offset.zero,
    this.leftToe = 0,
    this.rightToe = 0,
    this.knees = 0,
    this.thumb = 0,
    this.fingers = const [0, 0, 0, 0],
    this.curls = const [0, 0, 0, 0],
  });

  final double energy, lean, stretch, turn, travel, jump;
  final Offset body, leftFoot, rightFoot;
  final double leftToe, rightToe, knees, thumb;
  final List<double> fingers, curls;

  bool get facingFront => turn >= 0;
  double get widthScale => max(0.12, turn.abs()) * (facingFront ? 1 : -1) / sqrt(stretch);

  static Duration duration(String? id) => Duration(
    milliseconds: switch (id) {
      'heeltoe' => 2800,
      'kickswitch' => 2400,
      'liquidwave' => 3600,
      'gravitylean' => 4000,
      'cosmicfloat' => 4800,
      'robot' || 'moonwalk' => 2400,
      'joget' => 2600,
      'twirl' => 2200,
      'disco' => 2200,
      'stomp' => 2000,
      'jumpingjack' => 1800,
      _ => 1800,
    },
  );

  static _DancePose sample(String? id, double t, {required bool loop}) {
    if (id == null || (!loop && (t <= 0 || t >= 1))) return const _DancePose();
    // One-shot dances ease into and out of their pose; previews run on a
    // periodic beat without slowing to a stop at each loop boundary.
    final ramp = (min(t, 1 - t) / 0.14).clamp(0.0, 1.0);
    final e = loop ? 1.0 : ramp * ramp * (3 - 2 * ramp);
    final beat = t * 4 * pi;
    final s = sin(beat), c = cos(beat);
    final left = max(0.0, s), right = max(0.0, -s);
    List<double> fingers(double amount, {double phase = 0}) => [
      for (var i = 0; i < 4; i++) sin(beat + phase - i * 0.65) * amount * e,
    ];
    List<double> curls(double amount) => [for (var i = 0; i < 4; i++) (0.5 + 0.5 * sin(beat - i * 0.8)) * amount * e];
    switch (id) {
      case 'heeltoe':
        // Feet cross in opposite directions while toes pivot in and out.
        final swivel = sin(beat * 2);
        return _DancePose(
          energy: e,
          body: Offset(s * 9 * e, (1 - c) * 3 * e),
          lean: -s * .06 * e,
          leftFoot: Offset((12 + s * 24) * e, -left * 11 * e),
          rightFoot: Offset((-12 - s * 24) * e, -right * 11 * e),
          leftToe: swivel * .5 * e,
          rightToe: -swivel * .5 * e,
          knees: 12 * e,
          thumb: -swivel * .2 * e,
          fingers: fingers(.09),
        );
      case 'kickswitch':
        // A deep centre crouch separates each outward kick.
        final kickLeft = pow(left, 3).toDouble();
        final kickRight = pow(right, 3).toDouble();
        final crouch = c * c;
        return _DancePose(
          energy: e,
          body: Offset(-s * 15 * e, crouch * 24 * e),
          lean: s * .19 * e,
          stretch: 1 - crouch * .08 * e,
          leftFoot: Offset(-kickLeft * 48 * e, -kickLeft * 65 * e),
          rightFoot: Offset(kickRight * 48 * e, -kickRight * 65 * e),
          leftToe: -kickLeft * .75 * e,
          rightToe: kickRight * .75 * e,
          knees: (8 + crouch * 22) * e,
          thumb: -s * .4 * e,
          fingers: [-.2 * e, -.08 * e, .08 * e, .2 * e],
          curls: curls(.25),
        );
      case 'liquidwave':
        // Delayed joint phases carry a ripple down the hand to the ankles.
        final flow = t * 2 * pi;
        return _DancePose(
          energy: e,
          body: Offset(sin(flow - 1.2) * 23 * e, sin(flow - 2) * 12 * e),
          lean: sin(flow - .8) * .16 * e,
          stretch: 1 + sin(flow - 1.6) * .09 * e,
          leftFoot: Offset(sin(flow - 2.4) * 9 * e, -max(0.0, sin(flow - 2.4)) * 9 * e),
          rightFoot: Offset(sin(flow - 3) * 9 * e, -max(0.0, sin(flow - 3)) * 9 * e),
          leftToe: sin(flow - 2.4) * .22 * e,
          rightToe: sin(flow - 3) * .22 * e,
          knees: (8 + sin(flow - 2) * 6) * e,
          thumb: sin(flow - .6) * .5 * e,
          fingers: [for (var i = 0; i < 4; i++) sin(flow - i * .7) * .24 * e],
          curls: [for (var i = 0; i < 4; i++) (1 + sin(flow - i * .7)) * .22 * e],
        );
      case 'gravitylean':
        // Slow lean, long held pose, quick recovery, then repeat opposite.
        final half = (t * 2) % 1;
        final side = t < .5 ? 1.0 : -1.0;
        double smooth(double value) {
          final x = value.clamp(0.0, 1.0);
          return x * x * (3 - 2 * x);
        }
        final hold = half < .4 ? smooth(half / .4)
            : half < .72 ? 1.0 : 1 - smooth((half - .72) / .28);
        final tilt = hold * side * e;
        return _DancePose(
          energy: e,
          lean: tilt * .42,
          body: Offset(-tilt * 18, hold * 7 * e),
          leftToe: -max(0.0, tilt) * .16,
          rightToe: max(0.0, -tilt) * .16,
          knees: 5 * e,
          thumb: -tilt * .45,
          fingers: [-.16 * tilt, -.08 * tilt, .08 * tilt, .16 * tilt],
        );
      case 'cosmicfloat':
        // A staged takeoff, suspended hover and landing, without a spin.
        double smooth(double value) {
          final x = value.clamp(0.0, 1.0);
          return x * x * (3 - 2 * x);
        }
        final lift = smooth((t - .1) / .2) * (1 - smooth((t - .72) / .2));
        final crouch = t < .1 ? sin(t / .1 * pi) : t > .92 ? sin((t - .92) / .08 * pi) : 0.0;
        final hover = sin(t * 8 * pi) * lift;
        return _DancePose(
          energy: e,
          jump: (lift * 54 + hover * 5) * e,
          travel: sin(t * 2 * pi) * lift * 14 * e,
          body: Offset(0, crouch * 15 * e),
          lean: sin(t * 4 * pi) * lift * .08 * e,
          stretch: 1 + (lift * .04 - crouch * .07) * e,
          leftFoot: Offset(-lift * 16 * e, -lift * 23 * e),
          rightFoot: Offset(lift * 16 * e, -lift * 23 * e),
          leftToe: -lift * .4 * e,
          rightToe: lift * .4 * e,
          knees: (lift * 18 + crouch * 15) * e,
          thumb: -lift * .5 * e,
          fingers: [-.3 * lift * e, -.12 * lift * e, .12 * lift * e, .3 * lift * e],
        );
      case 'hop':
        final air = max(0.0, s);
        final crouch = max(0.0, -s);
        return _DancePose(
          energy: e,
          jump: air * 48 * e,
          body: Offset(0, crouch * 16 * e),
          stretch: 1 + (air * 0.06 - crouch * 0.08) * e,
          leftFoot: Offset(-air * 12 * e, -air * 13 * e),
          rightFoot: Offset(air * 12 * e, -air * 13 * e),
          leftToe: -air * 0.22 * e,
          rightToe: air * 0.22 * e,
          knees: (air * 12 + crouch * 20) * e,
          thumb: -air * 0.4 * e,
          fingers: [
            for (final spread in [-0.13, -0.05, 0.05, 0.16]) spread * air * e,
          ],
          curls: [for (var i = 0; i < 4; i++) crouch * 0.16 * e],
        );
      case 'shimmy':
        final shake = sin(beat * 2);
        return _DancePose(
          energy: e,
          body: Offset(shake * 13 * e, 5 * (1 - c) * e),
          lean: -shake * 0.1 * e,
          stretch: 1 - 0.025 * (1 - c) * e,
          leftFoot: Offset(-left * 8 * e, -left * 15 * e),
          rightFoot: Offset(right * 8 * e, -right * 15 * e),
          leftToe: -left * 0.2 * e,
          rightToe: right * 0.2 * e,
          knees: 12 * e,
          thumb: shake * 0.32 * e,
          fingers: fingers(0.13),
          curls: curls(0.13),
        );
      case 'robot':
        // Move quickly to a pose, then hold it for the rest of the beat.
        final step = t * 8;
        final index = step.floor();
        final progress = ((step - index) / 0.24).clamp(0.0, 1.0);
        const poses = [0.0, -1.0, -1.0, 0.0, 0.0, 1.0, 1.0, 0.0];
        final a = poses[index % 8];
        final b = poses[(index + 1) % 8];
        final snap = (a + (b - a) * progress) * e;
        return _DancePose(
          energy: e,
          body: Offset(snap * 18, snap.abs() * 6),
          lean: snap * 0.12,
          leftFoot: Offset(-max(0.0, -snap) * 15, -max(0.0, -snap) * 22),
          rightFoot: Offset(max(0.0, snap) * 15, -max(0.0, snap) * 22),
          leftToe: -max(0.0, -snap) * 0.25,
          rightToe: max(0.0, snap) * 0.25,
          knees: 9 * e,
          thumb: snap * 0.5,
          fingers: [snap * 0.13, snap * 0.13, -snap * 0.13, -snap * 0.13],
          curls: [0.1 * e, 0.1 * e, 0.1 * e, 0.1 * e],
        );
      case 'joget':
        return _DancePose(
          energy: e,
          body: Offset(s * 22 * e, (1 - cos(beat * 2)) * 4 * e),
          lean: -s * 0.11 * e,
          leftFoot: Offset(-left * 25 * e, -left * 16 * e),
          rightFoot: Offset(right * 25 * e, -right * 16 * e),
          leftToe: -left * 0.28 * e,
          rightToe: right * 0.28 * e,
          knees: 10 * e,
          thumb: sin(beat + 0.7) * 0.35 * e,
          fingers: fingers(0.13, phase: 0.6),
          curls: curls(0.15),
        );
      case 'moonwalk':
        return _DancePose(
          energy: e,
          travel: -sin(t * 2 * pi) * 18 * e,
          body: Offset(10 * e, (1 - c) * 2 * e),
          lean: -0.1 * e,
          leftFoot: Offset(s * 24 * e, -left * 7 * e),
          rightFoot: Offset(-s * 24 * e, -right * 7 * e),
          leftToe: -left * 0.4 * e,
          rightToe: right * 0.4 * e,
          knees: 7 * e,
          thumb: -0.3 * e,
          fingers: fingers(0.07),
          curls: curls(0.09),
        );
      case 'twirl':
        final spin = t * 2 * pi;
        return _DancePose(
          energy: e,
          turn: cos(spin),
          body: Offset(sin(spin) * 7 * e, -sin(spin).abs() * 5 * e),
          lean: sin(spin) * 0.08 * e,
          leftFoot: Offset(sin(spin) * 25 * e, -max(0.0, sin(spin)) * 18 * e),
          rightFoot: Offset(-sin(spin) * 25 * e, -max(0.0, -sin(spin)) * 18 * e),
          leftToe: -sin(spin) * 0.2 * e,
          rightToe: -sin(spin) * 0.2 * e,
          knees: 8 * e,
          thumb: -0.4 * e,
          fingers: [-0.14 * e, -0.06 * e, 0.06 * e, 0.14 * e],
        );
      case 'disco':
        final side = sin(t * 2 * pi);
        final pulse = max(0.0, s);
        return _DancePose(
          energy: e,
          body: Offset(side * 18 * e, -pulse * 10 * e),
          lean: -side * 0.18 * e,
          stretch: 1 + pulse * 0.08 * e,
          leftFoot: Offset(-left * 14 * e, -left * 9 * e),
          rightFoot: Offset(right * 14 * e, -right * 9 * e),
          leftToe: -left * 0.18 * e,
          rightToe: right * 0.18 * e,
          knees: 9 * e,
          thumb: -side * 0.45 * e,
          fingers: [-0.28 * side * e, -0.1 * side * e, 0.18 * side * e, 0.32 * side * e],
          curls: [0.04 * e, 0.23 * e, 0.23 * e, 0.23 * e],
        );
      case 'stomp':
        final raiseLeft = max(0.0, s);
        final raiseRight = max(0.0, -s);
        final impact = pow(max(0.0, cos(beat)), 8).toDouble();
        return _DancePose(
          energy: e,
          body: Offset(s * 9 * e, impact * 15 * e),
          lean: -s * 0.1 * e,
          stretch: 1 - impact * 0.08 * e,
          leftFoot: Offset(-raiseLeft * 15 * e, -raiseLeft * 32 * e),
          rightFoot: Offset(raiseRight * 15 * e, -raiseRight * 32 * e),
          leftToe: -raiseLeft * 0.3 * e,
          rightToe: raiseRight * 0.3 * e,
          knees: (10 + impact * 14) * e,
          thumb: impact * 0.25 * e,
          fingers: fingers(0.08),
          curls: [for (var i = 0; i < 4; i++) impact * 0.2 * e],
        );
      case 'jumpingjack':
        final open = max(0.0, sin(beat));
        return _DancePose(
          energy: e,
          jump: open * 35 * e,
          body: Offset(0, -open * 5 * e),
          stretch: 1 + open * 0.08 * e,
          leftFoot: Offset(-open * 36 * e, -open * 10 * e),
          rightFoot: Offset(open * 36 * e, -open * 10 * e),
          leftToe: -open * 0.28 * e,
          rightToe: open * 0.28 * e,
          knees: open * 15 * e,
          thumb: -open * 0.65 * e,
          fingers: [-0.38 * open * e, -0.15 * open * e, 0.15 * open * e, 0.38 * open * e],
        );
      default:
        return const _DancePose();
    }
  }
}
