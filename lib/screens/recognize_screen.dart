import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/frame_cubit.dart';
import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/app_settings.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_card.dart';
import '../widgets/sign_image.dart';

/// Real-time MSL recognition. With [target] set it becomes a practice screen
/// that tells the user when they sign that target correctly (and marks it as
/// learned).
class RecognizeScreen extends StatefulWidget {
  const RecognizeScreen({super.key, this.initialMode = SignMode.alphabet, this.target});

  final SignMode initialMode;
  final Sign? target;

  @override
  State<RecognizeScreen> createState() => _RecognizeScreenState();
}

class _RecognizeScreenState extends State<RecognizeScreen> {
  late final _cubit = RecognitionCubit(mode: widget.target?.mode ?? widget.initialMode);
  String _text = '';

  /// Add each recognised sign to the sentence automatically.
  bool _auto = true;
  Timer? _autoTimer;

  /// How long a sign must stay recognised before it is added, so signs that
  /// flash past while moving between letters are skipped.
  static const _autoHold = Duration(milliseconds: 700);

  @override
  void initState() {
    super.initState();
    _cubit.start();
  }

  void _onStable(Sign sign) {
    UserData.instance.recordActivity();
    UserData.instance.recordRecognition(sign, _cubit.frames.state.confidence ?? 0);
    final target = widget.target;
    if (target != null) {
      if (sign.key == target.key) {
        Sfx.play(Sound.correct);
        UserData.instance.markLearned(sign);
      }
    } else if (AppSettings.instance.saveHistory) {
      UserData.instance.addHistory(sign, _cubit.frames.state.confidence ?? 0);
    }
  }

  void _append() {
    final state = _cubit.state;
    final label = state.stableLabel;
    if (label == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      final joiner = _text.isEmpty || state.mode == SignMode.alphabet ? '' : ' ';
      _text = '$_text$joiner${state.stableSign?.malay ?? label}';
    });
  }

  /// Auto mode: add the sign once it has been held for [_autoHold]. The same
  /// sign is added again only after the hand relaxes or changes sign.
  void _onLabelChanged(String? label) {
    _autoTimer?.cancel();
    if (!_auto || widget.target != null || label == null) return;
    _autoTimer = Timer(_autoHold, () {
      if (mounted && _cubit.state.stableLabel == label) _append();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _cubit),
        BlocProvider.value(value: _cubit.frames),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<RecognitionCubit, RecognitionState>(
            listenWhen: (p, c) => c.stableSign != null && p.stableSign != c.stableSign,
            listener: (context, state) => _onStable(state.stableSign!),
          ),
          BlocListener<RecognitionCubit, RecognitionState>(
            listenWhen: (p, c) => p.stableLabel != c.stableLabel,
            listener: (context, state) => _onLabelChanged(state.stableLabel),
          ),
        ],
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _Header(target: target, onSwitchCamera: _cubit.switchCamera),
                if (target != null)
                  _TargetCard(target: target)
                else if (!kIsWeb) // Modes only matter with a camera.
                  const _ModePicker(),
                const Expanded(
                  child: Padding(padding: EdgeInsets.fromLTRB(16, 10, 16, 0), child: RecognitionCamera()),
                ),
                // No camera on the web, so the result/sentence card has nothing to show.
                if (kIsWeb)
                  const SizedBox(height: 16)
                else
                  _ResultPanel(
                    target: target,
                    text: target == null ? _text : null,
                    auto: _auto,
                    onAuto: (v) => setState(() {
                      _auto = v;
                      if (!v) _autoTimer?.cancel();
                    }),
                    onAppend: _append,
                    onBackspace: () => setState(() {
                      if (_text.isEmpty) return;
                      // Words are added with a leading space; remove the whole last word.
                      final cut = _cubit.state.mode == SignMode.alphabet ? _text.length - 1 : _text.lastIndexOf(' ');
                      _text = cut <= 0 ? '' : _text.substring(0, cut);
                    }),
                    onClear: () => setState(() => _text = ''),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.target, required this.onSwitchCamera});

  final Sign? target;
  final VoidCallback onSwitchCamera;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          if (canPop) const BackButton() else const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  target == null ? 'Recognize ✋' : 'Practise',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                Text(
                  target == null ? 'Sign in front of the camera' : 'Copy the sign until it turns green',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          // No camera on the web.
          if (!kIsWeb)
            IconButton.filledTonal(
              tooltip: 'Switch camera',
              icon: const Icon(Icons.cameraswitch_rounded),
              onPressed: onSwitchCamera,
            ),
        ],
      ),
    );
  }
}

/// Three colourful mode buttons.
class _ModePicker extends StatelessWidget {
  const _ModePicker();

  @override
  Widget build(BuildContext context) {
    final mode = context.select((RecognitionCubit c) => c.state.mode);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final m in SignMode.values) ...[
            if (m != SignMode.values.first) const SizedBox(width: 8),
            Expanded(
              child: _ModeButton(mode: m, selected: m == mode),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.mode, required this.selected});

