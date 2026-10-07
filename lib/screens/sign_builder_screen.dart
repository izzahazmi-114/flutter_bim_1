import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/sfx.dart';
import '../services/sign_motion.dart';
import '../services/sign_builder_game.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _green = Color(0xFF10B981);
const _teal = Color(0xFF0D9488);
const _wrong = Color(0xFFEF4444);

/// Build a phrase by putting its signs in order: tap tiles into the slots,
/// then check. A first step from single words to sentences. No camera.
class SignBuilderScreen extends StatefulWidget {
  const SignBuilderScreen({super.key, this.random});

  /// For tests: the same rounds every time.
  final Random? random;

  @override
  State<SignBuilderScreen> createState() => _SignBuilderScreenState();
}

enum _Phase { loading, intro, playing, over }

class _SignBuilderScreenState extends State<SignBuilderScreen> {
  late final _random = widget.random ?? Random();

  List<Sign> _signs = [];
  _Phase _phase = _Phase.loading;
  SignBuilderGame? _game;
  bool _expert = false;
  bool _newBest = false;

  /// Points the last phrase earned, shown after it.
  int _lastPoints = 0;

  /// Bumped on a wrong check, to shake the slots.
  int _shake = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final signs = await SignRepository.instance.all();
    if (!mounted) return;
    setState(() {
      _signs = signs;
      _phase = _Phase.intro;
    });
  }

  @override
  void dispose() {
    _game?.dispose();
    super.dispose();
  }

  void _start() {
    final rounds = SignBuilderGame.makeRounds(SignPhrase.all, _signs, _random);
    if (rounds.isEmpty) return;
    _game?.dispose();
    setState(() {
      _game = SignBuilderGame(rounds: rounds);
      _newBest = false;
      _phase = _Phase.playing;
    });
  }

  void _check() {
    final game = _game!;
    final points = game.pointsNow;
    switch (game.check()) {
      case BuildCheck.right:
        Sfx.play(Sound.correct);
        setState(() => _lastPoints = points);
      case BuildCheck.wrong:
        Sfx.play(Sound.wrong);
        setState(() => _shake++);
      case BuildCheck.revealed:
        Sfx.play(Sound.wrong);
      case null:
        break;
    }
  }

  void _next() {
    final game = _game!;
    if (!game.isLastRound) {
      game.next();
      return;
    }
    final best = UserData.instance.recordSignBuilder(score: game.score, correct: game.correctCount);
    Sfx.play(Sound.complete);
    setState(() {
      _newBest = best;
      _phase = _Phase.over;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🧱 Sign Builder')),
      body: SafeArea(
        child: switch (_phase) {
          _Phase.loading => const Center(child: CircularProgressIndicator()),
          _Phase.intro => _intro(context),
          _Phase.playing => ListenableBuilder(listenable: _game!, builder: (context, _) => _play(context)),
          _Phase.over => _results(context),
        },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GameHero(
          colors: const [_green, _teal],
          title: 'Sign Builder',
          tagline: 'Put the signs in order to say "I eat rice"',
          art: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, word) in const ['SAYA', 'MAKAN', 'NASI'].indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: GameFloat(
                    phase: i * 1.6,
                    tilt: (i - 1) * 0.1,
                    child: GameArtCard(
                      width: 78,
                      height: 86,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: _teal, shape: BoxShape.circle),
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            word,
                            style: const TextStyle(color: _teal, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const GameHowTo(
          color: _teal,
          steps: [('💬', 'Read the phrase'), ('👆', 'Tap signs in order'), ('🎬', 'Watch it signed')],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GameOptionTile(
                emoji: '💬',
                label: 'Normal',
                detail: 'Signs and words',
                colors: const [_green, _teal],
                selected: !_expert,
                onTap: () => setState(() => _expert = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GameOptionTile(
                emoji: '🧠',
                label: 'Expert',
                detail: 'Signs only',
                colors: const [_green, _teal],
                selected: _expert,
                onTap: () => setState(() => _expert = true),
              ),
            ),
          ],
        ),
        GameBest(UserData.instance.signBuilderBestScore),
        const SizedBox(height: 16),
        GlowButton(
          colors: const [_green, _teal],
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          onPressed: _signs.isEmpty ? null : _start,
        ),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final round = game.current;
    // When the answer was revealed, the slots show it.
    final slots = game.outcome == BuildCheck.revealed ? round.answer : game.built;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      children: [
        Row(
          children: [
            HudPill.text('Phrase ${game.index + 1}/${game.rounds.length}', color: _teal),
            const Spacer(),
            HudLives(left: game.triesLeft, total: SignBuilderGame.triesPerRound),
            const SizedBox(width: 8),
            HudPill.text('⭐ ${game.score}', color: _teal),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_green, _teal]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text('Sign this:', style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 4),
              Text(
                '"${round.phrase.english}"',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          key: ValueKey(_shake),
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 400),
          builder: (context, t, child) =>
              Transform.translate(offset: Offset(sin(t * pi * 6) * 10 * t, 0), child: child),
          // Same slot size for 2–4 signs, so short phrases don't push the tiles down.
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < round.answer.length; i++)
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 24) / 4,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _Slot(
                      number: i + 1,
                      sign: i < slots.length ? slots[i] : null,
                      showWord: !_expert || game.roundOver,
                      color: switch (game.outcome) {
                        BuildCheck.right => _green,
                        BuildCheck.revealed => _wrong,
                        _ => null,
                      },
                      onTap: i < game.placed.length && !game.roundOver ? () => game.remove(i) : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!game.roundOver) ...[
          Text(
            game.triesLeft < SignBuilderGame.triesPerRound && game.placed.isEmpty
                ? 'Not quite — try another order'
                : 'Tap the signs in order',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              const gap = 8.0;
              final w = (box.maxWidth - gap * 2) / 3;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < round.tiles.length; i++)
                    SizedBox(
                      width: w,
                      height: w * 1.25,
                      child: _Tile(
                        key: ValueKey('${game.index}:$i'),
                        sign: round.tiles[i],
                        showWord: !_expert,
                        used: game.placed.contains(i),
                        onTap: () => game.place(i),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _teal, minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Check'),
            onPressed: game.full ? _check : null,
          ),
        ] else
          _roundOver(game),
      ],
    );
  }

  Widget _roundOver(SignBuilderGame game) {
    final right = game.outcome == BuildCheck.right;
    final round = game.current;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Sang Kancil, the puzzle host, reacts.
            Mascot(
              key: ValueKey('kancil-${game.index}'),
              size: 58,
              character: MascotCharacter.kancil,
              mood: right ? MascotMood.proud : MascotMood.oops,
            ),
            const SizedBox(width: 6),
            Text(
              right ? 'Betul! +$_lastPoints' : 'Here is the right order',
              style: TextStyle(color: right ? _green : _wrong, fontSize: 19, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _PhrasePlayer(key: ValueKey(game.index), signs: round.answer),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _teal, minimumSize: const Size.fromHeight(48)),
          icon: Icon(game.isLastRound ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded),
          label: Text(game.isLastRound ? 'See results' : 'Next phrase'),
          onPressed: _next,
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final total = game.rounds.length;
    final good = game.correctCount >= total - 1;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            GameResultHeader(
              host: MascotCharacter.kancil,
              colors: const [_green, _teal],
              headline: game.correctCount == total
                  ? 'Perfect! Every phrase built 🎉'
                  : good
                  ? 'Hebat! You\'re signing sentences!'
                  : 'Nice try — keep practising!',
              score: game.score,
              happy: game.correctCount >= total / 2,
              celebrate: good,
              stats: [
                GameStat(emoji: '🧱', value: '${game.correctCount}/$total', label: 'phrases'),
                GameStat(emoji: '🎯', value: '${(game.correctCount * 100 / total).round()}%', label: 'built'),
                GameStat(emoji: '🏆', value: '${UserData.instance.signBuilderBestScore}', label: 'best'),
              ],
            ),
            XpChip(UserData.signBuilderXp(game.correctCount)),
            if (_newBest)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(
                  child: Chip(
                    avatar: Icon(Icons.emoji_events, color: Colors.amber),
                    label: Text('New best score!'),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (var i = 0; i < total; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  game.rounds[i].answer.map((s) => s.malay).join(' '),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(game.rounds[i].phrase.english),
                trailing: Icon(
                  game.results[i] ? Icons.check_circle : Icons.cancel,
                  color: game.results[i] ? _green : _wrong,
                ),
              ),
            const SizedBox(height: 12),
            GlowButton(
              colors: const [_green, _teal],
              label: 'Play again',
              icon: Icons.replay_rounded,
              onPressed: _start,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => setState(() => _phase = _Phase.intro),
              child: const Text('Back'),
            ),
          ],
        ),
        if (good) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 50))),
      ],
    );
  }
}

