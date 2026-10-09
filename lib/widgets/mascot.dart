import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../models/shop_item.dart';
import '../models/bimo_effect.dart';

part 'mascot_dance.dart';
part 'mascot_outfits.dart';
part 'mascot_pets.dart';
part 'mascot_pets_whimsical.dart';
part 'mascot_expressions.dart';
part 'mascot_bubbles.dart';
part 'mascot_effects.dart';

/// Who is drawn. Design sources are in design/mascot/.
enum MascotCharacter {
  /// The app mascot: a friendly right hand (bimo.svg).
  bimo,

  /// Bimo's twin, the left hand: sporty and cheeky, the rival in Friend Duel (bima.svg).
  bima,

  /// Sang Kancil, the clever mousedeer: host of the puzzle games (kancil.svg).
  kancil,
}

/// A mascot's facial expression; every character has all of them.
enum MascotMood {
  idle,
  happy,
  sad,
  sleepy,

  /// Wide eyes and an "O" mouth, with a "!": a new badge, a big moment.
  surprised,

  /// Looking up, one brow raised, thought bubbles: working something out.
  thinking,

  /// One eye closed, tongue out: a tip, something fun.
  wink,

  /// Heart eyes and floating hearts: a goal reached, a favourite.
  love,

  /// Raised brows, a big toothy smile and cheer lines: well done.
  proud,

  /// Worried brows, a wobbly smile and a sweat drop: a gentle "try again"
  /// for mistakes, kinder than [sad].
  oops,

  /// A flame of determination: a challenge, a long streak (Bima's special).
  firedUp,

  /// A sly look and a light bulb: a hint (Kancil's special).
  idea,
}

/// Plays one-shot animations on a [Mascot], e.g. `controller.celebrate()`.
class MascotController {
  _MascotState? _state;

  /// Jumps twice, waves and sparkles.
  void celebrate() => _state?._celebrateWithBubble();

  /// Waves the thumb (Kancil wiggles his ears).
  void wave() => _state?._waveWithBubble();

  /// Show one catchphrase from Bimo's selected speech bubble pack.
  void say() => _state?._showBubble();

  /// Bimo's dance from the shop (or a wave without one).
  void dance() => _state?._tapped();

  /// Blinks once (Bimo also blinks by itself every few seconds).
  void blink() => _state?._blinkOnce();
}

