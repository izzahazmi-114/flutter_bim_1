import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// One card that left the play area: sorted into [bin] (null = it reached
/// the bottom first), at game time [at].
@immutable
class SortResult {
  const SortResult({required this.sign, required this.bin, required this.right, required this.at});

  final Sign sign;
  final int? bin;
  final bool right;
  final double at;

  bool get missed => bin == null;
}

/// Sign Sort rules, without any UI so they can be tested: word signs fall one
/// at a time; sort each into its topic's bin before it lands. Two bins to
/// start, a third after [thirdBinAfter] right sorts. Every right sort makes
/// the cards fall faster; a wrong bin or a landed card costs a life.
class SignSortGame extends ChangeNotifier {
  SignSortGame({required this.deck, required this.random, this.expert = false})
    : assert(deck.length >= 2),
      bins = deck.keys.toList() {
    _deal();
  }

  static const lives = 3;

  /// Seconds for a card to fall the whole way, at the start and at most.
  static const startFallSeconds = 6.0;
  static const minFallSeconds = 2.4;

  /// Each right sort takes this much off the fall time.
  static const speedUpPerSort = 0.12;

  static const thirdBinAfter = 10;

  /// From this many right in a row, sorts score double.
  static const comboAt = 5;

  /// Topics too close to tell apart fairly (is water a thing or food?).
  static const _confusable = [
    {'Things', 'Food'},
    {'People', 'Family'},
  ];

  /// The signs of each bin's topic, in bin order.
  final Map<String, List<Sign>> deck;
  final List<String> bins;
  final Random random;

  /// Signs only, no words on the cards: double points.
  final bool expert;

  late Sign card;

  /// How far [card] has fallen: 0 (top) – 1 (bottom).
  double y = 0;

  /// Game time in seconds.
  double time = 0;

  int score = 0;
  int livesLeft = lives;
  int correct = 0;
  int streak = 0;
  int bestStreak = 0;

  /// When the third bin opened (game time), or null.
  double? thirdBinAt;

  final history = <SortResult>[];

  /// Up to three topics (two or more pictured word signs each, never two
  /// that are too alike) and their signs; empty if fewer than two fit.
  static Map<String, List<Sign>> makeDeck(List<Sign> signs, Random random) {
    final byTopic = <String, List<Sign>>{};
    for (final s in signs) {
      if (s.mode == SignMode.word && s.hasPicture && (s.topic?.trim() ?? '').isNotEmpty) {
        byTopic.putIfAbsent(s.topicTitle, () => []).add(s);
      }
    }
    final topics = [
      for (final MapEntry(:key, :value) in byTopic.entries)
        if (value.length >= 2) key,
    ]..shuffle(random);
    final picked = <String>[];
    for (final t in topics) {
      if (picked.length == 3) break;
      if (picked.any((p) => _confusable.any((pair) => pair.containsAll({p, t})))) continue;
      picked.add(t);
    }
    if (picked.length < 2) return {};
    return {for (final t in picked) t: byTopic[t]!};
  }

  int get activeBins => thirdBinAt != null ? 3 : 2;

  bool get over => livesLeft == 0;

  SortResult? get last => history.isEmpty ? null : history.last;

  double get fallSeconds => max(minFallSeconds, startFallSeconds - speedUpPerSort * correct);

  int get sorted => history.length;

  /// Points for the next right sort.
  int get pointsForNext => 10 * (streak + 1 >= comboAt ? 2 : 1) * (expert ? 2 : 1);

  /// Moves the card down by [dt] seconds; a card that lands is a miss.
  void update(double dt) {
    if (over) return;
    time += dt;
    y += dt / fallSeconds;
    if (y >= 1) _finish(null, right: false);
    notifyListeners();
  }

  /// Sorts the card into [bin]. Returns whether it was its topic's bin, or
  /// null if the game is over or [bin] isn't open.
  bool? sort(int bin) {
    if (over || bin < 0 || bin >= activeBins) return null;
    final right = card.topicTitle == bins[bin];
    if (right) score += pointsForNext;
    _finish(bin, right: right);
    notifyListeners();
    return right;
  }

  void _finish(int? bin, {required bool right}) {
    history.add(SortResult(sign: card, bin: bin, right: right, at: time));
    if (right) {
      correct++;
      streak++;
      bestStreak = max(bestStreak, streak);
      if (thirdBinAt == null && bins.length > 2 && correct >= thirdBinAfter) thirdBinAt = time;
    } else {
      streak = 0;
      livesLeft--;
    }
    if (!over) _deal();
  }

  /// A new card from an open bin's topic, never the same sign twice running.
  void _deal() {
    final previous = history.isEmpty ? null : history.last.sign;
    final pool = [
      for (final t in bins.take(activeBins))
        for (final s in deck[t]!)
          if (s.label != previous?.label) s,
    ];
    // Even topics: pick the bin first, then a sign from it.
    final topic = bins[random.nextInt(activeBins)];
    final fromTopic = pool.where((s) => s.topicTitle == topic).toList();
    final from = fromTopic.isEmpty ? pool : fromTopic;
    card = from[random.nextInt(from.length)];
    y = 0;
  }
}
