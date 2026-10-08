import 'package:flutter/foundation.dart';

import 'sign.dart';
import 'sign_mode.dart';

enum StepKind { lesson, checkpoint }

/// One stop on the learning path: a short lesson of a few signs, or the
/// checkpoint quiz at the end of a unit.
@immutable
class PathStep {
  const PathStep({required this.id, required this.kind, required this.title, required this.signs});

  final String id;
  final StepKind kind;

  /// E.g. "A – E", or "Checkpoint".
  final String title;

  /// The lesson's signs, or (checkpoint) the whole unit's.
  final List<Sign> signs;

  bool get isCheckpoint => kind == StepKind.checkpoint;
}

/// A group of lessons ending in a checkpoint, e.g. "Letters A – M".
@immutable
class PathUnit {
  const PathUnit({required this.id, required this.title, required this.mode, required this.steps});

  final String id;
  final String title;
  final SignMode mode;
  final List<PathStep> steps;

  PathStep get checkpoint => steps.last;

  List<Sign> get signs => checkpoint.signs;
}

/// The lessons as one path, made from the dictionary (so new words join
/// in): letters in two units, then numbers, then words by topic. Each unit
/// is split into lessons of about [lessonSize] signs and ends with a
/// checkpoint. Checkpoint ids depend only on the unit, so passing one stays
/// passed when signs are added.
class LearningPath {
  LearningPath._();

  static const lessonSize = 5;

  /// Unit ids, also used by the placement quiz.
  static const lettersFirstHalf = 'alphabet-1';
  static const lettersSecondHalf = 'alphabet-2';
  static const numbers = 'number';

  static String checkpointId(String unitId) => 'cp:$unitId';

  static List<PathUnit> build(List<Sign> all) {
    final letters = all.where((s) => s.mode == SignMode.alphabet).toList()..sort((a, b) => a.label.compareTo(b.label));
    final half = (letters.length / 2).ceil();
    final digits = all.where((s) => s.mode == SignMode.number).toList()
      ..sort((a, b) => (int.tryParse(a.label) ?? 0).compareTo(int.tryParse(b.label) ?? 0));
    final byTopic = <String, List<Sign>>{};
    for (final s in all.where((s) => s.mode == SignMode.word)) {
      byTopic.putIfAbsent(s.topicTitle, () => []).add(s);
    }
    // Biggest topics first (the everyday ones); "Other" last.
    final topics = byTopic.keys.toList()
      ..sort((a, b) {
        if (a == 'Other' || b == 'Other') return a == 'Other' ? 1 : -1;
        final bySize = byTopic[b]!.length.compareTo(byTopic[a]!.length);
        return bySize != 0 ? bySize : a.compareTo(b);
      });
    return [
      if (letters.isNotEmpty) _unit(lettersFirstHalf, 'Letters', SignMode.alphabet, letters.sublist(0, half)),
      if (letters.length > half) _unit(lettersSecondHalf, 'Letters', SignMode.alphabet, letters.sublist(half)),
      if (digits.isNotEmpty) _unit(numbers, 'Numbers', SignMode.number, digits),
      for (final t in topics)
        _unit('word:$t', t, SignMode.word, byTopic[t]!..sort((a, b) => a.label.compareTo(b.label))),
    ];
  }

  static PathUnit _unit(String id, String name, SignMode mode, List<Sign> signs) {
    final words = mode == SignMode.word;
    String range(List<Sign> s) => words
        ? s.map((x) => x.malay).take(2).join(', ') + (s.length > 2 ? '…' : '')
        : '${s.first.label} – ${s.last.label}';
    final chunks = <List<Sign>>[];
    for (var i = 0; i < signs.length; i += lessonSize) {
      chunks.add(signs.sublist(i, i + lessonSize > signs.length ? signs.length : i + lessonSize));
    }
    // A last lesson of one or two signs joins the one before.
    if (chunks.length > 1 && chunks.last.length < 3) chunks[chunks.length - 2].addAll(chunks.removeLast());
    return PathUnit(
      id: id,
      title: words ? name : '$name ${range(signs)}',
      mode: mode,
      steps: [
        for (final (i, c) in chunks.indexed) PathStep(id: '$id:$i', kind: StepKind.lesson, title: range(c), signs: c),
        PathStep(id: checkpointId(id), kind: StepKind.checkpoint, title: 'Checkpoint', signs: signs),
      ],
    );
  }
}