/// A mascot ([character]: Bimo by default, Bima or Sang Kancil) drawn in
/// code, so it is sharp at any size, has a transparent background and works
/// in dark mode.
///
/// It bobs and blinks on its own. Set [mood] for the expression, use a
/// [MascotController] for one-shot animations, and tap it to make it wave.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    this.character = MascotCharacter.bimo,
    this.mood = MascotMood.idle,
    this.size = 120,
    this.controller,
    this.celebrateOnStart = false,
    this.outfit,
    this.outfits,
    this.dance,
    this.danceLoop = true,
    this.pet,
    this.expression,
    this.bubble,
  });

  final MascotCharacter character;

  /// Show just this shop outfit ('' = none) instead of what the player wears.
  final String? outfit;

  /// Show these shop outfits (one per slot) instead of what the player wears.
  final List<String>? outfits;

  /// A shop dance id ('' = just wave), or null for the player's equipped dance.
  final String? dance;

  /// Keep the selected dance playing across pages. Set false for tap-only
  /// choreography. The system reduced-motion setting takes priority.
  final bool danceLoop;

  /// Shop pet id; null uses the equipped pet, '' shows no pet.
  final String? pet;

  /// Shop expression id; null uses the equipped face, '' shows the original.
  final String? expression;

  /// Bubble pack id; null uses the equipped pack, '' shows no bubble.
  final String? bubble;
  final MascotMood mood;

  /// Height in logical pixels (width is 5/6 of it).
  final double size;
  final MascotController? controller;
  final bool celebrateOnStart;

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  // Lids close quickly and open a little slower, like a real blink.
  late final _effects = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 140),
  );
  late final _celebrate = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _dance = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final _bubble = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  Timer? _blinkTimer;
  Timer? _bubbleTimer;
  String? _currentDance;
  String? _activeBubbleId;
  String? _bubbleWord;
  bool _bubbleStill = false;
  int _bubbleIndex = 0;
  final _random = Random();

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    wornDance.addListener(_danceSelectionChanged);
    lessonCompletedPulse.addListener(_lessonCompleted);
    _scheduleBlink();
    if (widget.celebrateOnStart) _celebrate.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting: no idle bobbing.
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
      _effects.stop();
      _wave.reset();
      _celebrate.reset();
      _blink.reset();
      _bubble.stop();
    } else if (!_bob.isAnimating) {
      _bob.repeat();
      _effects.repeat();
    }
    _syncDance();
  }

  void _danceSelectionChanged() {
    if (widget.dance != null) return;
    _syncDance();
    setState(() {});
  }

  void _lessonCompleted() {
    if (widget.character != MascotCharacter.bimo || (widget.pet ?? wornPet.value) != 'pet_star') return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _celebrate.forward(from: 0);
  }

  void _syncDance() {
    final id = _danceId;
    if (_currentDance != id) {
      _dance.reset();
      _currentDance = id;
    }
    _dance.duration = _DancePose.duration(id);
    if (id == null || MediaQuery.disableAnimationsOf(context)) {
      _dance.reset();
    } else if (widget.danceLoop && !_dance.isAnimating) {
      _dance.repeat();
    }
  }

  /// The dance Bimo does: his own, or the player's.
  String? get _danceId {
    if (widget.character != MascotCharacter.bimo) return null;
    final id = widget.dance ?? wornDance.value;
    return id == null || id.isEmpty ? null : id;
  }

  /// A tap plays the selected choreography, or a wave without a dance.
  void _tapped() {
    _showBubble();
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (_danceId != null) {
      if (!widget.danceLoop) _dance.forward(from: 0);
    } else {
      _play(_wave);
    }
  }

  void _celebrateWithBubble() {
    _showBubble();
    _play(_celebrate);
  }

  void _waveWithBubble() {
    _showBubble();
    _play(_wave);
  }

  void _showBubble() {
    if (widget.character != MascotCharacter.bimo) return;
    final id = widget.bubble ?? wornBubble.value;
    final words = ShopItem.bubbleWords[id];
    if (words == null || words.isEmpty) return;
    _bubbleTimer?.cancel();
    setState(() {
      if (_activeBubbleId != id) _bubbleIndex = 0;
      _activeBubbleId = id;
      _bubbleWord = words[_bubbleIndex++ % words.length];
      _bubbleStill = MediaQuery.disableAnimationsOf(context);
    });
    if (_bubbleStill) {
      _bubbleTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => _bubbleStill = false);
      });
    } else {
      _bubble.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (old.danceLoop != widget.danceLoop) _dance.reset();
    _syncDance();
  }

  /// Blinks every 2-5 s; sometimes a quick double blink.
  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2000 + _random.nextInt(3000)), () async {
      await _blinkOnce();
      if (mounted && _random.nextDouble() < 0.25) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await _blinkOnce();
      }
      if (mounted) _scheduleBlink();
    });
  }

  Future<void> _blinkOnce() async {
    if (!mounted || _blink.isAnimating || MediaQuery.disableAnimationsOf(context)) return;
    await _blink.forward(from: 0);
    if (mounted) await _blink.reverse();
  }

  void _play(AnimationController c) {
    if (!MediaQuery.disableAnimationsOf(context)) c.forward(from: 0);
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller!._state = null;
    _blinkTimer?.cancel();
    _bubbleTimer?.cancel();
    wornDance.removeListener(_danceSelectionChanged);
    lessonCompletedPulse.removeListener(_lessonCompleted);
    _bob.dispose();
    _effects.dispose();
    _blink.dispose();
    _celebrate.dispose();
    _wave.dispose();
    _dance.dispose();
    _bubble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Only Bimo dresses up (the player's mascot).
    return ListenableBuilder(
      listenable: Listenable.merge([wornOutfits, wornPet, wornExpression, wornBubble]),
      builder: (context, _) => GestureDetector(
        onTap: _tapped,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(widget.size * 400 / 480, widget.size),
            painter: _MascotPainter(
              character: widget.character,
              mood: widget.mood,
              dark: dark,
              bob: _bob,
              effects: _effects,
              blink: _blink,
              celebrate: _celebrate,
              wave: _wave,
              dance: _dance,
              danceId: _danceId,
              danceLoop: widget.danceLoop && _dance.isAnimating,
              pet: widget.character == MascotCharacter.bimo ? widget.pet ?? wornPet.value : null,
              expression: widget.character == MascotCharacter.bimo ? widget.expression ?? wornExpression.value : null,
              bubble: _bubble,
              bubbleId: _activeBubbleId == (widget.bubble ?? wornBubble.value) ? _activeBubbleId : null,
              bubbleWord: _bubbleWord,
              bubbleStill: _bubbleStill,
              outfits: widget.character != MascotCharacter.bimo
                  ? const []
                  : widget.outfits ?? (widget.outfit == null ? wornOutfits.value : [if (widget.outfit!.isNotEmpty) widget.outfit!]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Colours for one character.
@immutable
class _Look {
  const _Look({
    required this.fill,
    required this.dark,
    required this.nail,
    required this.shoe,
    required this.cheek,
    required this.brow,
  });

  final Color fill;
  final Color dark;
  final Color nail;
  final Color shoe;
  final Color cheek;
  final Color brow;

  static const bimo = _Look(
    fill: Color(0xFF14B8A6),
    dark: Color(0xFF0F766E),
    nail: Color(0xFFCCFBF1),
    shoe: Color(0xFF2563EB),
    cheek: Color(0xE6FDA4AF),
    brow: Color(0xFF0F172A),
  );
  static const bima = _Look(
    fill: Color(0xFFFB923C),
    dark: Color(0xFFC2410C),
    nail: Color(0xFFFFEDD5),
    shoe: Color(0xFF8B5CF6),
    cheek: Color(0x59E11D48),
    brow: Color(0xFF0F172A),
  );
  static const kancil = _Look(
    fill: Color(0xFFB66A33),
    dark: Color(0xFF5C3317),
    nail: Color(0xFFFDE7C8), // muzzle and belly
    shoe: Color(0xFF0F172A), // hooves
    cheek: Color(0xE6FDA4AF),
    brow: Color(0xFF3F2A1D),
  );
}

/// Draws a mascot in the 400 x 480 space of its design file, scaled to fit.
/// The face is Bimo's (in bimo.svg coordinates), moved into place for Bima
/// and Sang Kancil, so every character has every expression.
class _MascotPainter extends CustomPainter {
  _MascotPainter({
    required this.character,
    required this.mood,
    required this.dark,
    required this.bob,
    required this.effects,
    required this.blink,
    required this.celebrate,
    required this.wave,
    required this.dance,
    required this.danceId,
    required this.danceLoop,
    required this.bubble,
    required this.bubbleStill,
    this.bubbleId,
    this.bubbleWord,
    this.pet,
    this.expression,
    this.outfits = const [],
  }) : super(repaint: Listenable.merge([bob, effects, blink, celebrate, wave, dance, bubble]));

  final MascotCharacter character;

  /// Shop outfit ids (Bimo only), at most one per slot.
  final List<String> outfits;
  final String? pet;
  final String? expression;
  final Animation<double> effects;
  final Animation<double> bubble;
  final String? bubbleId, bubbleWord;
  final bool bubbleStill;

  bool _wears(String id) => outfits.contains(id);
  final MascotMood mood;
  final bool dark;
  final Animation<double> bob, blink, celebrate, wave;
  final Animation<double> dance;
  final String? danceId;
  final bool danceLoop;
  _DancePose _pose = const _DancePose();

  static const _navy = Color(0xFF0F172A);
  static const _blue = Color(0xFF2563EB);
  static const _purple = Color(0xFF8B5CF6);

  _Look get _look => switch (character) {
    MascotCharacter.bimo => _Look.bimo,
    MascotCharacter.bima => _Look.bima,
    MascotCharacter.kancil => _Look.kancil,
  };

  Paint _fill(Color c) => Paint()..color = c;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  bool get _waving => wave.value > 0 && wave.value < 1;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / 400, size.height / 480);
    canvas.scale(scale);

    _pose = _DancePose.sample(danceId, dance.value, loop: danceLoop);

    final celebrating = celebrate.value > 0 && celebrate.value < 1;
    final c = celebrate.value;
    // Two hops, the second a bit lower.
    final jump = celebrating ? (sin(c * 2 * pi).abs() * 40 * (1 - c * 0.35)) : 0.0;
    final sleepy = mood == MascotMood.sleepy;
    final bobY = sin(bob.value * 2 * pi) * (sleepy ? 6 : 4) * (1 - _pose.energy);

    // Shadow stays on the ground and shrinks while jumping.
    final shadowScale = 1 - (jump + _pose.jump) / 150;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(200 + _pose.travel, 452), width: 184 * shadowScale, height: 24 * shadowScale),
      _fill((dark ? Colors.white : _navy).withValues(alpha: dark ? 0.08 : 0.12)),
    );

    // Meteors and nebula clouds pass behind Bimo.
    for (final id in outfits) {
      if (id == 'effect_meteor' || id == 'effect_cosmic') this._paintFloatingEffect(canvas, id);
    }

    canvas.save();
    canvas.translate(_pose.travel, bobY - jump - _pose.jump);
    if (character == MascotCharacter.kancil) {
      _kancil(canvas, celebrating ? c : null);
    } else {
      _legs(canvas);
      canvas.save();
      canvas.translate(200 + _pose.body.dx, 340 + _pose.body.dy);
      canvas.rotate(_pose.lean);
      canvas.scale(_pose.widthScale, _pose.stretch);
      canvas.translate(-200, -340);
      // Behind everything: the glow and a superhero's cape.
      if (_wears('glow')) _glow(canvas);
      if (_wears('cape')) _cape(canvas);
      if (_wears('dragon')) _dragonBack(canvas);
      _hand(canvas, celebrating ? c : null);
      // Palm accessories sit under the face.
      if (_pose.facingFront) _palmItems(canvas);
    }
    // The face, in Bimo's coordinates, moved onto this character.
    canvas.save();
    switch (character) {
      case MascotCharacter.bimo:
        break;
      case MascotCharacter.bima:
        canvas.translate(-2, -2);
      case MascotCharacter.kancil:
        canvas.translate(200, 214);
        canvas.scale(1.15);
        canvas.translate(-201, -276);
    }
    if (_pose.facingFront) _face(canvas, celebrating: celebrating);
    if ((mood == MascotMood.sad || mood == MascotMood.oops) && !celebrating) _sweat(canvas);
    canvas.restore();
    _frontItems(canvas, celebrating ? c : null);
    if (character != MascotCharacter.kancil) canvas.restore();
    canvas.restore();
    if (character == MascotCharacter.bimo) _paintPet(canvas);
    if (_wears('sparkles')) _twinkles(canvas);
    if (_wears('bubbles')) _bubbles(canvas);
    if (_wears('stars')) _orbitingStars(canvas);
    if (_wears('fireflies')) _fireflies(canvas);
    for (final id in outfits) {
      if (id.startsWith('effect_') && id != 'effect_meteor' && id != 'effect_cosmic') {
        this._paintFloatingEffect(canvas, id);
      }
    }

    if (celebrating) {
      _sparkles(canvas, c);
      _paintSpeechBubble(canvas);
      return;
    }
    switch (mood) {
      case MascotMood.sleepy:
        _zzz(canvas);
      case MascotMood.surprised:
        _exclaim(canvas);
      case MascotMood.thinking:
        _thinkDots(canvas);
      case MascotMood.love:
        _hearts(canvas);
      case MascotMood.proud:
        _cheer(canvas);
      case MascotMood.firedUp:
        _flame(canvas);
      case MascotMood.idea:
        _bulb(canvas);
      case MascotMood.idle || MascotMood.happy || MascotMood.sad || MascotMood.wink || MascotMood.oops:
        break;
    }
    _paintSpeechBubble(canvas);
  }

  // ---- Shop outfits (Bimo, in bimo.svg coordinates) -----------------------------

  void _palmItems(Canvas canvas) {
    for (final id in outfits) {
      switch (id) {
        case 'bowtie':
          _bowTie(canvas);
        case 'scarf':
          _scarf(canvas);
        case 'medal':
          _medal(canvas);
        case 'pin':
          _pin(canvas);
        case 'sash':
          _sash(canvas);
        case 'chefhat':
          _neckerchief(canvas);
          _costumeBody(canvas, id);
        case 'rainy' || 'doctor' || 'festival' || 'beach' || 'pajamas' || 'gardener' || 'astronaut' || 'cape':
          _costumeBody(canvas, id);
        case 'satchel':
          _satchel(canvas);
        case 'dragon':
          _dragonBelly(canvas);
      }
    }
  }

  /// Over the face: face, wrist and head items, then costumes.
  void _frontItems(Canvas canvas, double? celebrateT) {
    for (final id in outfits) {
      if (!_pose.facingFront) continue;
      switch (id) {
        case 'sunglasses':
          _sunglasses(canvas);
        case 'glasses':
          _glasses(canvas);
        case 'mask':
          _mask(canvas);
        case 'starglasses':
          _starGlasses(canvas);
        case 'beach':
          _sunglasses(canvas);
      }
    }
    for (final id in outfits) {
      switch (id) {
        case 'watch' || 'bracelet' || 'wristband' || 'bangle' || 'cometcuff' || 'gardener':
          _onThumb(canvas, celebrateT, id);
        case 'ring':
          _fingerTransform(canvas, const Rect.fromLTWH(202, 80, 42, 160), 2);
          _ring(canvas);
          canvas.restore();
      }
    }
    for (final id in outfits) {
      switch (id) {
        case 'partyhat':
          _partyHat(canvas);
        case 'headphones':
          _headphones(canvas);
        case 'bungaraya':
          _hibiscus(canvas, const Offset(272, 214), 1);
        case 'crown':
          _crown(canvas);
        case 'songkok':
          _songkok(canvas);
        case 'gradcap':
          _gradCap(canvas);
        case 'flowers':
          _flowerCrown(canvas);
        case 'pirate':
          _pirate(canvas);
        case 'wizard':
          _wizardHat(canvas);
        case 'cap':
          _cap(canvas);
        case 'tophat':
          _topHat(canvas);
        case 'beanie':
          _beanie(canvas);
        case 'hardhat':
          _hardHat(canvas);
        case 'froghat':
          _frogHat(canvas);
        case 'dragonhorns' || 'dragon':
          _dragonHorns(canvas);
        // Costumes.
        case 'cape':
          _mask(canvas, color: const Color(0xFFDC2626));
        case 'chefhat':
          _chefHat(canvas);
        case 'sherlock':
          _sherlock(canvas);
        case 'astronaut':
          _astronaut(canvas);
        case 'rainy' || 'doctor' || 'festival' || 'beach' || 'pajamas' || 'gardener':
          _costumeHead(canvas, id);
      }
    }
  }

  // ---- Effects --------------------------------------------------------------------

  /// A warm glow behind Bimo that breathes with the bob.
  void _glow(Canvas canvas) {
    final pulse = 0.85 + 0.15 * sin(bob.value * 2 * pi);
    const c = Offset(200, 250);
    final r = 210 * pulse;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFDE047).withValues(alpha: 0.75), const Color(0x00FDE047)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  /// A four-point twinkle.
  void _twinkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, _fill(color));
  }

  void _twinkles(Canvas canvas) {
    for (final (i, (p, r)) in const [
      (Offset(60, 120), 20.0),
      (Offset(340, 84), 24.0),
      (Offset(352, 320), 18.0),
      (Offset(46, 330), 22.0),
      (Offset(316, 196), 13.0),
    ].indexed) {
      final t = 0.5 + 0.5 * sin(bob.value * 2 * pi * 2 + i * 1.7);
      _twinkle(canvas, p, r * (0.8 + 0.6 * t), Color.lerp(const Color(0xFFEAB308), const Color(0xFFFDE047), t)!);
    }
  }

  void _bubbles(Canvas canvas) {
    for (var i = 0; i < 6; i++) {
      final t = (bob.value + i / 6) % 1;
      final x = 50 + i * 60 + sin((t + i) * 2 * pi) * 10;
      final y = 440 - t * 420;
      final r = 9.0 + (i % 3) * 4;
      final fade = sin(t * pi);
      canvas.drawCircle(Offset(x, y), r, _fill(const Color(0xFFBAE6FD).withValues(alpha: 0.25 * fade)));
      canvas.drawCircle(Offset(x, y), r, _stroke(const Color(0xFF38BDF8).withValues(alpha: 0.8 * fade), 2.5));
      canvas.drawCircle(Offset(x - r * 0.35, y - r * 0.35), r * 0.22, _fill(Colors.white.withValues(alpha: fade)));
    }
  }

  /// Three stars circling over Bimo's fingers.
  void _orbitingStars(Canvas canvas) {
    for (var i = 0; i < 3; i++) {
      final a = bob.value * 2 * pi + i * 2 * pi / 3;
      final p = Offset(200 + cos(a) * 150, 60 + sin(a) * 26);
      final star = Path();
      for (var k = 0; k < 10; k++) {
        final len = k.isEven ? 16.0 : 7.0;
        final b = -pi / 2 + k * pi / 5;
        final q = p + Offset(cos(b) * len, sin(b) * len);
        k == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(star..close(), _fill(const Color(0xFFFACC15)));
      canvas.drawPath(star, _stroke(const Color(0xFFCA8A04), 2));
    }
  }

  // ---- Wrist (on the thumb, Bimo's arm) -------------------------------------------

  double _thumbAngle(double? celebrateT) {
    var angle = -38 * pi / 180 + _pose.thumb;
    if (_waving) angle += sin(wave.value * 4 * pi) * 0.45 * (1 - wave.value);
    if (celebrateT != null) angle += sin(celebrateT * 6 * pi) * 0.4;
    return angle;
  }

  void _onThumb(Canvas canvas, double? celebrateT, String id) {
    canvas.save();
    canvas.translate(122, 300);
    canvas.rotate(_thumbAngle(celebrateT));
    canvas.translate(-122, -300);
    // Across the thumb, near where it meets the palm.
    const band = Rect.fromLTRB(97, 262, 147, 280);
    switch (id) {
      case 'gardener':
        final glove = RRect.fromLTRBR(99, 199, 145, 269, const Radius.circular(18));
        canvas.drawRRect(glove, _fill(const Color(0xFFFDE68A)));
        canvas.drawRRect(glove, _stroke(const Color(0xFFB45309), 3));
        canvas.drawRect(const Rect.fromLTRB(98, 260, 146, 276), _fill(const Color(0xFF22C55E)));
      case 'cometcuff':
        _cometCuff(canvas);
      case 'watch':
        canvas.drawRRect(RRect.fromRectAndRadius(band, const Radius.circular(6)), _fill(const Color(0xFF1F2937)));
        canvas.drawCircle(const Offset(122, 271), 15, _fill(const Color(0xFF94A3B8)));
        canvas.drawCircle(const Offset(122, 271), 11, _fill(const Color(0xFF0EA5E9)));
        canvas.drawLine(const Offset(122, 271), const Offset(116, 266), _stroke(Colors.white, 2.5));
        canvas.drawLine(const Offset(122, 271), const Offset(129, 265), _stroke(Colors.white, 2));
      case 'bracelet':
        const beads = [Color(0xFFEF4444), Color(0xFFF59E0B), Color(0xFF22C55E), Color(0xFF3B82F6), Color(0xFFA855F7)];
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(Offset(102 + i * 10.0, 271), 6.5, _fill(beads[i]));
          canvas.drawCircle(Offset(100 + i * 10.0, 269), 2, _fill(Colors.white.withValues(alpha: 0.7)));
        }
      case 'wristband':
        final rr = RRect.fromRectAndRadius(band.inflate(3), const Radius.circular(8));
        canvas.drawRRect(rr, _fill(const Color(0xFF22C55E)));
        canvas.drawRect(const Rect.fromLTRB(96, 268, 148, 274), _fill(Colors.white));
        canvas.drawRRect(rr, _stroke(const Color(0xFF15803D), 3));
      case 'bangle':
        final rr = RRect.fromRectAndRadius(const Rect.fromLTRB(96, 265, 148, 277), const Radius.circular(6));
        canvas.drawRRect(rr, _fill(const Color(0xFFFACC15)));
        canvas.drawRRect(rr, _stroke(const Color(0xFFB45309), 2.5));
        canvas.drawLine(
          const Offset(104, 268),
          const Offset(118, 268),
          _stroke(Colors.white.withValues(alpha: 0.8), 2),
        );
    }
    canvas.restore();
  }

  // ---- Palm -----------------------------------------------------------------------

  /// A round "I love BIM" badge pinned to the palm.
  void _pin(Canvas canvas) {
    const c = Offset(140, 232);
    canvas.drawCircle(c, 19, _fill(Colors.white));
    canvas.drawCircle(c, 19, _stroke(const Color(0xFFE11D48), 4));
    _heart(canvas, c + const Offset(0, 1), 0.5, const Color(0xFFF43F5E), const Color(0xFFBE123C));
  }

  /// A batik sash across the palm (the face is drawn over it).
  void _sash(Canvas canvas) {
    canvas.save();
    canvas.clipRRect(RRect.fromLTRBR(106, 196, 296, 376, const Radius.circular(72)));
    canvas.translate(201, 300);
    canvas.rotate(28 * pi / 180);
    const band = Rect.fromLTRB(-150, -18, 150, 18);
    canvas.drawRect(band, _fill(const Color(0xFFB45309)));
    for (var x = -150.0; x < 150; x += 24) {
      canvas.drawCircle(Offset(x, 0), 6, _fill(const Color(0xFFFDE68A)));
      canvas.drawCircle(Offset(x + 12, -10), 3, _fill(const Color(0xFF7C2D12)));
      canvas.drawCircle(Offset(x + 12, 10), 3, _fill(const Color(0xFF7C2D12)));
    }
    canvas.drawLine(const Offset(-150, -18), const Offset(150, -18), _stroke(const Color(0xFF78350F), 3));
    canvas.drawLine(const Offset(-150, 18), const Offset(150, 18), _stroke(const Color(0xFF78350F), 3));
    canvas.restore();
  }

  /// The chef's red neckerchief (with the chef hat).
  void _neckerchief(Canvas canvas) {
    final tie = Path()
      ..moveTo(150, 352)
      ..quadraticBezierTo(201, 372, 252, 352)
      ..lineTo(201, 392)
      ..close();
    canvas.drawPath(tie, _fill(const Color(0xFFDC2626)));
    canvas.drawPath(tie, _stroke(const Color(0xFF991B1B), 3));
    canvas.drawCircle(const Offset(201, 364), 7, _fill(const Color(0xFFB91C1C)));
  }

  // ---- More hats ------------------------------------------------------------------

  void _beanie(Canvas canvas) {
    const wool = Color(0xFFF97316);
    canvas.save();
    canvas.translate(198, 92);
    canvas.rotate(-5 * pi / 180);
    final dome = Path()
      ..moveTo(-46, 0)
      ..quadraticBezierTo(-46, -56, 0, -56)
      ..quadraticBezierTo(46, -56, 46, 0)
      ..close();
    canvas.drawPath(dome, _fill(wool));
    canvas.save();
    canvas.clipPath(dome);
    for (var x = -40.0; x <= 40; x += 10) {
      canvas.drawLine(Offset(x, -60), Offset(x, 0), _stroke(const Color(0xFFEA580C), 3));
    }
    canvas.restore();
    canvas.drawRRect(RRect.fromLTRBR(-50, -12, 50, 8, const Radius.circular(8)), _fill(const Color(0xFFFDBA74)));
    canvas.drawCircle(const Offset(0, -60), 12, _fill(Colors.white));
    canvas.drawCircle(const Offset(0, -60), 12, _stroke(const Color(0xFFCBD5E1), 2.5));
    canvas.restore();
  }

  void _hardHat(Canvas canvas) {
    const yellow = Color(0xFFFACC15);
    const dark = Color(0xFFCA8A04);
    canvas.save();
    canvas.translate(196, 88);
    canvas.rotate(-5 * pi / 180);
    canvas.drawRRect(RRect.fromLTRBR(-58, -6, 58, 8, const Radius.circular(7)), _fill(yellow));
    canvas.drawRRect(RRect.fromLTRBR(-58, -6, 58, 8, const Radius.circular(7)), _stroke(dark, 3));
    final dome = Path()
      ..moveTo(-44, -2)
      ..quadraticBezierTo(-44, -56, 0, -56)
      ..quadraticBezierTo(44, -56, 44, -2)
      ..close();
    canvas.drawPath(dome, _fill(yellow));
    canvas.drawPath(dome, _stroke(dark, 3));
    canvas.drawRRect(RRect.fromLTRBR(-7, -56, 7, -4, const Radius.circular(5)), _fill(const Color(0xFFFDE047)));
    canvas.drawLine(const Offset(-26, -40), const Offset(-30, -12), _stroke(Colors.white.withValues(alpha: 0.6), 4));
    canvas.restore();
  }

  // ---- Shoes ----------------------------------------------------------------------

  /// A shoe at [x] ([shine] marks the toe side), or Bimo's own blue ones.
  void _shoe(Canvas canvas, double x, double shine) {
    final toe = shine < x ? -1.0 : 1.0;
    String? shoes;
    for (final id in outfits) {
      if (const {'selipar', 'sneakers', 'boots', 'skates', 'goldshoes', 'moonboots'}.contains(id)) shoes = id;
    }
    if (shoes == null && _costumeShoe(canvas, x, toe)) return;
    switch (shoes) {
      case 'moonboots':
        _moonBoot(canvas, x, toe);
      case 'selipar':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, 442), width: 58, height: 12),
            const Radius.circular(6),
          ),
          _fill(const Color(0xFF2563EB)),
        );
        canvas.drawLine(Offset(x - 12, 436), Offset(x + toe * 6, 428), _stroke(Colors.white, 4));
        canvas.drawLine(Offset(x + 12, 436), Offset(x + toe * 6, 428), _stroke(Colors.white, 4));
      case 'sneakers':
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 432), width: 56, height: 30), _fill(const Color(0xFFDC2626)));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, 444), width: 60, height: 10),
            const Radius.circular(5),
          ),
          _fill(Colors.white),
        );
        for (final dx in [-6.0, 4.0]) {
          canvas.drawLine(Offset(x + dx, 422), Offset(x + dx + 6, 428), _stroke(Colors.white, 3));
        }
      case 'boots':
        canvas.drawRRect(
          RRect.fromLTRBR(x - 16, 398, x + 16, 440, const Radius.circular(8)),
          _fill(const Color(0xFF92400E)),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x + toe * 10, 436), width: 50, height: 22),
          _fill(const Color(0xFF92400E)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x + toe * 6, 446), width: 58, height: 8),
            const Radius.circular(4),
          ),
          _fill(const Color(0xFF451A03)),
        );
        canvas.drawRect(Rect.fromLTRB(x - 16, 400, x + 16, 406), _fill(const Color(0xFFD97706)));
      case 'skates':
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 428), width: 54, height: 30), _fill(const Color(0xFFEC4899)));
        canvas.drawRect(Rect.fromLTRB(x - 24, 438, x + 24, 444), _fill(const Color(0xFF64748B)));
        for (final dx in [-16.0, 16.0]) {
          canvas.drawCircle(Offset(x + dx, 448), 7, _fill(const Color(0xFFFACC15)));
          canvas.drawCircle(Offset(x + dx, 448), 2.5, _fill(const Color(0xFF64748B)));
        }
      case 'goldshoes':
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 434), width: 54, height: 28),
          Paint()
            ..shader = const LinearGradient(colors: [Color(0xFFFDE047), Color(0xFFF59E0B)])
                .createShader(Rect.fromCenter(center: Offset(x, 434), width: 54, height: 28)),
        );
        _twinkle(canvas, Offset(shine, 426), 7, Colors.white);
      default:
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 434), width: 52, height: 28), _fill(_look.shoe));
        canvas.drawOval(
          Rect.fromCenter(center: Offset(shine, 429), width: 18, height: 8),
          _fill(Colors.white.withValues(alpha: 0.5)),
        );
    }
  }

  /// A superhero eye mask, with holes so the eyes still show.
  void _mask(Canvas canvas, {Color color = const Color(0xFF1E293B)}) {
    final dark = color;
    // Ties at the back.
    canvas.drawLine(const Offset(274, 268), const Offset(304, 254), _stroke(dark, 7));
    canvas.drawLine(const Offset(274, 276), const Offset(302, 290), _stroke(dark, 7));
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(RRect.fromLTRBR(124, 252, 278, 302, const Radius.circular(24)))
      ..addOval(Rect.fromCenter(center: const Offset(168, 277), width: 40, height: 46))
      ..addOval(Rect.fromCenter(center: const Offset(234, 277), width: 40, height: 46));
    canvas.drawPath(mask, _fill(dark));
    canvas.drawLine(const Offset(140, 262), const Offset(152, 258), _stroke(Colors.white.withValues(alpha: 0.3), 4));
  }

  /// A small five-petal flower.
  void _flower(Canvas canvas, Offset c, Color petal, double r) {
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * pi / 5 - pi / 2;
      canvas.drawCircle(c + Offset(cos(a) * r * 0.6, sin(a) * r * 0.6), r * 0.55, _fill(petal));
    }
    canvas.drawCircle(c, r * 0.38, _fill(const Color(0xFFFACC15)));
  }

  /// A flower on top of every finger.
  void _flowerCrown(Canvas canvas) {
    const leaf = Color(0xFF22C55E);
    for (final (c, petal) in const [
      (Offset(135, 98), Color(0xFFF9A8D4)),
      (Offset(179, 72), Colors.white),
      (Offset(223, 82), Color(0xFFC4B5FD)),
      (Offset(265, 114), Color(0xFFFDA4AF)),
    ]) {
      canvas.drawOval(Rect.fromCenter(center: c + const Offset(12, 8), width: 16, height: 8), _fill(leaf));
      _flower(canvas, c, petal, 19);
    }
  }

  void _pirate(Canvas canvas) {
    const black = Color(0xFF111827);
    // Eyepatch over one eye, strap across.
    canvas.drawLine(const Offset(126, 250), const Offset(290, 266), _stroke(black, 5));
    canvas.drawOval(Rect.fromCenter(center: const Offset(168, 278), width: 42, height: 38), _fill(black));
    // The hat.
    canvas.save();
    canvas.translate(184, 84);
    canvas.rotate(-5 * pi / 180);
    final crown = Path()
      ..moveTo(-50, 2)
      ..quadraticBezierTo(-46, -50, 0, -52)
      ..quadraticBezierTo(46, -50, 50, 2)
      ..close();
    canvas.drawPath(crown, _fill(black));
    // Upturned brim.
    final brim = Path()
      ..moveTo(-66, -14)
      ..quadraticBezierTo(0, 22, 66, -14)
      ..quadraticBezierTo(0, 6, -66, -14)
      ..close();
    canvas.drawPath(brim, _fill(black));
    canvas.drawPath(brim, _stroke(const Color(0xFFFACC15), 3));
    // Skull and crossbones.
    final bone = _stroke(Colors.white, 4);
    canvas.drawLine(const Offset(-12, -14), const Offset(12, -30), bone);
    canvas.drawLine(const Offset(-12, -30), const Offset(12, -14), bone);
    canvas.drawCircle(const Offset(0, -28), 8, _fill(Colors.white));
    canvas.drawCircle(const Offset(-3, -29), 2, _fill(black));
    canvas.drawCircle(const Offset(3, -29), 2, _fill(black));
    canvas.restore();
  }

  void _wizardHat(Canvas canvas) {
    const purple = Color(0xFF7C3AED);
    const dark = Color(0xFF4C1D95);
    canvas.save();
    canvas.translate(182, 100);
    canvas.rotate(-6 * pi / 180);
    final cone = Path()
      ..moveTo(-36, -4)
      ..lineTo(-8, -62)
      ..quadraticBezierTo(4, -88, 36, -84)
      ..quadraticBezierTo(14, -74, 12, -58)
      ..lineTo(36, -4)
      ..close();
    canvas.drawPath(cone, _fill(purple));
    canvas.drawPath(cone, _stroke(dark, 3));
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 116, height: 22), _fill(dark));
    // Stars and a moon.
    for (final (p, r) in const [(Offset(-10, -24), 6.0), (Offset(14, -40), 4.5), (Offset(6, -12), 3.5)]) {
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final len = i.isEven ? r : r * 0.45;
        final a = -pi / 2 + i * pi / 5;
        final q = p + Offset(cos(a) * len, sin(a) * len);
        i == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(star..close(), _fill(const Color(0xFFFACC15)));
    }
    canvas.restore();
  }

  /// A glass space helmet round Bimo, with a collar.
  void _astronaut(Canvas canvas) {
    final glass = Rect.fromCenter(center: const Offset(198, 222), width: 280, height: 330);
    canvas.drawOval(glass, _fill(const Color(0x22BAE6FD)));
    canvas.drawOval(glass, _stroke(const Color(0xFFCBD5E1), 9));
    canvas.drawArc(glass.deflate(22), -2.5, 0.8, false, _stroke(Colors.white.withValues(alpha: 0.8), 7));
    final collar = RRect.fromLTRBR(104, 360, 296, 394, const Radius.circular(16));
    canvas.drawRRect(collar, _fill(const Color(0xFFE2E8F0)));
    canvas.drawRRect(collar, _stroke(const Color(0xFF94A3B8), 4));
    canvas.drawCircle(const Offset(150, 377), 6, _fill(const Color(0xFFDC2626)));
    canvas.drawCircle(const Offset(250, 377), 6, _fill(const Color(0xFF2563EB)));
  }

  /// Sherlock Holmes: a checked deerstalker and a magnifying glass.
  void _sherlock(Canvas canvas) {
    const tweed = Color(0xFFA16207);
    const dark = Color(0xFF713F12);
    const check = Color(0xFF78350F);
    canvas.save();
    canvas.translate(198, 88);
    canvas.rotate(-6 * pi / 180);
    // Brims front and back.
    for (final dir in [-1.0, 1.0]) {
      final brim = Path()
        ..moveTo(dir * 30, 0)
        ..quadraticBezierTo(dir * 66, 2, dir * 70, 12)
        ..quadraticBezierTo(dir * 50, 14, dir * 26, 8)
        ..close();
      canvas.drawPath(brim, _fill(tweed));
      canvas.drawPath(brim, _stroke(dark, 3));
    }
    final dome = Path()
      ..moveTo(-46, 6)
      ..quadraticBezierTo(-46, -54, 0, -54)
      ..quadraticBezierTo(46, -54, 46, 6)
      ..close();
    canvas.drawPath(dome, _fill(tweed));
    // The check pattern.
    canvas.save();
    canvas.clipPath(dome);
    for (var x = -48.0; x <= 48; x += 12) {
      canvas.drawLine(Offset(x, -56), Offset(x, 8), _stroke(check.withValues(alpha: 0.55), 3));
    }
    for (var y = -50.0; y <= 6; y += 12) {
      canvas.drawLine(Offset(-48, y), Offset(48, y), _stroke(check.withValues(alpha: 0.55), 3));
    }
    canvas.restore();
    canvas.drawPath(dome, _stroke(dark, 4));
    // Ear flaps tied up in a bow on top.
    canvas.drawLine(const Offset(-30, -38), const Offset(-6, -56), _stroke(dark, 4));
    canvas.drawLine(const Offset(30, -38), const Offset(6, -56), _stroke(dark, 4));
    canvas.drawOval(Rect.fromCenter(center: const Offset(-9, -60), width: 16, height: 9), _fill(dark));
    canvas.drawOval(Rect.fromCenter(center: const Offset(9, -60), width: 16, height: 9), _fill(dark));
    canvas.drawCircle(const Offset(0, -60), 4, _fill(dark));
    canvas.restore();
    // Magnifying glass, held up by the thumb.
    canvas.save();
    canvas.translate(78, 214);
    canvas.rotate(0.5);
    canvas.drawRRect(RRect.fromLTRBR(-6, 26, 6, 70, const Radius.circular(5)), _fill(dark));
    canvas.drawCircle(Offset.zero, 30, _fill(const Color(0x5593C5FD)));
    canvas.drawCircle(Offset.zero, 30, _stroke(const Color(0xFF475569), 7));
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 20),
      -2.6,
      1.1,
      false,
      _stroke(Colors.white.withValues(alpha: 0.85), 4),
    );
    canvas.restore();
  }

  void _cap(Canvas canvas) {
    const blue = Color(0xFF2563EB);
    const dark = Color(0xFF1E40AF);
    canvas.save();
    canvas.translate(200, 84);
    canvas.rotate(-8 * pi / 180);
    // Visor out to the side.
    canvas.drawOval(Rect.fromCenter(center: const Offset(46, 2), width: 70, height: 16), _fill(dark));
    final dome = Path()
      ..moveTo(-48, 6)
      ..quadraticBezierTo(-48, -56, 0, -56)
      ..quadraticBezierTo(48, -56, 48, 6)
      ..close();
    canvas.drawPath(dome, _fill(blue));
    canvas.drawPath(dome, _stroke(dark, 4));
    canvas.drawLine(const Offset(0, -56), const Offset(0, 4), _stroke(dark.withValues(alpha: 0.5), 3));
    canvas.drawCircle(const Offset(0, -56), 6, _fill(dark));
    // Front logo.
    canvas.drawCircle(const Offset(-18, -22), 9, _fill(Colors.white));
    canvas.drawCircle(const Offset(-18, -22), 4, _fill(const Color(0xFFF59E0B)));
    canvas.restore();
  }

  void _chefHat(Canvas canvas) {
    const white = Colors.white;
    const line = Color(0xFF94A3B8);
    canvas.save();
    canvas.translate(200, 92);
    canvas.rotate(-5 * pi / 180);
    final puff = Path.combine(
      PathOperation.union,
      Path.combine(
        PathOperation.union,
        Path()..addOval(Rect.fromCircle(center: const Offset(-26, -38), radius: 22)),
        Path()..addOval(Rect.fromCircle(center: const Offset(0, -48), radius: 25)),
      ),
      Path.combine(
        PathOperation.union,
        Path()..addOval(Rect.fromCircle(center: const Offset(26, -38), radius: 22)),
        Path()..addRect(const Rect.fromLTRB(-40, -38, 40, -8)),
      ),
    );
    canvas.drawPath(puff, _fill(white));
    canvas.drawPath(puff, _stroke(line, 4));
    final band = RRect.fromLTRBR(-42, -12, 42, 10, const Radius.circular(4));
    canvas.drawRRect(band, _fill(white));
    canvas.drawRRect(band, _stroke(line, 4));
    for (final x in [-20.0, 0.0, 20.0]) {
      canvas.drawLine(Offset(x, -8), Offset(x, -26), _stroke(line.withValues(alpha: 0.6), 3));
    }
    canvas.restore();
  }

  void _ring(Canvas canvas) {
    const gold = Color(0xFFFACC15);
    // Round the ring finger, just above the palm.
    final band = RRect.fromLTRBR(201, 176, 245, 190, const Radius.circular(7));
    canvas.drawRRect(band, _fill(gold));
    canvas.drawRRect(band, _stroke(const Color(0xFFB45309), 3));
    final gem = Path()
      ..moveTo(223, 150)
      ..lineTo(242, 166)
      ..lineTo(223, 184)
      ..lineTo(204, 166)
      ..close();
    canvas.drawPath(gem, _fill(const Color(0xFFA5F3FC)));
    canvas.drawPath(gem, _stroke(const Color(0xFF0891B2), 3));
    // Sparkle.
    final s = _stroke(Colors.white, 3);
    canvas.drawLine(const Offset(254, 140), const Offset(254, 156), s);
    canvas.drawLine(const Offset(246, 148), const Offset(262, 148), s);
  }

  void _topHat(Canvas canvas) {
    const black = Color(0xFF111827);
    canvas.save();
    canvas.translate(180, 80);
    canvas.rotate(-7 * pi / 180);
    canvas.drawRRect(RRect.fromLTRBR(-28, -62, 28, 0, const Radius.circular(5)), _fill(black));
    canvas.drawRect(const Rect.fromLTRB(-28, -18, 28, -8), _fill(const Color(0xFFDC2626)));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 0), width: 92, height: 18), _fill(black));
    canvas.drawLine(const Offset(-18, -54), const Offset(-18, -24), _stroke(Colors.white.withValues(alpha: 0.2), 5));
    canvas.restore();
  }

  void _glasses(Canvas canvas) {
    final frame = _stroke(const Color(0xFF7C2D12), 5);
    canvas.drawLine(const Offset(144, 270), const Offset(110, 260), frame);
    canvas.drawLine(const Offset(258, 270), const Offset(292, 260), frame);
    canvas.drawArc(Rect.fromCenter(center: const Offset(201, 274), width: 20, height: 14), pi, pi, false, frame);
    for (final cx in [168.0, 234.0]) {
      final lens = Rect.fromCircle(center: Offset(cx, 276), radius: 26);
      canvas.drawOval(lens, _fill(const Color(0x332563EB)));
      canvas.drawOval(lens, frame);
      canvas.drawArc(lens.deflate(6), -2.4, 0.9, false, _stroke(Colors.white.withValues(alpha: 0.8), 3));
    }
  }

  void _scarf(Canvas canvas) {
    const red = Color(0xFFDC2626);
    const dark = Color(0xFF991B1B);
    // The tail, hanging down one side.
    canvas.save();
    canvas.translate(246, 362);
    canvas.rotate(-0.15);
    final tail = RRect.fromLTRBR(-12, 0, 12, 62, const Radius.circular(6));
    canvas.drawRRect(tail, _fill(red));
    canvas.drawRRect(tail, _stroke(dark, 3));
    for (final y in [16.0, 34.0]) {
      canvas.drawLine(Offset(-11, y), Offset(11, y), _stroke(Colors.white, 5));
    }
    for (var x = -9.0; x <= 9; x += 6) {
      canvas.drawLine(Offset(x, 62), Offset(x, 72), _stroke(red, 3));
    }
    canvas.restore();
    // Wrapped round the wrist.
    final band = RRect.fromLTRBR(126, 348, 276, 374, const Radius.circular(13));
    canvas.drawRRect(band, _fill(red));
    canvas.save();
    canvas.clipRRect(band);
    for (var x = 140.0; x < 276; x += 28) {
      canvas.drawLine(Offset(x, 348), Offset(x - 10, 374), _stroke(Colors.white, 6));
    }
    canvas.restore();
    canvas.drawRRect(band, _stroke(dark, 4));
  }

  void _medal(Canvas canvas) {
    const gold = Color(0xFFFACC15);
    const rim = Color(0xFFB45309);
    // Ribbon from the bottom of the palm.
    for (final (x, color) in [(184.0, _blue), (218.0, const Color(0xFFDC2626))]) {
      final strap = Path()
        ..moveTo(x - 10, 360)
        ..lineTo(x + 10, 360)
        ..lineTo(x < 201 ? 205 : 211, 400)
        ..lineTo(x < 201 ? 191 : 197, 400)
        ..close();
      canvas.drawPath(strap, _fill(color));
    }
    const c = Offset(201, 414);
    canvas.drawCircle(c, 26, _fill(gold));
    canvas.drawCircle(c, 26, _stroke(rim, 5));
    canvas.drawCircle(c, 17, _stroke(rim.withValues(alpha: 0.6), 3));
    // A little star.
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 12.0 : 5.0;
      final a = -pi / 2 + i * pi / 5;
      final p = c + Offset(cos(a) * r, sin(a) * r);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), _fill(rim));
  }

  void _songkok(Canvas canvas) {
    canvas.save();
    canvas.translate(184, 82);
    canvas.rotate(-6 * pi / 180);
    final cap = RRect.fromLTRBAndCorners(
      -44,
      -50,
      44,
      6,
      topLeft: const Radius.elliptical(44, 14),
      topRight: const Radius.elliptical(44, 14),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(
      cap,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF111827), Color(0xFF374151), Color(0xFF111827)])
            .createShader(cap.outerRect),
    );
    canvas.drawRRect(cap, _stroke(Colors.black, 3));
    // Velvet sheen.
    canvas.drawLine(const Offset(-28, -36), const Offset(-28, -4), _stroke(Colors.white.withValues(alpha: 0.18), 6));
    canvas.restore();
  }

  void _gradCap(Canvas canvas) {
    const black = Color(0xFF111827);
    canvas.save();
    canvas.translate(179, 74);
    canvas.rotate(-8 * pi / 180);
    canvas.drawRRect(RRect.fromLTRBR(-22, -16, 22, 6, const Radius.circular(4)), _fill(black));
    final board = Path()
      ..moveTo(-48, -20)
      ..lineTo(0, -38)
      ..lineTo(48, -20)
      ..lineTo(0, -4)
      ..close();
    canvas.drawPath(board, _fill(const Color(0xFF1F2937)));
    canvas.drawPath(board, _stroke(black, 3));
    // Gold tassel.
    const gold = Color(0xFFFACC15);
    canvas.drawLine(const Offset(0, -21), const Offset(36, -16), _stroke(gold, 3));
    canvas.drawLine(const Offset(36, -16), const Offset(38, 8), _stroke(gold, 3));
    canvas.drawRRect(RRect.fromLTRBR(33, 6, 43, 22, const Radius.circular(3)), _fill(gold));
    canvas.drawCircle(const Offset(0, -21), 4, _fill(gold));
    canvas.restore();
  }

  /// Behind Bimo: drawn before the legs and hand.
  void _cape(Canvas canvas) {
    final cape = Path()
      ..moveTo(130, 230)
      ..quadraticBezierTo(201, 214, 272, 230)
      ..quadraticBezierTo(318, 340, 334, 438)
      ..quadraticBezierTo(300, 424, 268, 442)
      ..quadraticBezierTo(234, 426, 201, 444)
      ..quadraticBezierTo(168, 426, 134, 442)
      ..quadraticBezierTo(102, 424, 68, 438)
      ..quadraticBezierTo(84, 340, 130, 230)
      ..close();
    canvas.drawPath(
      cape,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB91C1C), Color(0xFFEF4444)],
        ).createShader(const Rect.fromLTWH(68, 214, 266, 230)),
    );
    canvas.drawPath(cape, _stroke(const Color(0xFF7F1D1D), 4));
  }

  void _sunglasses(Canvas canvas) {
    final frame = _stroke(_navy, 6);
    canvas.drawLine(const Offset(144, 268), const Offset(110, 258), frame);
    canvas.drawLine(const Offset(258, 268), const Offset(292, 258), frame);
    canvas.drawLine(const Offset(192, 270), const Offset(210, 270), frame);
    for (final cx in [168.0, 234.0]) {
      final lens = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 279), width: 52, height: 38),
        const Radius.circular(14),
      );
      canvas.drawRRect(
        lens,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF334155), Color(0xFF0F172A)],
          ).createShader(lens.outerRect),
      );
      canvas.drawRRect(lens, frame);
      // Shine.
      canvas.drawLine(Offset(cx - 14, 270), Offset(cx - 4, 266), _stroke(Colors.white.withValues(alpha: 0.6), 4));
    }
  }

  void _bowTie(Canvas canvas) {
    const red = Color(0xFFE11D48);
    const dark = Color(0xFF9F1239);
    const c = Offset(201, 370);
    for (final dir in [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + dir * 38, c.dy - 20)
        ..quadraticBezierTo(c.dx + dir * 46, c.dy, c.dx + dir * 38, c.dy + 20)
        ..close();
      canvas.drawPath(wing, _fill(red));
      canvas.drawPath(wing, _stroke(dark, 4));
      // Polka dots.
      canvas.drawCircle(Offset(c.dx + dir * 26, c.dy - 4), 3.5, _fill(Colors.white.withValues(alpha: 0.8)));
      canvas.drawCircle(Offset(c.dx + dir * 32, c.dy + 9), 3, _fill(Colors.white.withValues(alpha: 0.8)));
    }
    final knot = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 20, height: 24), const Radius.circular(7));
    canvas.drawRRect(knot, _fill(red));
    canvas.drawRRect(knot, _stroke(dark, 4));
  }

  void _partyHat(Canvas canvas) {
    canvas.save();
    // On the middle finger, tipped a little.
    canvas.translate(179, 76);
    canvas.rotate(-10 * pi / 180);
    final cone = Path()
      ..moveTo(-30, 4)
      ..lineTo(30, 4)
      ..lineTo(0, -54)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)])
            .createShader(const Rect.fromLTWH(-30, -54, 60, 58)),
    );
    canvas.save();
    canvas.clipPath(cone);
    for (final y in [-34.0, -12.0]) {
      canvas.drawLine(Offset(-30, y + 12), Offset(30, y - 8), _stroke(const Color(0xFFFACC15), 7));
    }
    canvas.restore();
    canvas.drawPath(cone, _stroke(const Color(0xFF6D28D9), 4));
    canvas.drawCircle(const Offset(0, -56), 10, _fill(const Color(0xFFFACC15)));
    canvas.drawCircle(const Offset(0, -56), 10, _stroke(const Color(0xFFCA8A04), 3));
    canvas.restore();
  }

  void _headphones(Canvas canvas) {
    const band = Color(0xFF334155);
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(201, 262), width: 214, height: 420),
      pi,
      pi,
      false,
      _stroke(band, 14),
    );
    for (final x in [94.0, 308.0]) {
      final cup = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, 272), width: 34, height: 68),
        const Radius.circular(16),
      );
      canvas.drawRRect(cup, _fill(_blue));
      canvas.drawRRect(cup, _stroke(band, 5));
      canvas.drawLine(Offset(x, 252), Offset(x, 292), _stroke(Colors.white.withValues(alpha: 0.45), 5));
    }
  }

  /// A red bunga raya (hibiscus), as worn by Bimo and on the avatar frame.
  void _hibiscus(Canvas canvas, Offset c, double scale) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.rotate(i * 2 * pi / 5);
      final petal = Rect.fromCenter(center: const Offset(0, -17), width: 26, height: 30);
      canvas.drawOval(petal, _fill(const Color(0xFFEF4444)));
      canvas.drawOval(petal, _stroke(const Color(0xFFB91C1C), 3));
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 6, _fill(const Color(0xFF9F1239)));
    // The long stamen with pollen.
    canvas.drawLine(Offset.zero, const Offset(-14, -26), _stroke(const Color(0xFFFDE68A), 4));
    for (final p in [const Offset(-14, -28), const Offset(-19, -24), const Offset(-10, -31)]) {
      canvas.drawCircle(p, 3, _fill(const Color(0xFFFACC15)));
    }
    canvas.restore();
  }

  void _crown(Canvas canvas) {
    canvas.save();
    canvas.translate(180, 46);
    canvas.rotate(-6 * pi / 180);
    final crown = Path()
      ..moveTo(-38, 22)
      ..lineTo(-38, -12)
      ..lineTo(-19, 4)
      ..lineTo(0, -26)
      ..lineTo(19, 4)
      ..lineTo(38, -12)
      ..lineTo(38, 22)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
        ).createShader(const Rect.fromLTWH(-38, -26, 76, 48)),
    );
    canvas.drawPath(crown, _stroke(const Color(0xFFB45309), 4));
    canvas.drawCircle(const Offset(0, 10), 6, _fill(const Color(0xFFE11D48)));
    canvas.drawCircle(const Offset(-22, 12), 4.5, _fill(_blue));
    canvas.drawCircle(const Offset(22, 12), 4.5, _fill(const Color(0xFF22C55E)));
    for (final p in [const Offset(-38, -14), const Offset(0, -28), const Offset(38, -14)]) {
      canvas.drawCircle(p, 5, _fill(const Color(0xFFFEF3C7)));
    }
    canvas.restore();
  }

  // ---- Hands (Bimo, and Bima mirrored) -------------------------------------------

  void _legs(Canvas canvas) {
    final color = dark ? const Color(0xFF64748B) : _navy;
    for (final (x, shoeX, shineX, side) in [(160.0, 164.0, 156.0, -1.0), (218.0, 236.0, 244.0, 1.0)]) {
      final foot = side < 0 ? _pose.leftFoot : _pose.rightFoot;
      final toe = side < 0 ? _pose.leftToe : _pose.rightToe;
      if (_pose.energy == 0) {
        canvas.drawRRect(RRect.fromLTRBR(x, 360, x + 22, 430, const Radius.circular(11)), _fill(color));
      } else {
        // The hip follows the palm; the ankle follows its own step. The
        // knee bends between them instead of rotating the entire straight leg.
        final localX = (x + 11 - 200) * _pose.widthScale;
        final localY = 25 * _pose.stretch;
        final hip = Offset(
          200 + _pose.body.dx + localX * cos(_pose.lean) - localY * sin(_pose.lean),
          340 + _pose.body.dy + localX * sin(_pose.lean) + localY * cos(_pose.lean),
        );
        final ankle = Offset(x + 11, 428) + foot;
        final knee = Offset.lerp(hip, ankle, 0.55)! + Offset(side * _pose.knees, -foot.dy * 0.1);
        canvas.drawPath(
          Path()
            ..moveTo(hip.dx, hip.dy)
            ..lineTo(knee.dx, knee.dy)
            ..lineTo(ankle.dx, ankle.dy),
          _stroke(color, 22),
        );
      }
      canvas.save();
      canvas.translate(shoeX + foot.dx, 432 + foot.dy);
      canvas.rotate(toe);
      canvas.translate(-shoeX, -432);
      _shoe(canvas, shoeX, shineX);
      canvas.restore();
    }
  }

  void _finger(Canvas canvas, Rect r, double nailW) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width / 2));
    canvas.drawRRect(rr, _fill(_look.fill));
    canvas.drawRRect(rr, _stroke(_look.dark, 6));
    if (!_pose.facingFront) return;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(r.center.dx, r.top + 20), width: nailW, height: nailW * 0.8),
      _fill(_look.nail),
    );
  }

  /// Fingers, thumb and palm. Bima is Bimo mirrored (a left hand) with a
  /// sweatband and a plaster on the index finger.
  void _hand(Canvas canvas, double? celebrateT) {
    final bima = character == MascotCharacter.bima;
    canvas.save();
    if (bima) {
      canvas.translate(398, 0);
      canvas.scale(-1, 1);
    }
    _dancingFinger(canvas, const Rect.fromLTWH(114, 96, 42, 150), 22, 0);
    if (bima) _plaster(canvas);
    _dancingFinger(canvas, const Rect.fromLTWH(158, 70, 42, 170), 22, 1);
    _dancingFinger(canvas, const Rect.fromLTWH(202, 80, 42, 160), 22, 2);
    _dancingFinger(canvas, const Rect.fromLTWH(246, 112, 38, 130), 20, 3);
    _thumb(canvas, celebrateT);
    final palm = RRect.fromLTRBR(106, 196, 296, 376, const Radius.circular(72));
    canvas.drawRRect(palm, _fill(_look.fill));
    if (bima) {
      canvas.save();
      canvas.clipRRect(palm);
      canvas.drawRect(const Rect.fromLTWH(100, 340, 200, 30), _fill(_purple));
      canvas.drawRect(const Rect.fromLTWH(100, 351, 200, 7), _fill(Colors.white.withValues(alpha: 0.85)));
      canvas.restore();
    }
    canvas.drawRRect(palm, _stroke(_look.dark, 6));
    canvas.save();
    canvas.translate(146, 232);
    canvas.rotate(-25 * pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
      _fill(Colors.white.withValues(alpha: 0.3)),
    );
    canvas.restore();
    canvas.restore();
  }

  void _dancingFinger(Canvas canvas, Rect rect, double nailWidth, int index) {
    _fingerTransform(canvas, rect, index);
    _finger(canvas, rect, nailWidth);
    canvas.restore();
  }

  void _fingerTransform(Canvas canvas, Rect rect, int index) {
    canvas.save();
    canvas.translate(rect.center.dx, rect.bottom - 12);
    canvas.rotate(_pose.fingers[index]);
    canvas.scale(1, 1 - _pose.curls[index]);
    canvas.translate(-rect.center.dx, -(rect.bottom - 12));
  }

  /// [celebrateT] is the celebrate progress, or null when not celebrating.
  void _thumb(Canvas canvas, double? celebrateT) {
    canvas.save();
    canvas.translate(122, 300);
    canvas.rotate(_thumbAngle(celebrateT));
    canvas.translate(-122, -300);
    _finger(canvas, const Rect.fromLTWH(100, 196, 44, 120), 22);
    canvas.restore();
  }

  /// Bima's plaster, across the index finger (in the hand's own coordinates).
  void _plaster(Canvas canvas) {
    canvas.save();
    canvas.translate(135, 168);
    canvas.rotate(-18 * pi / 180);
    canvas.translate(-135, -168);
    final band = RRect.fromLTRBR(111, 157, 159, 179, const Radius.circular(8));
    canvas.drawRRect(band, _fill(const Color(0xFFFDE68A)));
    canvas.drawRect(const Rect.fromLTWH(126, 157, 18, 22), _fill(const Color(0xFFFCD34D)));
    canvas.drawRRect(band, _stroke(const Color(0xFFD97706), 3));
    for (final (x, y) in [(131.0, 164.0), (139.0, 164.0), (131.0, 172.0), (139.0, 172.0)]) {
      canvas.drawCircle(Offset(x, y), 1.8, _fill(const Color(0xFFD97706)));
    }
    canvas.restore();
  }

  // ---- Sang Kancil -------------------------------------------------------------------

  void _kancil(Canvas canvas, double? celebrateT) {
    final look = _look;
    final body = _fill(look.fill);
    final outline = _stroke(look.dark, 6);
    const backLeg = Color(0xFF8A5428);
    final hoof = _fill(dark ? const Color(0xFF64748B) : _navy);

    // Back legs, a little behind and darker.
    for (final x in [146.0, 236.0]) {
      final leg = RRect.fromLTRBR(x, 360, x + 18, 434, const Radius.circular(9));
      canvas.drawRRect(leg, _fill(backLeg));
      canvas.drawRRect(leg, _stroke(look.dark, 5));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 9, 436), width: 26, height: 16), hoof);
    }
    // Tail: wags with the bob, fast when happy.
    final happy = celebrateT != null || mood == MascotMood.happy || mood == MascotMood.proud;
    canvas.save();
    canvas.translate(262, 352);
    canvas.rotate(sin(bob.value * 2 * pi * (happy ? 6 : 1)) * (happy ? 0.35 : 0.12));
    canvas.translate(-262, -352);
    final tail = Path()
      ..moveTo(258, 352)
      ..quadraticBezierTo(286, 326, 290, 340)
      ..quadraticBezierTo(292, 356, 266, 362)
      ..close();
    canvas.drawPath(tail, body);
    canvas.drawPath(tail, _stroke(look.dark, 5));
    canvas.drawPath(
      Path()
        ..moveTo(282, 336)
        ..quadraticBezierTo(290, 338, 289, 346),
      _stroke(Colors.white, 5),
    );
    canvas.restore();
    // Front legs, under the body.
    for (final x in [168.0, 212.0]) {
      final leg = RRect.fromLTRBR(x, 372, x + 20, 434, const Radius.circular(10));
      canvas.drawRRect(leg, body);
      canvas.drawRRect(leg, _stroke(look.dark, 5));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 10, 438), width: 30, height: 18), hoof);
    }
    // Body, belly and the white throat marking.
    final torso = Rect.fromCenter(center: const Offset(200, 346), width: 144, height: 104);
    canvas.drawOval(torso, body);
    canvas.drawOval(torso, outline);
    canvas.drawOval(Rect.fromCenter(center: const Offset(200, 374), width: 76, height: 40), _fill(look.nail));
    canvas.drawPath(
      Path()
        ..moveTo(170, 312)
        ..lineTo(200, 330)
        ..lineTo(230, 312),
      _stroke(Colors.white, 9),
    );

    // Ears: droop when sad or sleepy, wiggle when tapped or celebrating.
    final droop = switch (mood) {
      MascotMood.sad || MascotMood.oops || MascotMood.sleepy => 0.35,
      MascotMood.surprised || MascotMood.happy || MascotMood.proud => -0.08,
      _ => 0.0,
    };
    var wiggle = 0.0;
    if (_waving) wiggle = sin(wave.value * 6 * pi) * 0.25 * (1 - wave.value);
    if (celebrateT != null) wiggle = sin(celebrateT * 8 * pi) * 0.2;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      final base = Offset(200 + side * 50, 168);
      canvas.translate(base.dx, base.dy);
      canvas.rotate(side * (droop + wiggle));
      canvas.translate(-base.dx, -base.dy);
      double x(double v) => 200 + side * v;
      final ear = Path()
        ..moveTo(x(50), 168)
        ..quadraticBezierTo(x(108), 120, x(122), 58)
        ..quadraticBezierTo(x(68), 82, x(24), 150)
        ..close();
      canvas.drawPath(ear, body);
      canvas.drawPath(ear, outline);
      canvas.drawPath(
        Path()
          ..moveTo(x(50), 156)
          ..quadraticBezierTo(x(92), 120, x(102), 82)
          ..quadraticBezierTo(x(66), 102, x(36), 146)
          ..close(),
        _fill(const Color(0xFFFDA4AF)),
      );
      canvas.restore();
    }

    // Head, shine, forehead stripe, muzzle and nose; the face goes on top.
    final head = Rect.fromCenter(center: const Offset(200, 222), width: 184, height: 160);
    canvas.drawOval(head, body);
    canvas.drawOval(head, outline);
    canvas.save();
    canvas.translate(148, 178);
    canvas.rotate(-25 * pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
      _fill(Colors.white.withValues(alpha: 0.25)),
    );
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(200, 146)
        ..quadraticBezierTo(190, 176, 200, 204)
        ..quadraticBezierTo(210, 176, 200, 146)
        ..close(),
      _fill(backLeg),
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(200, 260), width: 88, height: 64), _fill(look.nail));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(200, 246), width: 30, height: 20),
      _fill(const Color(0xFF3F2A1D)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(195, 243), width: 10, height: 6),
      _fill(Colors.white.withValues(alpha: 0.5)),
    );
  }

  // ---- Face (Bimo's coordinates) --------------------------------------------------------

  void _arc(Canvas canvas, double x1, double y, double cx, double cy, double x2, double w) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y)
        ..quadraticBezierTo(cx, cy, x2, y),
      _stroke(_navy, w),
    );
  }

  /// A curved line through (x1, y1) and (x2, y2), bending towards (cx, cy).
  void _arc2(
    Canvas canvas,
    double x1,
    double y1,
    double cx,
    double cy,
    double x2,
    double y2,
    double w, [
    Color? color,
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y1)
        ..quadraticBezierTo(cx, cy, x2, y2),
      _stroke(color ?? _navy, w),
    );
  }

  void _face(Canvas canvas, {required bool celebrating}) {
    final galaxy = !celebrating && character == MascotCharacter.bimo && expression == 'expr_galaxy' &&
        (mood == MascotMood.idle || mood == MascotMood.happy);
    final m = celebrating || galaxy ? MascotMood.happy : mood;
    final look = _look;
    final kancil = character == MascotCharacter.kancil;

    // Cheeks (Bima's have freckles).
    for (final x in [146.0, 256.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 312), width: 32, height: 20), _fill(look.cheek));
    }
    if (character == MascotCharacter.bima) {
      final freckle = _fill(const Color(0xB39A3412));
      for (final (x, y, r) in [
        (136.0, 300.0, 2.6),
        (146.0, 296.0, 2.2),
        (154.0, 302.0, 2.4),
        (248.0, 302.0, 2.4),
        (256.0, 296.0, 2.2),
        (266.0, 300.0, 2.6),
      ]) {
        canvas.drawCircle(Offset(x, y), r, freckle);
      }
    }

    // Collectible faces replace the calm face; game feedback still takes priority.
    if (!celebrating && character == MascotCharacter.bimo &&
        (mood == MascotMood.idle || mood == MascotMood.happy) &&
        expression != null && _drawCollectibleExpression(canvas, expression!)) {
      return;
    }

    // Eyes: squinty arcs while celebrating, closed when sleepy, otherwise
    // open and blinking (shapes per mood).
    final open = 1 - blink.value;
    if (celebrating) {
      _arc(canvas, 152, 282, 168, 262, 184, 6);
      _arc(canvas, 218, 282, 234, 262, 250, 6);
    } else if (galaxy && open >= 0.2) {
      for (final cx in [168.0, 234.0]) {
        _galaxyEye(canvas, cx, open);
      }
      final shimmer = 0.75 + sin(bob.value * 4 * pi) * 0.25;
      _star(canvas, const Offset(133, 265), 8 * shimmer, const Color(0xFFFDE047));
      _star(canvas, const Offset(267, 260), 6 * shimmer, const Color(0xFFBAE6FD));
    } else if (m == MascotMood.love) {
      for (final cx in [168.0, 234.0]) {
        _heart(canvas, Offset(cx, 278), 1, const Color(0xFFF43F5E), const Color(0xFFBE123C));
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx - 8, 270), width: 8, height: 6),
          _fill(Colors.white.withValues(alpha: 0.8)),
        );
      }
    } else if (m == MascotMood.sleepy || (open < 0.2 && m != MascotMood.wink)) {
      _arc(canvas, 152, 276, 168, 290, 184, 6);
      _arc(canvas, 218, 276, 234, 290, 250, 6);
    } else {
      if (m == MascotMood.wink) _arc(canvas, 152, 282, 168, 262, 184, 6);
      for (final cx in [168.0, 234.0]) {
        if (m == MascotMood.wink && cx == 168) continue;
        _eye(canvas, cx, open < 0.2 ? 0.2 : open, m);
        if (m == MascotMood.idea) _slyLid(canvas, cx);
      }
      // Kancil's eyelash flicks.
      if (kancil && m != MascotMood.surprised) {
        if (m != MascotMood.wink) canvas.drawLine(const Offset(152, 262), const Offset(145, 255), _stroke(_navy, 4));
        canvas.drawLine(const Offset(250, 262), const Offset(257, 255), _stroke(_navy, 4));
      }
    }

    // Brows: the character's own in calm moods, otherwise the mood's.
    final brow = _stroke(look.brow, 5);
    switch (m) {
      case MascotMood.sad || MascotMood.oops:
        canvas.drawLine(const Offset(152, 246), const Offset(182, 240), brow);
        canvas.drawLine(const Offset(220, 240), const Offset(250, 246), brow);
      case MascotMood.surprised || MascotMood.proud:
        _arc2(canvas, 150, 240, 168, 228, 186, 238, 5, look.brow);
        _arc2(canvas, 216, 238, 234, 228, 252, 240, 5, look.brow);
      case MascotMood.thinking:
        canvas.drawLine(const Offset(152, 248), const Offset(182, 247), brow);
        _arc2(canvas, 218, 240, 234, 228, 250, 236, 5, look.brow);
      case MascotMood.idle || MascotMood.wink || MascotMood.firedUp || MascotMood.idea:
        switch (character) {
          case MascotCharacter.bimo:
            break;
          case MascotCharacter.bima: // one brow cocked
            _arc2(canvas, 152, 248, 168, 240, 184, 246, 5, look.brow);
            _arc2(canvas, 218, 238, 234, 228, 250, 234, 5, look.brow);
          case MascotCharacter.kancil: // clever, one slightly raised
            _arc2(canvas, 152, 250, 166, 245, 180, 250, 5, look.brow);
            _arc2(canvas, 222, 246, 236, 239, 250, 245, 5, look.brow);
        }
      case MascotMood.happy || MascotMood.sleepy || MascotMood.love:
        break;
    }

    // Mouth (Kancil's sits a little lower, below his nose).
    canvas.save();
    if (kancil) canvas.translate(0, 7);
    switch (m) {
      case MascotMood.happy || MascotMood.love:
        final mouth = Path()
          ..moveTo(180, 310)
          ..quadraticBezierTo(201, 350, 222, 310)
          ..close();
        canvas.drawPath(mouth, _fill(_navy));
        canvas.drawPath(mouth, _stroke(_navy, 4));
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(201, 328), width: 18, height: 12),
          _fill(const Color(0xFFFB7185)),
        );
      case MascotMood.sad:
        _arc(canvas, 186, 326, 201, 312, 216, 5);
      case MascotMood.sleepy:
        // Small "o" that breathes with the bob.
        final breathe = 1 + sin(bob.value * 2 * pi) * 0.15;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(201, 320), width: 16 * breathe, height: 20 * breathe),
          _fill(_navy),
        );
      case MascotMood.surprised:
        canvas.drawOval(Rect.fromCenter(center: const Offset(201, 324), width: 22, height: 28), _fill(_navy));
      case MascotMood.thinking:
        canvas.drawLine(const Offset(187, 323), const Offset(215, 316), _stroke(_navy, 5));
      case MascotMood.wink:
        canvas.drawCircle(const Offset(210, 328), 7, _fill(const Color(0xFFFB7185)));
        canvas.drawCircle(const Offset(210, 328), 7, _stroke(_navy, 3));
        _arc(canvas, 180, 312, 201, 336, 222, 5);
      case MascotMood.proud:
        final mouth = Path()
          ..moveTo(176, 310)
          ..quadraticBezierTo(201, 350, 226, 310)
          ..close();
        canvas.drawPath(mouth, _fill(_navy));
        canvas.drawPath(mouth, _stroke(_navy, 4));
        canvas.drawPath(
          Path()
            ..moveTo(181, 313)
            ..lineTo(221, 313)
            ..lineTo(217, 321)
            ..lineTo(185, 321)
            ..close(),
          _fill(Colors.white),
        );
      case MascotMood.oops:
        canvas.drawPath(
          Path()
            ..moveTo(184, 322)
            ..quadraticBezierTo(192, 313, 201, 319)
            ..quadraticBezierTo(210, 325, 218, 316),
          _stroke(_navy, 5),
        );
      case MascotMood.idle || MascotMood.firedUp || MascotMood.idea:
        switch (character) {
          case MascotCharacter.bimo:
            _arc(canvas, 184, 314, 201, 332, 218, 5);
          case MascotCharacter.bima: // lopsided grin
            _arc2(canvas, 182, 312, 206, 336, 226, 306, 5);
          case MascotCharacter.kancil: // knowing half-smile
            _arc2(canvas, 189, 318, 203, 328, 218, 314, 5);
        }
    }
    canvas.restore();
  }

  /// An open eye at [cx], squashed by [open] while blinking. Surprised eyes
  /// are bigger with small pupils; thinking eyes look up and to the side.
  void _eye(Canvas canvas, double cx, double open, MascotMood m) {
    final surprised = m == MascotMood.surprised;
    canvas.save();
    canvas.translate(cx, surprised ? 274 : 276);
    canvas.scale(1, open);
    final white = Rect.fromCenter(center: Offset.zero, width: surprised ? 38 : 34, height: surprised ? 48 : 42);
    canvas.drawOval(white, _fill(Colors.white));
    canvas.drawOval(white, _stroke(_navy, 4));
    if (surprised) {
      canvas.drawCircle(const Offset(0, 3), 7, _fill(_navy));
      canvas.drawCircle(const Offset(3, -1), 2.5, _fill(Colors.white));
    } else if (m == MascotMood.thinking) {
      canvas.drawCircle(const Offset(9, -8), 10, _fill(_navy));
      canvas.drawCircle(const Offset(13, -13), 3.5, _fill(Colors.white));
    } else {
      canvas.drawCircle(const Offset(3, 3), 10, _fill(_navy));
      canvas.drawCircle(const Offset(7, -2), 3.5, _fill(Colors.white));
    }
    canvas.restore();
  }

  void _galaxyEye(Canvas canvas, double cx, double open) {
    canvas.save();
    canvas.translate(cx, 276);
    canvas.scale(1, open);
    final eye = Rect.fromCenter(center: Offset.zero, width: 36, height: 44);
    canvas.drawOval(eye, _fill(Colors.white));
    canvas.drawOval(eye, _stroke(const Color(0xFF6D28D9), 4));
    canvas.drawCircle(const Offset(2, 2), 12, _fill(const Color(0xFF312E81)));
    canvas.save();
    canvas.translate(3, 1);
    canvas.rotate(sin(bob.value * 2 * pi) * 0.2);
    _star(canvas, Offset.zero, 8 + sin(bob.value * 4 * pi) * 1.5, const Color(0xFFFDE047));
    canvas.restore();
    canvas.drawCircle(const Offset(7, -7), 2.5, _fill(Colors.white));
    canvas.restore();
  }

  /// Half-closed lid over an open eye, for the sly "I know something" look.
  void _slyLid(Canvas canvas, double cx) {
    canvas.drawRect(Rect.fromLTRB(cx - 20, 252, cx + 20, 272), _fill(_look.fill));
    canvas.drawLine(Offset(cx - 18, 272), Offset(cx + 18, 270), _stroke(_navy, 5));
  }

  /// A heart centred on [c], [k] times the size of the eye hearts.
  void _heart(Canvas canvas, Offset c, double k, Color fill, Color outline) {
    final path = Path()
      ..moveTo(c.dx, c.dy + 14 * k)
      ..cubicTo(c.dx - 24 * k, c.dy + k, c.dx - 15 * k, c.dy - 19 * k, c.dx, c.dy - 7 * k)
      ..cubicTo(c.dx + 15 * k, c.dy - 19 * k, c.dx + 24 * k, c.dy + k, c.dx, c.dy + 14 * k)
      ..close();
    canvas.drawPath(path, _fill(fill));
    canvas.drawPath(path, _stroke(outline, 3));
  }

  void _sweat(Canvas canvas) {
    final drop = Path()
      ..moveTo(276, 222)
      ..quadraticBezierTo(264, 246, 276, 254)
      ..quadraticBezierTo(288, 246, 276, 222)
      ..close();
    canvas.drawPath(drop, _fill(const Color(0xFF7DD3FC)));
    canvas.drawPath(drop, _stroke(const Color(0xFF0EA5E9), 3));
  }

  // ---- Extras around the character --------------------------------------------------------

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final i = r * 0.3;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + i, c.dy - i)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + i, c.dy + i)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - i, c.dy + i)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - i, c.dy - i)
        ..close(),
      _fill(color),
    );
  }

  void _sparkles(Canvas canvas, double t) {
    // Pop in, twinkle, fade out.
    final opacity = t < 0.15 ? t / 0.15 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
    final twinkle = 0.8 + sin(t * 8 * pi) * 0.2;
    const yellow = Color(0xFFFACC15);
    for (final (pos, r, color) in [
      (const Offset(70, 142), 22.0, yellow),
      (const Offset(330, 107), 17.0, yellow),
      (const Offset(336, 223), 13.0, _purple),
      (const Offset(54, 260), 10.0, _purple),
    ]) {
      _star(canvas, pos, r * twinkle, color.withValues(alpha: opacity.clamp(0, 1).toDouble()));
    }
  }

  /// A purple "!" that bounces a little.
  void _exclaim(Canvas canvas) {
    final up = sin(bob.value * 4 * pi).abs() * 8;
    canvas.drawRRect(RRect.fromLTRBR(318, 80 - up, 332, 124 - up, const Radius.circular(7)), _fill(_purple));
    canvas.drawCircle(Offset(325, 140 - up), 8, _fill(_purple));
  }

  /// Three thought bubbles that light up one after another.
  void _thinkDots(Canvas canvas) {
    final base = dark ? Colors.white : _navy;
    for (final (i, (x, y, r)) in [(306.0, 150.0, 7.0), (324.0, 122.0, 10.0), (346.0, 88.0, 14.0)].indexed) {
      final t = (bob.value * 1.5 - i / 3) % 1;
      canvas.drawCircle(Offset(x, y), r, _fill(base.withValues(alpha: 0.18 + 0.25 * sin(t * pi))));
    }
  }

  /// Hearts that float up and down around the character.
  void _hearts(Canvas canvas) {
    for (final (i, (x, y, k, fill, outline)) in [
      (84.0, 150.0, 1.1, const Color(0xFFF43F5E), const Color(0xFFBE123C)),
      (328.0, 112.0, 0.8, const Color(0xFFF43F5E), const Color(0xFFBE123C)),
      (338.0, 222.0, 0.6, const Color(0xFFFB7185), const Color(0xFFE11D48)),
    ].indexed) {
      final dy = sin(bob.value * 2 * pi + i * 2) * 6;
      _heart(canvas, Offset(x, y + dy), k, fill, outline);
    }
  }

  /// Yellow "ta-da" lines either side, pulsing.
  void _cheer(Canvas canvas) {
    final paint = _stroke(const Color(0xFFFACC15).withValues(alpha: 0.6 + 0.4 * sin(bob.value * 4 * pi).abs()), 7);
    for (final (a, b) in [
      (const Offset(78, 120), const Offset(60, 102)),
      (const Offset(70, 168), const Offset(46, 164)),
      (const Offset(322, 120), const Offset(340, 102)),
      (const Offset(330, 168), const Offset(354, 164)),
    ]) {
      canvas.drawLine(a, b, paint);
    }
  }

  /// A flickering flame of determination (bima.svg's fired_up).
  void _flame(Canvas canvas) {
    final flicker = 1 + sin(bob.value * 10 * pi) * 0.06;
    canvas.save();
    canvas.translate(340, 210);
    canvas.scale(1 / flicker, flicker);
    canvas.translate(-340, -210);
    final outer = Path()
      ..moveTo(318, 196)
      ..quadraticBezierTo(300, 160, 322, 130)
      ..quadraticBezierTo(326, 156, 342, 164)
      ..quadraticBezierTo(346, 140, 338, 122)
      ..quadraticBezierTo(372, 150, 360, 196)
      ..quadraticBezierTo(344, 214, 318, 196)
      ..close();
    canvas.drawPath(outer, _fill(const Color(0xFFF97316)));
    canvas.drawPath(outer, _stroke(const Color(0xFFC2410C), 3));
    canvas.drawPath(
      Path()
        ..moveTo(326, 192)
        ..quadraticBezierTo(318, 172, 330, 158)
        ..quadraticBezierTo(334, 174, 346, 178)
        ..quadraticBezierTo(352, 192, 340, 200)
        ..close(),
      _fill(const Color(0xFFFACC15)),
    );
    canvas.restore();
  }

  /// A glowing light bulb for hints (kancil.svg's idea).
  void _bulb(Canvas canvas) {
    final glow = 0.5 + 0.5 * sin(bob.value * 4 * pi).abs();
    canvas.drawCircle(const Offset(320, 96), 40, _fill(const Color(0xFFFDE047).withValues(alpha: 0.25 * glow)));
    canvas.drawCircle(const Offset(320, 96), 30, _fill(const Color(0xFFFDE047)));
    canvas.drawCircle(const Offset(320, 96), 30, _stroke(const Color(0xFFCA8A04), 5));
    final base = RRect.fromLTRBR(306, 124, 334, 142, const Radius.circular(5));
    canvas.drawRRect(base, _fill(const Color(0xFF94A3B8)));
    canvas.drawRRect(base, _stroke(const Color(0xFF475569), 4));
    _arc2(canvas, 312, 94, 320, 82, 328, 94, 4, const Color(0xFFCA8A04));
    final rays = _stroke(const Color(0xFFFACC15).withValues(alpha: glow), 5);
    canvas.drawLine(const Offset(320, 50), const Offset(320, 38), rays);
    canvas.drawLine(const Offset(352, 64), const Offset(362, 56), rays);
    canvas.drawLine(const Offset(288, 64), const Offset(278, 56), rays);
  }

  void _zzz(Canvas canvas) {
    // Each z floats up and fades, one after another.
    for (var i = 0; i < 3; i++) {
      final t = (bob.value + i / 3) % 1;
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            color: (character == MascotCharacter.bima ? _purple : _blue).withValues(alpha: sin(t * pi)),
            fontSize: 22 + i * 6,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(296 + t * 50, 120 - t * 90));
    }
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      old.mood != mood ||
      old.dark != dark ||
      old.character != character ||
      old.danceId != danceId ||
      old.danceLoop != danceLoop ||
      old.pet != pet ||
      old.expression != expression ||
      old.bubbleId != bubbleId ||
      old.bubbleWord != bubbleWord ||
      old.bubbleStill != bubbleStill ||
      !listEquals(old.outfits, outfits);
}