/// Plays the phrase: each sign big enough to move, one after another, with
/// its word highlighted underneath. Loops.
class _PhrasePlayer extends StatefulWidget {
  const _PhrasePlayer({super.key, required this.signs});

  final List<Sign> signs;

  @override
  State<_PhrasePlayer> createState() => _PhrasePlayerState();
}

class _PhrasePlayerState extends State<_PhrasePlayer> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Shows the current sign for one play of its motion (or a moment for a photo).
  Future<void> _schedule() async {
    final sign = widget.signs[_index];
    final motion = sign.hasImage ? null : await SignMotion.load(sign.label);
    if (!mounted) return;
    final show = (motion?.duration ?? const Duration(milliseconds: 1200)) + const Duration(milliseconds: 600);
    _timer = Timer(show, () {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.signs.length);
      _schedule();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sign = widget.signs[_index];
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: SignImage(sign, key: ValueKey(_index), width: 150, height: 150, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            for (var i = 0; i < widget.signs.length; i++)
              Text(
                widget.signs[i].malay,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: i == _index ? FontWeight.w900 : FontWeight.w500,
                  color: i == _index ? _teal : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A numbered place in the phrase: empty, or the sign put there.
class _Slot extends StatelessWidget {
  const _Slot({required this.number, required this.sign, required this.showWord, required this.color, this.onTap});

  final int number;
  final Sign? sign;
  final bool showWord;

  /// Border once the round is over (green right, red revealed).
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = sign;
    return AspectRatio(
      aspectRatio: 0.8,
      child: Material(
        color: s == null ? scheme.surfaceContainerHighest : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color ?? (s == null ? scheme.outlineVariant : _teal), width: color == null ? 1.5 : 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: s == null
              ? Center(
                  child: Text(
                    '$number',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: scheme.outline),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: SignImage(s, fit: BoxFit.cover)),
                    if (showWord)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: Text(
                          s.malay,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A sign to place; faded once it's in a slot.
class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.sign, required this.showWord, required this.used, required this.onTap});

  final Sign sign;
  final bool showWord;
  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: used ? 0.25 : 1,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: used ? null : onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: SignImage(sign, fit: BoxFit.cover)),
              if (showWord)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Text(
                    sign.malay,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
