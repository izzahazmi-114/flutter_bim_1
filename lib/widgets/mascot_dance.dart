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
      'robot' || 'moonwalk' => 2400,
      'joget' => 2600,
      'twirl' => 2200,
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
      default:
        return const _DancePose();
    }
  }
}
