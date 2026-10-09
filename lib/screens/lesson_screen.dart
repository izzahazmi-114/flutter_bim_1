import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/shop_item.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/sign_image.dart';
import 'recognize_screen.dart';

/// Step through every sign of a category as flashcards: look, listen, then
/// practise with the camera. A correct practise marks the sign as learned.
/// "Test me" hides the answer until the card is tapped.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.mode, this.topic, this.startAt, this.signs, this.title});

  final SignMode mode;

  /// Only signs of this topic (see [Sign.topicTitle]); null = whole category.
  final String? topic;

  /// Open on this sign (e.g. "Continue learning"); null = first sign.
  final Sign? startAt;

  /// Just these signs (a learning path lesson), instead of a category.
  final List<Sign>? signs;
  final String? title;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late final Future<List<Sign>> _signs = widget.signs != null
      ? Future.value(widget.signs)
      : SignRepository.instance
            .byMode(widget.mode)
            .then((all) => widget.topic == null ? all : all.where((s) => s.topicTitle == widget.topic).toList());
  final _strip = ScrollController();
  PageController? _pages;
  int _index = 0;
  bool _testMode = false;

  static const _thumb = 52.0;
  static const _thumbGap = 8.0;

  @override
  void initState() {
    super.initState();
    // Opening a lesson counts towards today's streak (after the first frame,
    // since it notifies listeners).
    WidgetsBinding.instance.addPostFrameCallback((_) => UserData.instance.recordActivity());
  }

  PageController _controllerFor(List<Sign> signs) {
    if (_pages != null) return _pages!;
    final start = widget.startAt == null ? -1 : signs.indexWhere((s) => s.key == widget.startAt!.key);
    _index = start < 0 ? 0 : start;
    if (_index > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _scrollStrip(jump: true));
    return _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages?.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _go(int i) => _pages!.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);

  /// Keep the current thumbnail roughly centred.
  void _scrollStrip({bool jump = false}) {
    if (!_strip.hasClients) return;
    final width = _strip.position.viewportDimension;
    final target = (16 + _index * (_thumb + _thumbGap) - (width - _thumb) / 2).clamp(
      0.0,
      _strip.position.maxScrollExtent,
    );
    if (jump) {
      _strip.jumpTo(target);
    } else {
      _strip.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void _finish(List<Sign> signs) {
    final learned = UserData.instance.learnedCount(signs);
    final messenger = ScaffoldMessenger.of(context);
    Sfx.play(Sound.complete);
    lessonCompletedPulse.value++;
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text('🎉 Lesson done! $learned of ${signs.length} signs learned')));
  }

  @override
  Widget build(BuildContext context) {
    final style = LearnStyle.of(widget.mode);
    return Scaffold(
      body: FutureBuilder<List<Sign>>(
        future: _signs,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final signs = snap.data!;
          if (signs.isEmpty) return const Center(child: Text('No signs in this lesson yet'));
          final pages = _controllerFor(signs);
          final last = _index == signs.length - 1;
          return Column(
            children: [
              _Header(
                title: widget.title ?? widget.topic ?? widget.mode.title,
                style: style,
                signs: signs,
                testMode: _testMode,
                onTestMode: (v) => setState(() => _testMode = v),
              ),
              SizedBox(
                height: _thumb + 20,
                child: ListenableBuilder(
                  listenable: UserData.instance,
                  builder: (context, _) => ListView.separated(
                    controller: _strip,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    itemCount: signs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: _thumbGap),
                    itemBuilder: (context, i) => _Thumb(
                      sign: signs[i],
                      size: _thumb,
                      color: style.color,
                      selected: i == _index,
                      learned: UserData.instance.isLearned(signs[i]),
                      onTap: () => _go(i),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: pages,
                  itemCount: signs.length,
                  onPageChanged: (i) {
                    setState(() => _index = i);
                    _scrollStrip();
                  },
                  itemBuilder: (context, i) => _LessonPage(
                    // New key per mode so a revealed card hides again when Test me is turned on.
                    key: ValueKey('${signs[i].key}-$_testMode'),
                    sign: signs[i],
                    style: style,
                    hideAnswer: _testMode,
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      _RoundNav(
                        icon: Icons.arrow_back_rounded,
                        color: style.color,
                        onTap: _index == 0 ? null : () => _go(_index - 1),
                      ),
                      Expanded(
                        child: Text(
                          '${_index + 1} / ${signs.length}',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: style.color, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: last ? const Color(0xFF16A34A) : style.color,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 22),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          iconAlignment: IconAlignment.end,
                          icon: Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded),
                          label: Text(last ? 'Finish' : 'Next', style: const TextStyle(fontSize: 16)),
                          onPressed: last ? () => _finish(signs) : () => _go(_index + 1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Category-coloured header: back, title, learned progress and the Test me switch.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.style,
    required this.signs,
    required this.testMode,
    required this.onTestMode,
  });

  final String title;
  final LearnStyle style;
  final List<Sign> signs;
  final bool testMode;
  final ValueChanged<bool> onTestMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [style.color, Color.lerp(style.color, Colors.black, 0.2)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  const BackButton(color: Colors.white),
                  Expanded(
                    child: Text(
                      '${style.emoji} $title',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _TestToggle(value: testMode, onChanged: onTestMode),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 8),
                child: ListenableBuilder(
                  listenable: UserData.instance,
                  builder: (context, _) {
                    final learned = UserData.instance.learnedCount(signs);
                    return Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: learned / signs.length,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '✅ $learned / ${signs.length}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TestToggle extends StatelessWidget {
  const _TestToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: value ? Colors.white : Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            value ? '🙈 Test me: on' : '🙈 Test me',
            style: TextStyle(
              color: value ? const Color(0xFF0F172A) : Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.sign,
    required this.size,
    required this.color,
    required this.selected,
    required this.learned,
    required this.onTap,
  });

  final Sign sign;
  final double size;
  final Color color;
  final bool selected;
  final bool learned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? color : Colors.transparent, width: 2.5),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Opacity(
                opacity: selected ? 1 : 0.75,
                child: SignImage(sign, fit: BoxFit.cover, decodeWidth: size),
              ),
            ),
            if (learned)
              const Positioned(
                right: 2,
                bottom: 2,
                child: CircleAvatar(
                  radius: 8,
                  backgroundColor: Color(0xFF16A34A),
                  child: Icon(Icons.check_rounded, size: 11, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundNav extends StatelessWidget {
  const _RoundNav({required this.icon, required this.color, required this.onTap});

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? color.withValues(alpha: 0.12) : Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(icon, color: enabled ? color : Theme.of(context).disabledColor),
        ),
      ),
    );
  }
}

/// One flashcard: photo, answer (hidden in Test me until tapped) and actions.
class _LessonPage extends StatefulWidget {
  const _LessonPage({super.key, required this.sign, required this.style, required this.hideAnswer});

  final Sign sign;
  final LearnStyle style;
  final bool hideAnswer;

  @override
  State<_LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<_LessonPage> {
  late bool _revealed = !widget.hideAnswer;

  void _reveal() {
    if (_revealed) return;
    setState(() => _revealed = true);
    Speech.instance.speak(widget.sign.spoken);
  }

  @override
  Widget build(BuildContext context) {
    final sign = widget.sign;
    final style = widget.style;
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    // Photo takes about half the space, so the actions stay visible on small phones.
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          GestureDetector(
            onTap: _reveal,
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: style.color.withValues(alpha: 0.35), width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: (box.maxHeight * 0.45).clamp(150.0, 420.0),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: style.color.withValues(alpha: 0.08),
                          child: SignImage(sign, fit: BoxFit.cover, decodeWidth: width),
                        ),
                        ListenableBuilder(
                          listenable: UserData.instance,
                          builder: (context, _) => UserData.instance.isLearned(sign)
                              ? Positioned(
                                  left: 12,
                                  top: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16A34A),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      '✅ Learned',
                                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                      child: _revealed ? _answer(sign, style, theme) : _hidden(style),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _SquareAction(
                icon: Icons.volume_up_rounded,
                label: 'Listen',
                color: style.color,
                onTap: () => Speech.instance.speak(sign.spoken),
              ),
              const SizedBox(width: 10),
              ListenableBuilder(
                listenable: UserData.instance,
                builder: (context, _) {
                  final fav = UserData.instance.isFavorite(sign);
                  return _SquareAction(
                    icon: fav ? Icons.star_rounded : Icons.star_border_rounded,
                    label: fav ? 'Saved' : 'Save',
                    color: const Color(0xFFEAB308),
                    onTap: () => UserData.instance.toggleFavorite(sign),
                  );
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PractiseButton(sign: sign, style: style),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _answer(Sign sign, LearnStyle style, ThemeData theme) {
    final isWord = sign.mode == SignMode.word;
    return Column(
      key: const ValueKey('answer'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isWord ? sign.malay : sign.label,
          style: TextStyle(
            fontSize: isWord ? 32 : 46,
            height: 1.05,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: style.color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isWord ? '🇬🇧 ${sign.english}' : '🇲🇾 ${sign.malay}   ·   🇬🇧 ${sign.english}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        if (sign.description?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 10),
          Text('💡 ${sign.description!.trim()}', style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
        ],
      ],
    );
  }

  Widget _hidden(LearnStyle style) {
    return Row(
      key: const ValueKey('hidden'),
      children: [
        const Text('🤔', style: TextStyle(fontSize: 34)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What is this sign?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: style.color),
              ),
              const Text('Tap the card to reveal the answer'),
            ],
          ),
        ),
      ],
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 64,
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              Text(
                label,
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PractiseButton extends StatelessWidget {
  const _PractiseButton({required this.sign, required this.style});

  final Sign sign;
  final LearnStyle style;

  @override
  Widget build(BuildContext context) {
    // The camera model can't detect signs added after training.
    if (!sign.recognizable) {
      return Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text('📷 Practice coming soon', style: Theme.of(context).textTheme.bodyMedium),
      );
    }
    return ListenableBuilder(
      listenable: UserData.instance,
      builder: (context, _) {
        final learned = UserData.instance.isLearned(sign);
        final color = learned ? const Color(0xFF16A34A) : style.color;
        return Material(
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            height: 60,
            decoration: BoxDecoration(gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.2)!])),
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecognizeScreen(target: sign))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(learned ? Icons.replay_rounded : Icons.back_hand_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  // Shrinks with large text sizes rather than overflowing.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        learned ? 'Practise again' : 'Practise',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
