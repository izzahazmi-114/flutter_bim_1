import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/sign.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/sign_sort_game.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _lime = Color(0xFF84CC16);
const _green = Color(0xFF16A34A);
const _right = Color(0xFF22C55E);
const _wrong = Color(0xFFEF4444);
const _cardColor = Color(0xFF64748B);

/// Word signs fall one at a time: swipe (or tap a bin) to sort each into its
/// topic before it lands. No camera needed.
class SignSortScreen extends StatefulWidget {
  const SignSortScreen({super.key, this.random});

  /// For tests: the same cards every time.
  final Random? random;

  @override
  State<SignSortScreen> createState() => _SignSortScreenState();
}

enum _Phase { loading, intro, playing, over }

class _SignSortScreenState extends State<SignSortScreen> with SingleTickerProviderStateMixin {
  late final _random = widget.random ?? Random();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  List<Sign> _signs = [];
  _Phase _phase = _Phase.loading;
  SignSortGame? _game;
  bool _expert = false;
  bool _newBest = false;

  /// How far the card has been dragged.
  Offset _drag = Offset.zero;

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
    _ticker.dispose();
    _game?.dispose();
    super.dispose();
  }

  bool get _canPlay => SignSortGame.makeDeck(_signs, Random(0)).isNotEmpty;

  void _start() {
    final deck = SignSortGame.makeDeck(_signs, _random);
    if (deck.isEmpty) return;
    _game?.dispose();
    setState(() {
      _game = SignSortGame(deck: deck, random: _random, expert: _expert);
      _newBest = false;
      _drag = Offset.zero;
      _phase = _Phase.playing;
    });
    _lastTick = Duration.zero;
    if (_ticker.isActive) _ticker.stop();
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final game = _game;
    if (game == null || game.over) return;
    // At most 50 ms per step, so a hiccup doesn't drop the card to the floor.
    final dt = min(0.05, (elapsed - _lastTick).inMicroseconds / 1e6);
    _lastTick = elapsed;
    final before = game.sorted;
    game.update(dt);
    if (game.sorted > before) {
      // Landed before it was sorted.
      Sfx.play(Sound.wrong);
      _drag = Offset.zero;
    }
    if (game.over) _gameOver();
  }

  void _sort(int bin) {
    final game = _game;
    if (game == null || _phase != _Phase.playing) return;
    final right = game.sort(bin);
    if (right == null) return;
    Sfx.play(right ? Sound.correct : Sound.wrong);
    if (game.over) _gameOver();
  }

  /// Picks a bin from where the card was thrown: left, right, or (with three
  /// bins) down into the middle one.
  void _release(DragEndDetails details) {
    final game = _game;
    if (game == null) return;
    final v = details.velocity.pixelsPerSecond;
    final dx = _drag.dx + v.dx * 0.1, dy = _drag.dy + v.dy * 0.1;
    setState(() => _drag = Offset.zero);
    final n = game.activeBins;
    if (n == 3 && dy > 50 && dy.abs() > dx.abs()) {
      _sort(1);
    } else if (dx < -40) {
      _sort(0);
    } else if (dx > 40) {
      _sort(n - 1);
    }
  }

  void _gameOver() {
    _ticker.stop();
    final game = _game!;
    final best = UserData.instance.recordSignSort(score: game.score, correct: game.correct);
    Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _game != game) return;
      Sfx.play(Sound.complete);
      setState(() {
        _newBest = best;
        _phase = _Phase.over;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🗂️ Sign Sort')),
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
    final canPlay = _canPlay;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GameHero(
          colors: const [_lime, _green],
          title: 'Sign Sort',
          tagline: 'Catch each falling sign and drop it in the right topic!',
          art: SizedBox(
            width: 240,
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(
                  top: 0,
                  child: GameFloat(
                    tilt: 0.08,
                    child: GameArtCard(width: 56, height: 68, child: Text('🍚', style: TextStyle(fontSize: 30))),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  child: Row(
                    children: [
                      for (final (emoji, label) in const [('🍚', 'Food'), ('🚌', 'Transport')])
                        Container(
                          width: 96,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Column(
                            children: [
                              Text(emoji, style: const TextStyle(fontSize: 20)),
                              Text(
                                label,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const GameHowTo(
          color: _green,
          steps: [
            ('🃏', 'A sign falls down'),
            ('👆', 'Swipe it to its topic, or tap the bin'),
            ('🔥', '5 in a row: double points'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GameOptionTile(
                emoji: '💬',
                label: 'Normal',
                detail: 'Signs and words',
                colors: const [_lime, _green],
                selected: !_expert,
                onTap: () => setState(() => _expert = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GameOptionTile(
                emoji: '🧠',
                label: 'Expert',
                detail: 'Signs only · ×2 points',
                colors: const [_lime, _green],
                selected: _expert,
                onTap: () => setState(() => _expert = true),
              ),
            ),
          ],
        ),
        GameBest(UserData.instance.signSortBestScore),
        if (!canPlay)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Not enough topic signs yet — go online to load the full dictionary.',
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 16),
        GlowButton(
          colors: const [_lime, _green],
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          onPressed: canPlay ? _start : null,
        ),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final game = _game!;
    final last = game.last;
    // Teach after a mistake: the card's topic, for a moment.
    final showMistake = last != null && !last.right && game.time - last.at < 1.6;
    final newBin = game.thirdBinAt != null && game.time - game.thirdBinAt! < 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              HudLives(left: game.livesLeft, total: SignSortGame.lives),
              const Spacer(),
              if (game.streak >= 2) ...[
                HudPill.text(
                  '🔥 ${game.streak}${game.streak >= SignSortGame.comboAt ? ' ×2' : ''}',
                  color: const Color(0xFFF97316),
                ),
                const SizedBox(width: 8),
              ],
              HudPill.text('⭐ ${game.score}', color: _green),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final cardW = min(150.0, box.maxWidth * 0.42), cardH = cardW * 1.2;
                final top = game.y * max(0.0, box.maxHeight - cardH);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (!game.over)
                      Positioned(
                        left: (box.maxWidth - cardW) / 2 + _drag.dx,
                        top: top + max(0.0, _drag.dy),
                        width: cardW,
                        height: cardH,
                        child: GestureDetector(
                          onPanUpdate: (d) => setState(() => _drag += d.delta),
                          onPanEnd: _release,
                          child: _FallingCard(
                            key: ValueKey(game.sorted),
                            sign: game.card,
                            showWord: !game.expert,
                            tilt: _drag.dx / 600,
                          ),
                        ),
                      ),
                    if (showMistake) Positioned(left: 0, right: 0, bottom: 0, child: _MistakeBanner(last)),
                    if (newBin)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Center(
                          child: _Banner(text: 'New bin: ${_topicLabel(game.bins[2])}!', color: _green),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: Row(
              children: [
                for (var i = 0; i < game.activeBins; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Bin(
                      key: ValueKey('bin$i'),
                      topic: game.bins[i],
                      hint: game.activeBins == 3 ? const ['👈', '👇', '👉'][i] : const ['👈', '👉'][i],
                      flash: _flashFor(game, i),
                      onTap: () => _sort(i),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Green for a bin that just got a right card, red for a wrong one; after
  /// a mistake, the right bin glows green while the banner shows.
  Color? _flashFor(SignSortGame game, int bin) {
    final last = game.last;
    if (last == null) return null;
    final age = game.time - last.at;
    if (last.bin == bin && age < 0.4) return last.right ? _right : _wrong;
    if (!last.right && age < 1.6 && game.bins[bin] == last.sign.topicTitle) return _right;
    return null;
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final mistakes = <String, SortResult>{
      for (final r in game.history)
        if (!r.right) r.sign.label: r,
    }.values.toList();
    final accuracy = game.sorted == 0 ? 0 : (game.correct * 100 / game.sorted).round();
    final good = game.correct >= 20;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            GameResultHeader(
              host: MascotCharacter.kancil,
              colors: const [_lime, _green],
              headline: game.correct >= 30
                  ? 'Super sorter! 🎉'
                  : good
                  ? 'Hebat! Nice and tidy!'
                  : 'Nice try — keep practising!',
              score: game.score,
              happy: game.correct >= 10,
              celebrate: good,
              stats: [
                GameStat(emoji: '✅', value: '${game.correct}', label: 'sorted'),
                GameStat(emoji: '🔥', value: '${game.bestStreak}', label: 'best streak'),
                GameStat(emoji: '🎯', value: '$accuracy%', label: 'accuracy'),
              ],
            ),
            XpChip(UserData.signSortXp(game.correct)),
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
            if (mistakes.isNotEmpty) ...[
              Text(
                'Learn these',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              for (final r in mistakes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SignImage(r.sign, width: 48, height: 48, fit: BoxFit.cover, decodeWidth: 48),
                  ),
                  title: Text(r.sign.malay, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(
                    r.missed
                        ? '${_topicLabel(r.sign.topicTitle)} · landed'
                        : '${_topicLabel(r.sign.topicTitle)}, not ${game.bins[r.bin!]}',
                  ),
                  trailing: Icon(r.missed ? Icons.south_rounded : Icons.cancel, color: _wrong),
                ),
            ],
            const SizedBox(height: 12),
            GlowButton(
              colors: const [_lime, _green],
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

String _topicLabel(String topic) {
  final emoji = LearnStyle.topic(topic).emoji;
  return emoji.isEmpty ? topic : '$emoji $topic';
}

/// The falling sign; its word too unless in expert mode.
class _FallingCard extends StatelessWidget {
  const _FallingCard({super.key, required this.sign, required this.showWord, required this.tilt});

  final Sign sign;
  final bool showWord;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Transform.rotate(
      angle: tilt,
      child: Material(
        color: scheme.surface,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // One colour for all: topic colours would give the answer away.
            Expanded(
              child: SignImage(sign, fit: BoxFit.cover, color: _cardColor),
            ),
            if (showWord)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  sign.malay,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A topic's bin at the bottom; tap to sort the card into it.
class _Bin extends StatelessWidget {
  const _Bin({super.key, required this.topic, required this.hint, required this.flash, required this.onTap});

  final String topic;
  final String hint;
  final Color? flash;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = LearnStyle.topic(topic);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [style.color.withValues(alpha: 0.55), style.color],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(22)),
          border: Border.all(color: flash ?? Colors.transparent, width: 4),
          boxShadow: [if (flash != null) BoxShadow(color: flash!.withValues(alpha: 0.6), blurRadius: 14)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(style.emoji.isEmpty ? hint : style.emoji, style: const TextStyle(fontSize: 26)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                topic,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
            Text(hint, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
      ),
    );
  }
}

/// After a wrong bin or a landed card: Sang Kancil says where it goes.
class _MistakeBanner extends StatelessWidget {
  const _MistakeBanner(this.result);

  final SortResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _wrong, width: 2),
      ),
      child: Row(
        children: [
          Mascot(size: 44, character: MascotCharacter.kancil, mood: MascotMood.oops),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${result.missed ? 'Too slow! ' : ''}${result.sign.malay} (${result.sign.english}) goes in '
              '${_topicLabel(result.sign.topicTitle)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
