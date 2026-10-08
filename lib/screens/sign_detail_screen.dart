import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../theme/learn_style.dart';
import '../widgets/sign_image.dart';
import 'recognize_screen.dart';

/// One sign: big photo (tap to zoom), meanings, how-to, listen/practise and
/// a strip of nearby signs from the same category.
class SignDetailScreen extends StatelessWidget {
  const SignDetailScreen({super.key, required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = LearnStyle.of(sign.mode);
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: size.height * 0.46,
            backgroundColor: style.color,
            foregroundColor: Colors.white,
            shape: const Border(),
            leading: const Padding(
              padding: EdgeInsets.all(8),
              child: _RoundButton(child: BackButton()),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: _RoundButton(child: _FavoriteIcon(sign: sign)),
              ),
            ],
            // Rounded top of the content sheet, drawn by the app bar so it sits over the photo.
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Container(
                height: 24,
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: GestureDetector(
                onTap: () => _zoom(context),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: style.color.withValues(alpha: 0.15),
                      child: Hero(
                        tag: 'sign-${sign.key}',
                        child: SignImage(sign, fit: BoxFit.cover, decodeWidth: size.width),
                      ),
                    ),
                    // Fade into the category colour so the title chip reads on any photo.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.25, 0.6, 1],
                          colors: [
                            Colors.black.withValues(alpha: 0.35),
                            Colors.transparent,
                            Colors.transparent,
                            style.color.withValues(alpha: 0.9),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 44,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.zoom_in_rounded, color: Colors.white, size: 16),
                            SizedBox(width: 4),
                            Text('Tap to zoom', style: TextStyle(color: Colors.white, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Tags(sign: sign, style: style),
                  const SizedBox(height: 10),
                  Text(
                    sign.mode == SignMode.word ? sign.malay : sign.label,
                    style: TextStyle(
                      fontSize: sign.mode == SignMode.word ? 36 : 56,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: style.color,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _Meaning(flag: '🇲🇾', label: 'Bahasa Melayu', value: sign.malay, color: style.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Meaning(
                          flag: '🇬🇧',
                          label: 'English',
                          value: sign.english,
                          color: const Color(0xFF3B82F6),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Actions(sign: sign, style: style),
                  const SizedBox(height: 20),
                  _HowTo(sign: sign, style: style),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _MoreSigns(sign: sign, style: style),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Text(
                'Image: Malaysian Sign Language (MSL) Image Dataset, Kaggle (CC BY-SA 4.0).',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _zoom(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (context, _, _) => GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                Center(
                  child: InteractiveViewer(maxScale: 4, child: SignImage(sign, fit: BoxFit.contain)),
                ),
                const SafeArea(child: CloseButton(color: Colors.white)),
              ],
            ),
          ),
        ),
        transitionsBuilder: (context, anim, _, child) => FadeTransition(opacity: anim, child: child),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), shape: BoxShape.circle),
    child: IconTheme(
      data: const IconThemeData(color: Colors.white),
      child: child,
    ),
  );
}

class _FavoriteIcon extends StatelessWidget {
  const _FavoriteIcon({required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final fav = data.isFavorite(sign);
        return IconButton(
          tooltip: fav ? 'Remove from favorites' : 'Add to favorites',
          icon: Icon(
            fav ? Icons.star_rounded : Icons.star_border_rounded,
            color: fav ? const Color(0xFFFACC15) : Colors.white,
          ),
          onPressed: () => data.toggleFavorite(sign),
        );
      },
    );
  }
}

class _Tags extends StatelessWidget {
  const _Tags({required this.sign, required this.style});

  final Sign sign;
  final LearnStyle style;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: UserData.instance,
      builder: (context, _) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Tag(text: '${style.emoji} ${sign.mode.title}', color: style.color),
          if (sign.mode == SignMode.word && sign.topic != null)
            _Tag(
              text: '${LearnStyle.topic(sign.topicTitle).emoji} ${sign.topicTitle}',
              color: LearnStyle.topic(sign.topicTitle).color,
            ),
          if (UserData.instance.isLearned(sign)) const _Tag(text: '✅ Learned', color: BimColors.teal, solid: true),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.solid = false});

  final String text;
  final Color color;
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: solid ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(color: solid ? Colors.white : color, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

class _Meaning extends StatelessWidget {
  const _Meaning({required this.flag, required this.label, required this.value, required this.color});

  final String flag;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: 0.2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$flag  $label',
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ],
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.sign, required this.style});

  final Sign sign;
  final LearnStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          height: 56,
          child: Material(
            color: style.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Speech.instance.speak(sign.spoken),
              child: Tooltip(
                message: 'Listen',
                child: Icon(Icons.volume_up_rounded, color: style.color, size: 28),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 56,
            child: sign.recognizable
                ? Material(
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [style.color, Color.lerp(style.color, Colors.black, 0.25)!]),
                      ),
                      child: InkWell(
                        onTap: () =>
                            Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => RecognizeScreen(target: sign))),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.back_hand_rounded, color: Colors.white),
                            SizedBox(width: 10),
                            // Shrinks with large text sizes rather than overflowing.
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Practise with camera',
                                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                // The camera model can't detect signs added after training.
                : Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text('📷 Camera practice coming soon', style: Theme.of(context).textTheme.bodyMedium),
                  ),
          ),
        ),
      ],
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo({required this.sign, required this.style});

  final Sign sign;
  final LearnStyle style;

  @override
  Widget build(BuildContext context) {
    final text = sign.description?.trim();
    final tips = [
      if (text != null && text.isNotEmpty) text,
      'Look closely at the hand shape and finger positions in the photo.',
      'Say "${sign.spoken}" out loud while you make the sign.',
      if (sign.recognizable) 'Practise with the camera until it recognises you.',
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFACC15).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('💡 How to sign it', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (var i = 0; i < tips.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tips[i], style: const TextStyle(fontSize: 14, height: 1.4))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Horizontal strip of other signs in the same category, starting after this one.
class _MoreSigns extends StatelessWidget {
  const _MoreSigns({required this.sign, required this.style});

  final Sign sign;
  final LearnStyle style;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Sign>>(
      future: SignRepository.instance.byMode(sign.mode),
      builder: (context, snap) {
        final all = snap.data ?? const <Sign>[];
        final i = all.indexWhere((s) => s.key == sign.key);
        final others = [...all.skip(i + 1), ...all.take(i < 0 ? 0 : i)].take(10).toList();
        if (others.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                'More ${sign.mode.title.toLowerCase()} signs',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: others.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, j) {
                  final s = others[j];
                  return GestureDetector(
                    // Replace, so Back returns to the list instead of stacking pages.
                    onTap: () =>
                        Navigator.of(context)
                            .pushReplacement(MaterialPageRoute(builder: (_) => SignDetailScreen(sign: s))),
                    child: SizedBox(
                      width: 88,
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SignImage(s, width: 88, height: 88, fit: BoxFit.cover, decodeWidth: 88),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.mode == SignMode.word ? s.malay : s.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: style.color, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}
