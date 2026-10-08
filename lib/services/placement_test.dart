import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/learning_path.dart';
import '../models/sign.dart';
import 'user_data.dart';

/// One part of the placement quiz: a learning path unit (letters A–M,
/// letters N–Z or numbers).
@immutable
class PlacementSection {
  const PlacementSection({required this.unit});

  final PathUnit unit;

  String get title => unit.title;
}

@immutable
class PlacementQuestion {
  const PlacementQuestion({required this.section, required this.answer, required this.options});

  /// Index into [PlacementTest.sections].
  final int section;
  final Sign answer;
  final List<Sign> options;
}

/// The placement quiz, without any UI so it can be tested: a few picture
/// questions per section; a section with [passMark] of [perSection] right
/// counts as known, so its unit is skipped on the learning path.
class PlacementTest {
  PlacementTest({required this.sections, required this.questions});

  static const perSection = 4;
  static const passMark = 3;

  /// The units the quiz can skip.
  static const unitIds = [LearningPath.lettersFirstHalf, LearningPath.lettersSecondHalf, LearningPath.numbers];

  /// Questions from [all] signs: [perSection] per section, with three
  /// other signs of the section as wrong options. Only signs with a photo.
  factory PlacementTest.from(List<Sign> all, Random random) {
    final units = LearningPath.build(all);
    final sections = [
      for (final id in unitIds)
        if (units.where((u) => u.id == id).firstOrNull case final unit?) PlacementSection(unit: unit),
    ];
    final questions = <PlacementQuestion>[];
    for (final (i, section) in sections.indexed) {
      final pictured = section.unit.signs.where((s) => s.hasImage).toList()..shuffle(random);
      if (pictured.length < 4) continue;
      for (final answer in pictured.take(perSection)) {
        final wrong = pictured.where((s) => s != answer).toList()..shuffle(random);
        questions.add(
          PlacementQuestion(section: i, answer: answer, options: [answer, ...wrong.take(3)]..shuffle(random)),
        );
      }
    }
    return PlacementTest(sections: sections, questions: questions);
  }

  final List<PlacementSection> sections;
  final List<PlacementQuestion> questions;

  /// Right or wrong, per answered question.
  final results = <bool>[];

  bool get over => results.length == questions.length;

  PlacementQuestion get current => questions[results.length];

  /// Answers the current question (null = "I don't know"). Returns whether
  /// it was right.
  bool answer(Sign? chosen) {
    final right = chosen == current.answer;
    results.add(right);
    return right;
  }

  int correctIn(int section) => [
    for (final (i, q) in questions.indexed)
      if (q.section == section && i < results.length && results[i]) 1,
  ].length;

  bool passed(int section) => correctIn(section) >= passMark;

  /// Marks the signs of every passed section as known (no XP) and its
  /// checkpoint as passed. Returns the passed sections.
  List<PlacementSection> apply(UserData data) {
    final passed = [
      for (final (i, s) in sections.indexed)
        if (this.passed(i)) s,
    ];
    for (final s in passed) {
      data.markKnown(s.unit.signs);
      data.passCheckpoint(s.unit.checkpoint.id, xp: false);
    }
    return passed;
  }
}
