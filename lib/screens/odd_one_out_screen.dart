import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/odd_one_out_game.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _amber = Color(0xFFF59E0B);
const _orange = Color(0xFFF97316);
const _right = Color(0xFF22C55E);
const _wrong = Color(0xFFEF4444);
const _cardColor = Color(0xFF64748B);

/// Four word signs, three from the same topic: tap the one that doesn't
/// belong. No camera needed.
class OddOneOutScreen extends StatefulWidget {
  const OddOneOutScreen({super.key, this.random});

  /// For tests: the same rounds every time.
  final Random? random;

  @override
  State<OddOneOutScreen> createState() => _OddOneOutScreenState();
}

enum _Phase { loading, intro, playing, over }

class _OddOneOutScreenState extends State<OddOneOutScreen> {
  late final _random = widget.random ?? Random();
  final _clock = Stopwatch();

  List<Sign> _signs = [];
  _Phase _phase = _Phase.loading;
  OddOneOutGame? _game;
  bool _expert = false;
  bool _newBest = false;

  /// Points the last right answer earned (0 = wrong), shown after answering.
  int _lastPoints = 0;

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
    final rounds = OddOneOutGame.makeRounds(_signs, _random);
    if (rounds.isEmpty) return;
    _game?.dispose();
    setState(() {
      _game = OddOneOutGame(rounds: rounds, expert: _expert);
      _newBest = false;
      _phase = _Phase.playing;
    });
    _clock
      ..reset()
      ..start();
  }

  void _tap(int i) {
    final game = _game!;
    final seconds = _clock.elapsedMilliseconds / 1000;
    final right = game.answer(i, seconds: seconds);
    if (right == null) return;
    _clock.stop();
    Sfx.play(right ? Sound.correct : Sound.wrong);
    setState(() => _lastPoints = right ? game.pointsFor(seconds: seconds) : 0);
  }

  void _next() {
    final game = _game!;
    if (!game.isLastRound) {
      game.next();
      _clock
        ..reset()
        ..start();
      return;
    }
    final best = UserData.instance.recordOddOneOut(score: game.score, correct: game.correctCount);
    Sfx.play(Sound.complete);
    setState(() {
      _newBest = best;
      _phase = _Phase.over;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🧩 Odd One Out')),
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
          colors: const [_amber, _orange],
          title: 'Odd One Out',
          tagline: 'Three belong together — spot the one that doesn\'t!',
          art: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, (emoji, odd)) in const [('👩', false), ('👵', false), ('🚌', true), ('👦', false)].indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GameFloat(
                    phase: i * 1.4,
                    tilt: (i - 1.5) * 0.07,
                    child: GameArtCard(
                      width: 60,
                      height: 76,
                      color: odd ? const Color(0xFFFEF3C7) : Colors.white,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(emoji, style: const TextStyle(fontSize: 30)),
                          if (odd)
                            const Text(
                              'odd!',
                              style: TextStyle(color: _orange, fontSize: 11, fontWeight: FontWeight.w900),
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
          color: _orange,
          steps: [('👀', 'Three signs share a topic'), ('👆', 'Tap the odd one'), ('⚡', 'Answer fast for a bonus')],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GameOptionTile(
                emoji: '💬',
                label: 'Normal',
                detail: 'Signs and words',
                colors: const [_amber, _orange],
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
                colors: const [_amber, _orange],
                selected: _expert,
                onTap: () => setState(() => _expert = true),
              ),
            ),
          ],
        ),
        GameBest(UserData.instance.oddOneOutBestScore),
        const SizedBox(height: 16),
        GlowButton(
          colors: const [_amber, _orange],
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              HudPill.text('${game.index + 1} / ${game.rounds.length}', color: _orange),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: game.results.length / game.rounds.length,
                    minHeight: 8,
                    color: _orange,
                    backgroundColor: _orange.withValues(alpha: 0.18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              HudPill.text('⭐ ${game.score}', color: _orange),
            ],
          ),
          const SizedBox(height: 10),
          Text('Which one doesn\'t belong?', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                const gap = 10.0;
                final w = (box.maxWidth - gap) / 2, h = (box.maxHeight - gap) / 2;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < 4; i++)
                      SizedBox(
                        width: w,
                        height: h,
                        child: _Card(
                          key: ValueKey('${game.index}:$i'),
                          sign: round.cards[i],
                          showWord: !game.expert || game.answered,
                          state: !game.answered
                              ? _CardState.idle
                              : i == round.oddIndex
                              ? _CardState.odd
                              : i == game.picked
                              ? _CardState.wrongPick
                              : _CardState.revealed,
                          onTap: game.answered ? null : () => _tap(i),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          SizedBox(height: 118, child: game.answered ? _feedback(game) : const SizedBox.shrink()),
        ],
      ),
    );
  }

  Widget _feedback(OddOneOutGame game) {
    final round = game.current;
    final right = game.results.last;
    final oddStyle = LearnStyle.topic(round.oddTopic);
    final groupStyle = LearnStyle.topic(round.groupTopic);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Row(
          children: [
            // Sang Kancil, the puzzle host, reacts.
            Mascot(
              key: ValueKey('kancil-${game.index}'),
              size: 58,
              character: MascotCharacter.kancil,
              mood: right ? MascotMood.proud : MascotMood.oops,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    right
                        ? 'Betul! +$_lastPoints${_lastPoints > 10 * (game.expert ? 2 : 1) ? ' ⚡' : ''}'
                        : 'Not quite!',
                    style: TextStyle(color: right ? _right : _wrong, fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    '${round.odd.malay} is ${oddStyle.emoji} ${round.oddTopic}; the others are ${groupStyle.emoji} ${round.groupTopic}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _orange, minimumSize: const Size.fromHeight(46)),
          icon: Icon(game.isLastRound ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded),
          label: Text(game.isLastRound ? 'See results' : 'Next'),
          onPressed: _next,
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final total = game.rounds.length;
    final good = game.correctCount >= 8;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            GameResultHeader(
              host: MascotCharacter.kancil,
              colors: const [_amber, _orange],
              headline: game.correctCount == total
                  ? 'Perfect! You know your topics 🎉'
                  : good
                  ? 'Hebat! Sharp eyes!'
                  : 'Nice try — keep practising!',
              score: game.score,
              happy: game.correctCount >= total / 2,
              celebrate: good,
              stats: [
                GameStat(emoji: '✅', value: '${game.correctCount}/$total', label: 'right'),
                GameStat(emoji: '🎯', value: '${(game.correctCount * 100 / total).round()}%', label: 'accuracy'),
                GameStat(
                  emoji: game.expert ? '🧠' : '💬',
                  value: game.expert ? '×2' : '×1',
                  label: game.expert ? 'expert' : 'normal',
                ),
              ],
            ),
            XpChip(UserData.oddOneOutXp(game.correctCount)),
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
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SignImage(game.rounds[i].odd, width: 48, height: 48, fit: BoxFit.cover, decodeWidth: 48),
                ),
                title: Text(game.rounds[i].odd.malay, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${game.rounds[i].oddTopic}, not ${game.rounds[i].groupTopic}'),
                trailing: Icon(
                  game.results[i] ? Icons.check_circle : Icons.cancel,
                  color: game.results[i] ? _right : _wrong,
                ),
              ),
            const SizedBox(height: 12),
            GlowButton(
              colors: const [_amber, _orange],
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

enum _CardState { idle, odd, wrongPick, revealed }

/// A sign with its word; after answering, its meaning and topic.
class _Card extends StatelessWidget {
  const _Card({super.key, required this.sign, required this.showWord, required this.state, required this.onTap});

  final Sign sign;
  final bool showWord;
  final _CardState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final topic = LearnStyle.topic(sign.topicTitle);
    final border = switch (state) {
      _CardState.odd => _right,
      _CardState.wrongPick => _wrong,
      _ => scheme.outlineVariant,
    };
    final revealed = state != _CardState.idle;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: state == _CardState.revealed ? 0.6 : 1,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border, width: state == _CardState.idle ? 1 : 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // One colour for all: topic colours would give the answer away.
              Expanded(
                child: SignImage(sign, fit: BoxFit.cover, color: _cardColor),
              ),
              if (showWord)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: Text(
                    sign.malay,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              if (revealed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
                  child: Text(
                    '${sign.english} · ${topic.emoji} ${sign.topicTitle}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: topic.color, fontWeight: FontWeight.w700),
                  ),
                ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}
