import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/placement_test.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';

const _violet = Color(0xFF7C3AED);
const _blue = Color(0xFF2563EB);
const _colors = [_violet, _blue];
const _right = Color(0xFF22C55E);
const _wrong = Color(0xFFEF4444);

/// A quick quiz on letters and numbers: sections the learner already knows
/// are skipped on the learning path. Pops with true once finished.
class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key, this.random});

  /// For tests: the same questions every time.
  final Random? random;

  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends State<PlacementScreen> {
  PlacementTest? _test;
  Sign? _picked;
  bool _answered = false;
  List<PlacementSection>? _skipped;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    if (!mounted) return;
    setState(() => _test = PlacementTest.from(all, widget.random ?? Random()));
  }

  void _answer(Sign? chosen) {
    final test = _test!;
    if (_answered) return;
    final right = test.answer(chosen);
    Sfx.play(right ? Sound.correct : Sound.wrong);
    setState(() {
      _picked = chosen;
      _answered = true;
    });
    Timer(Duration(milliseconds: right ? 600 : 1200), () {
      if (!mounted) return;
      setState(() {
        _picked = null;
        _answered = false;
        if (test.over) {
          _skipped = test.apply(UserData.instance);
          Sfx.play(Sound.complete);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final test = _test;
    return Scaffold(
      appBar: AppBar(title: const Text('🎓 Placement quiz')),
      body: SafeArea(
        child: test == null
            ? const Center(child: CircularProgressIndicator())
            : test.questions.isEmpty
            ? const Center(child: Text('No signs to ask about yet.'))
            : _skipped != null
            ? _results(context, test)
            : _question(context, test),
      ),
    );
  }

  Widget _question(BuildContext context, PlacementTest test) {
    final theme = Theme.of(context);
    final q = _answered ? test.questions[test.results.length - 1] : test.current;
    final n = test.results.length + (_answered ? 0 : 1);
    final section = test.sections[q.section];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Text('$n / ${test.questions.length}', style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(width: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: test.results.length / test.questions.length,
                  minHeight: 10,
                  color: _violet,
                  backgroundColor: _violet.withValues(alpha: 0.15),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          section.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(color: _violet, fontWeight: FontWeight.w900),
        ),
        Text(
          'Which sign is this?',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: _colors),
              borderRadius: BorderRadius.circular(24),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: 220,
                height: min(220, MediaQuery.sizeOf(context).height * 0.3),
                child: SignImage(q.answer, fit: BoxFit.cover),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.2,
          children: [
            for (final o in q.options)
              _Option(
                key: ValueKey('placement-${o.label}'),
                label: o.label,
                color: !_answered
                    ? null
                    : o == q.answer
                    ? _right
                    : o == _picked
                    ? _wrong
                    : null,
                onTap: () => _answer(o),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _answered ? null : () => _answer(null), child: const Text('I don\'t know')),
      ],
    );
  }

  Widget _results(BuildContext context, PlacementTest test) {
    final theme = Theme.of(context);
    final skipped = _skipped!;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: Mascot(
                size: 120,
                mood: skipped.isEmpty ? MascotMood.happy : MascotMood.proud,
                celebrateOnStart: skipped.isNotEmpty,
              ),
            ),
            Text(
              skipped.isEmpty
                  ? 'Let\'s start from the beginning!'
                  : skipped.length == test.sections.length
                  ? 'Wow, you know them all! 🎉'
                  : 'Nice — you can skip ahead!',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              skipped.isEmpty
                  ? 'Your learning path starts with the first letters.'
                  : 'These are marked as learned on your path:',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            for (final (i, s) in test.sections.indexed)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    test.passed(i) ? Icons.check_circle_rounded : Icons.school_rounded,
                    color: test.passed(i) ? _right : _violet,
                    size: 30,
                  ),
                  title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(
                    '${test.correctIn(i)} of ${PlacementTest.perSection} right · '
                    '${test.passed(i) ? 'skipped' : 'to learn'}',
                  ),
                ),
              ),
            const SizedBox(height: 16),
            GlowButton(
              colors: _colors,
              label: 'Go to my path',
              icon: Icons.map_rounded,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
        if (skipped.isNotEmpty) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 50))),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({super.key, required this.label, required this.color, required this.onTap});

  final String label;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color;
    return Material(
      color: c?.withValues(alpha: 0.15) ?? scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c ?? scheme.outlineVariant, width: c == null ? 1.5 : 3),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Center(
          child: Text(label, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        ),
      ),
    );
  }
}
