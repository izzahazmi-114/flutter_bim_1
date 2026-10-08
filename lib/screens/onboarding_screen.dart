import 'package:flutter/material.dart';

import '../services/app_settings.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import 'placement_screen.dart';

const _teal = Color(0xFF14B8A6);
const _blue = Color(0xFF3B82F6);
const _colors = [_teal, _blue];

/// First-launch tutorial: what the app does, how to sign to the camera,
/// a daily goal, and a placement quiz for those who know some BIM already.
/// Then goes on to [next] (or back, when opened again from Profile).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.next});

  /// Shown after the tutorial on first launch; null = just close it.
  final Widget? next;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _count = 4;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) =>
      _pages.animateToPage(page, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);

  void _finish() {
    AppSettings.instance.onboarded = true;
    final next = widget.next;
    if (next == null) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => next));
    }
  }

  Future<void> _placement() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlacementScreen()));
    if (mounted) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _count - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _finish, child: Text(widget.next == null ? 'Close' : 'Skip')),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  const _Welcome(),
                  const _CameraTips(),
                  const _DailyGoal(),
                  _Level(onNew: _finish, onKnowSome: _placement),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _count; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _page ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _page ? _teal : _teal.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (!last)
                    GlowButton(
                      colors: _colors,
                      label: _page == 0 ? 'Let\'s go!' : 'Next',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () => _go(_page + 1),
                    )
                  else
                    const SizedBox(height: 56),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A page: a picture on top, a title, and what to know.
class _Page extends StatelessWidget {
  const _Page({required this.art, required this.title, required this.children});

  final Widget art;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      children: [
        Center(child: art),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.emoji, this.title, this.text);

  final String emoji;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
            child: Text(emoji, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    return const _Page(
      art: Mascot(size: 170, mood: MascotMood.happy, celebrateOnStart: true),
      title: 'Hi, I\'m Bimo! 👋',
      children: [
        Text(
          'I\'ll help you learn Bahasa Isyarat Malaysia (BIM), the sign language of the Malaysian Deaf community.',
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 18),
        _Point('📷', 'Sign to the camera', 'Show a sign and the app tells you what it sees.'),
        _Point('📖', 'Look up any sign', 'The dictionary has letters, numbers and everyday words.'),
        _Point('🗺️', 'Learn step by step', 'A learning path, quizzes, games and friends to play with.'),
      ],
    );
  }
}

class _CameraTips extends StatelessWidget {
  const _CameraTips();

  @override
  Widget build(BuildContext context) {
    return const _Page(
      art: _CameraArt(),
      title: 'Signing to the camera',
      children: [
        _Point(
          '☀️',
          'Face the light',
          'Light in front of you, not behind. A bright window behind you hides your hand.',
        ),
        _Point('🧱', 'Plain background', 'A wall works best — not a busy shelf or patterned curtain.'),
        _Point('📏', '30–60 cm away', 'About a bent arm\'s length from the phone, so your whole hand fits.'),
        _Point('✋', 'Whole hand in view', 'Keep your fingers clear and hold each sign still for a moment.'),
      ],
    );
  }
}

/// A phone, a hand and the distance between them.
class _CameraArt extends StatelessWidget {
  const _CameraArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Shrinks to fit narrow phones.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 70,
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outline, width: 3),
            ),
            child: const Column(
              children: [
                SizedBox(height: 8),
                CircleAvatar(radius: 5, backgroundColor: _blue),
                Spacer(),
                Text('✋', style: TextStyle(fontSize: 26)),
                Spacer(),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                '30–60 cm',
                style: TextStyle(fontWeight: FontWeight.w900, color: _teal),
              ),
              SizedBox(
                width: 90,
                child: Row(
                  children: [
                    const Icon(Icons.chevron_left_rounded, color: _teal),
                    Expanded(child: Container(height: 3, color: _teal)),
                    const Icon(Icons.chevron_right_rounded, color: _teal),
                  ],
                ),
              ),
              const Text('☀️', style: TextStyle(fontSize: 22)),
            ],
          ),
          const SizedBox(width: 10),
          const Mascot(size: 120, mood: MascotMood.wink),
        ],
      ),
    );
  }
}

class _DailyGoal extends StatelessWidget {
  const _DailyGoal();

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => _Page(
        art: const Mascot(size: 140, mood: MascotMood.firedUp),
        title: 'Pick a daily goal',
        children: [
          const Text(
            'A little every day is the best way to learn. You can change this any time in Profile.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          for (final MapEntry(key: xp, value: name) in AppSettings.dailyGoals.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: settings.dailyGoal == xp ? _teal.withValues(alpha: 0.12) : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: settings.dailyGoal == xp ? _teal : Theme.of(context).colorScheme.outline,
                    width: settings.dailyGoal == xp ? 2.5 : 1,
                  ),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  onTap: () => settings.dailyGoal = xp,
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Text(switch (xp) {
                    10 => 'About 2 minutes a day',
                    30 => 'About 5 minutes a day',
                    50 => 'About 10 minutes a day',
                    _ => '20 minutes or more a day',
                  }),
                  trailing: Text('$xp XP', style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Level extends StatelessWidget {
  const _Level({required this.onNew, required this.onKnowSome});

  final VoidCallback onNew;
  final VoidCallback onKnowSome;

  @override
  Widget build(BuildContext context) {
    Widget choice(String emoji, String title, String text, List<Color> colors, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 36)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        Text(text, style: TextStyle(color: Colors.white.withValues(alpha: 0.92))),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return _Page(
      art: const Mascot(size: 140, mood: MascotMood.thinking),
      title: 'Do you know any BIM?',
      children: [
        choice('🌱', 'I\'m new to BIM', 'Start from the very first letters.', const [Color(0xFF22C55E), _teal], onNew),
        choice('🎓', 'I know some signs', 'A quick quiz (about a minute) to skip what you know.', const [
          Color(0xFF7C3AED),
          _blue,
        ], onKnowSome),
      ],
    );
  }
}
