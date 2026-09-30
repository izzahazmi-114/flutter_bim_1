import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../widgets/sign_card.dart';
import 'recognize_screen.dart';
import '../widgets/sign_image.dart';

/// Step through every sign of a category: look, listen, then practise with
/// the camera. A correct practise marks the sign as learned.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.mode, this.topic, this.startAt});

  final SignMode mode;

  /// Only signs of this topic (see [Sign.topicTitle]); null = whole category.
  final String? topic;

  /// Open on this sign (e.g. "Continue learning"); null = first sign.
  final Sign? startAt;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late final Future<List<Sign>> _signs = SignRepository.instance
      .byMode(widget.mode)
      .then((all) => widget.topic == null ? all : all.where((s) => s.topicTitle == widget.topic).toList());
  PageController? _pages;
  int _index = 0;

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
    return _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _go(int i) => _pages!.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.topic ?? '${widget.mode.title} lesson')),
      body: FutureBuilder<List<Sign>>(
        future: _signs,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final signs = snap.data!;
          final pages = _controllerFor(signs);
          return Column(
            children: [
              ListenableBuilder(
                listenable: UserData.instance,
                builder: (context, _) {
                  final learned = UserData.instance.learnedCount(signs);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: learned / signs.length,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('$learned / ${signs.length}'),
                      ],
                    ),
                  );
                },
              ),
              Expanded(
                child: PageView.builder(
                  controller: pages,
                  itemCount: signs.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => _LessonPage(sign: signs[i]),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _index == 0 ? null : () => _go(_index - 1),
                      ),
                      Expanded(child: Text('${_index + 1} of ${signs.length}', textAlign: TextAlign.center)),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _index == signs.length - 1 ? null : () => _go(_index + 1),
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

class _LessonPage extends StatelessWidget {
  const _LessonPage({required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(AppTheme.radius), child: SignImage(sign)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sign.label, style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.bold)),
                  Text('${sign.malay} · ${sign.english}', style: theme.textTheme.titleMedium),
                ],
              ),
            ),
            FavoriteButton(sign: sign),
            IconButton.filledTonal(
              icon: const Icon(Icons.volume_up),
              onPressed: () => Speech.instance.speak(sign.spoken),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: UserData.instance,
          builder: (context, _) {
            final learned = UserData.instance.isLearned(sign);
            if (!sign.recognizable) {
              return FilledButton.icon(
                icon: const Icon(Icons.back_hand_outlined),
                label: const Text('Camera practice coming soon'),
                onPressed: null,
              );
            }
            return FilledButton.icon(
              style: learned ? FilledButton.styleFrom(backgroundColor: Colors.green) : null,
              icon: Icon(learned ? Icons.check_circle : Icons.back_hand_outlined),
              label: Text(learned ? 'Learned — practise again' : 'Practise with camera'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RecognizeScreen(target: sign)),
              ),
            );
          },
        ),
      ],
    );
  }
}
