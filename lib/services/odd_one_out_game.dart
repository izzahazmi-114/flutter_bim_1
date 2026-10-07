import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// One question: three signs from [groupTopic] and one from [oddTopic], at [oddIndex].
@immutable
class OddRound {
  const OddRound({required this.cards, required this.oddIndex, required this.groupTopic, required this.oddTopic});

  final List<Sign> cards;
  final int oddIndex;
  final String groupTopic;
  final String oddTopic;

  Sign get odd => cards[oddIndex];
}

/// Odd One Out rules, without any UI so they can be tested: four word signs,
/// three share a topic (Family, Food, ...). Tap the one that doesn't belong.
class OddOneOutGame extends ChangeNotifier {
  OddOneOutGame({required this.rounds, this.expert = false}) : assert(rounds.isNotEmpty);

  static const roundCount = 10;

  /// Answer within this many seconds for the speed bonus.
  static const fastSeconds = 5.0;

  /// Topics too close to tell apart fairly (is water a thing or food?).
  static const _confusable = [
    {'Things', 'Food'},
    {'People', 'Family'},
  ];

  final List<OddRound> rounds;

  /// Signs only, no words on the cards: double points.
  final bool expert;

  int index = 0;
  int score = 0;

  /// Right or wrong per answered round.
  final results = <bool>[];

  /// The card tapped in the current round, once answered.
  int? picked;

  /// Up to [roundCount] rounds from the word signs in [signs] that have a
  /// picture. Group topics need three signs; consecutive rounds use
  /// different group topics where possible.
  static List<OddRound> makeRounds(List<Sign> signs, Random random) {
    final byTopic = <String, List<Sign>>{};
    for (final s in signs) {
      if (s.mode == SignMode.word && s.hasPicture && (s.topic?.trim() ?? '').isNotEmpty) {
        byTopic.putIfAbsent(s.topicTitle, () => []).add(s);
      }
    }
    final groups = [
      for (final MapEntry(:key, :value) in byTopic.entries)
        if (value.length >= 3) key,
    ];
    if (groups.isEmpty || byTopic.length < 2) return [];
    final rounds = <OddRound>[];
    var order = <String>[];
    for (var i = 0; i < roundCount; i++) {
      if (order.isEmpty) order = [...groups]..shuffle(random);
      final group = order.removeLast();
      final others = [
        for (final t in byTopic.keys)
          if (t != group && !_confusable.any((pair) => pair.containsAll({t, group}))) t,
      ];
      if (others.isEmpty) continue;
      final oddTopic = others[random.nextInt(others.length)];
      final three = ([...byTopic[group]!]..shuffle(random)).take(3).toList();
      final odd = byTopic[oddTopic]![random.nextInt(byTopic[oddTopic]!.length)];
      final oddIndex = random.nextInt(4);
      rounds.add(
        OddRound(cards: [...three]..insert(oddIndex, odd), oddIndex: oddIndex, groupTopic: group, oddTopic: oddTopic),
      );
    }
    return rounds;
  }

  OddRound get current => rounds[index];

  bool get answered => picked != null;

  bool get isLastRound => index == rounds.length - 1;

  bool get over => results.length == rounds.length;

  int get correctCount => results.where((r) => r).length;

  /// Points for a right answer: 10, plus 5 if fast; doubled for [expert].
  int pointsFor({required double seconds}) => (10 + (seconds <= fastSeconds ? 5 : 0)) * (expert ? 2 : 1);

  /// Answers the current round with card [i] after [seconds]. Returns
  /// whether it was the odd one, or null if the round was already answered.
  bool? answer(int i, {required double seconds}) {
    if (answered) return null;
    picked = i;
    final right = i == current.oddIndex;
    if (right) score += pointsFor(seconds: seconds);
    results.add(right);
    notifyListeners();
    return right;
  }

  /// Moves on after an answered round.
  void next() {
    if (!answered || isLastRound) return;
    index++;
    picked = null;
    notifyListeners();
  }
}