  final SignMode mode;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final style = LearnStyle.of(mode);
    return Material(
      color: selected ? style.color : style.color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.read<RecognitionCubit>().setMode(mode),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              Icon(style.icon, color: selected ? Colors.white : style.color, size: 22),
              const SizedBox(height: 2),
              Text(
                mode.title,
                style: TextStyle(
                  color: selected ? Colors.white : style.color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Practice mode: the sign to copy, with its reference photo.
class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.target});

  final Sign target;

  @override
  Widget build(BuildContext context) {
    final style = LearnStyle.of(target.mode);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: style.color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SignImage(target, width: 64, height: 64, fit: BoxFit.cover, decodeWidth: 64),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🎯 Your target',
                  style: TextStyle(color: style.color, fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Text(
                  target.mode == SignMode.word ? target.malay : target.label,
                  style: TextStyle(color: style.color, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                Text(target.english, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.target,
    required this.text,
    required this.auto,
    required this.onAuto,
    required this.onAppend,
    required this.onBackspace,
    required this.onClear,
  });

  final Sign? target;
  final String? text;
  final bool auto;
  final ValueChanged<bool> onAuto;
  final VoidCallback onAppend;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Rebuilds only when the stable sign changes or a hand appears/disappears.
    final state = context.watch<RecognitionCubit>().state;
    final hasHand = context.select((FrameCubit c) => c.state.frame?.primaryHand != null);
    final stable = state.stableLabel;
    final sign = state.stableSign;
    final correct = target != null && stable == target!.label;
    final style = LearnStyle.of(state.mode);
    final color = correct ? const Color(0xFF16A34A) : style.color;

    final Widget result;
    if (correct) {
      result = const _Message(emoji: '🎉', title: 'Betul! Correct!', subtitle: 'Marked as learned');
    } else if (!hasHand) {
      result = const _Message(emoji: '👋', title: 'Ready!', subtitle: 'Show your hand');
    } else if (stable == null) {
      result = const _Message(emoji: '🤔', title: 'Reading…', subtitle: 'Hold your sign steady');
    } else {
      result = Row(
        children: [
          // The recognised sign's reference photo, to compare with your hand.
          if (sign != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SignImage(sign, width: 60, height: 60, fit: BoxFit.cover, decodeWidth: 60),
            )
          else
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
              child: Icon(style.icon, color: Colors.white),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sign != null && sign.mode == SignMode.word ? sign.malay : stable,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 30, height: 1.1, fontWeight: FontWeight.w800, color: color),
                ),
                if (sign != null)
                  Text(sign.english, style: theme.textTheme.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                _ConfidenceBar(color: color),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: correct ? const Color(0xFFDCFCE7) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: correct ? const Color(0xFF86EFAC) : theme.colorScheme.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: result),
              const SizedBox(width: 8),
              if (sign != null) FavoriteButton(sign: sign),
              _CircleAction(
                icon: Icons.volume_up_rounded,
                tooltip: 'Speak',
                color: color,
                onTap: stable == null ? null : () => Speech.instance.speak(sign?.spoken ?? stable),
              ),
              // Manual add only when auto mode is off.
              if (text != null && !auto) ...[
                const SizedBox(width: 8),
                _CircleAction(
                  icon: Icons.add_rounded,
                  tooltip: 'Add to text',
                  color: color,
                  filled: true,
                  onTap: stable == null ? null : onAppend,
                ),
              ],
            ],
          ),
          if (text != null) ...[
            const SizedBox(height: 10),
            _SentenceBar(text: text!, auto: auto, onAuto: onAuto, onBackspace: onBackspace, onClear: onClear),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.emoji, required this.title, required this.subtitle});

  final String emoji;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(emoji, style: const TextStyle(fontSize: 30)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ],
  );
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final bg = filled ? color : color.withValues(alpha: 0.12);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? bg : Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: enabled ? (filled ? Colors.white : color) : Theme.of(context).disabledColor),
          ),
        ),
      ),
    );
  }
}

/// Text built from recognised signs, with edit and speak buttons.
class _SentenceBar extends StatelessWidget {
  const _SentenceBar({
    required this.text,
    required this.auto,
    required this.onAuto,
    required this.onBackspace,
    required this.onClear,
  });

  final String text;
  final bool auto;
  final ValueChanged<bool> onAuto;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final empty = text.isEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full width, wraps onto up to 3 lines and scrolls; reverse keeps the
          // newest signs (the end) in view.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 30, maxHeight: 96),
            child: SingleChildScrollView(
              reverse: true,
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  empty ? (auto ? 'Your sentence will appear here…' : 'Tap + to add signs…') : text,
                  style: empty
                      ? theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)
                      : TextStyle(
                          fontSize: 22,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: theme.colorScheme.onSurface,
                        ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              _AutoChip(value: auto, onChanged: onAuto),
              const Spacer(),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.backspace_outlined, size: 20),
                onPressed: empty ? null : onBackspace,
              ),
              IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: empty ? null : onClear,
              ),
              IconButton(
                tooltip: 'Speak sentence',
                icon: const Icon(Icons.record_voice_over_rounded, size: 20),
                onPressed: empty ? null : () => Speech.instance.speak(text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Auto / manual switch for building the sentence.
class _AutoChip extends StatelessWidget {
  const _AutoChip({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16A34A);
    return Tooltip(
      message: value ? 'Signs are added automatically. Tap to add manually.' : 'Tap to add signs automatically',
      child: Material(
        color: value ? green : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  value ? Icons.auto_awesome_rounded : Icons.touch_app_rounded,
                  size: 14,
                  color: value ? Colors.white : green,
                ),
                const SizedBox(width: 4),
                Text(
                  value ? 'Auto' : 'Manual',
                  style: TextStyle(color: value ? Colors.white : green, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Per-frame: confidence of the stable prediction.
class _ConfidenceBar extends StatelessWidget {
  const _ConfidenceBar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    // Rounded to 5% steps so it doesn't rebuild on every tiny change.
    final confidence = context.select((FrameCubit c) => ((c.state.confidence ?? 0) * 20).round() / 20);
    return Row(
      children: [
        Expanded(
          child: LinearProgressIndicator(
            value: confidence,
            minHeight: 6,
            borderRadius: BorderRadius.circular(6),
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(confidence * 100).round()}%',
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
