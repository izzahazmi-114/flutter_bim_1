import 'dart:math';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import 'sign_motion.dart';

/// One card: a sign's picture with a meaning that may or may not be its own.
class TfCard {
  const TfCard({required this.sign, required this.shown});

  factory TfCard.fromJson(Map<String, dynamic> j) => TfCard(sign: j['sign'] as String, shown: j['shown'] as String);

  /// Key of the sign in the picture.
  final String sign;

  /// Key of the sign whose meaning is written on the card.
  final String shown;

  bool get isTrue => sign == shown;

  Map<String, dynamic> toJson() => {'sign': sign, 'shown': shown};
}

/// True or False rules, without UI: answer as many cards as possible in
/// [seconds]. A right answer scores 10, plus 2 for each answer in the
/// current streak (up to +20); a wrong one ends the streak and costs
/// [penalty] seconds.
class TrueFalseGame {
  TrueFalseGame(this.cards) : assert(cards.isNotEmpty);

  static const seconds = 60;
  static const penalty = 3;

  final List<TfCard> cards;

  int index = 0;
  int score = 0;
  int correct = 0;
  int wrong = 0;
  int streak = 0;
  int bestStreak = 0;
  double timeLeft = seconds.toDouble();

  /// Cards answered wrongly, to review at the end.
  final mistakes = <TfCard>[];

  /// Cards repeat if a very fast player runs out.
  TfCard get current => cards[index % cards.length];
  TfCard get next => cards[(index + 1) % cards.length];

  bool get over => timeLeft <= 0;

  void tick(double dt) => timeLeft = max(0, timeLeft - dt);

  /// Answers the current card; returns whether it was right and the points.
  ({bool right, int points}) answer({required bool saysTrue}) {
    final card = current;
    index++;
    if (saysTrue == card.isTrue) {
      final points = 10 + 2 * min<int>(streak, 10);
      streak++;
      bestStreak = max(bestStreak, streak);
      correct++;
      score += points;
      return (right: true, points: points);
    }
    streak = 0;
    wrong++;
    mistakes.add(card);
    timeLeft = max(0, timeLeft - penalty);
    return (right: false, points: 0);
  }

  /// [count] cards from [signs], about half of them true. A false card shows
  /// another sign of the same kind with a different meaning. Words need a
  /// photo or a recording (otherwise the picture would be the word itself).
  static Future<List<TfCard>> makeCards(List<Sign> signs, {int count = 80, Random? random}) async {
    final r = random ?? Random();
    final usable = <Sign>[];
    for (final s in signs) {
      if (s.hasImage || (s.mode == SignMode.word && await SignMotion.load(s.label) != null)) usable.add(s);
    }
    if (usable.length < 2) return const [];
    final byMode = <SignMode, List<Sign>>{};
    for (final s in usable) {
      byMode.putIfAbsent(s.mode, () => []).add(s);
    }
    final cards = <TfCard>[];
    String? last;
    while (cards.length < count) {
      final sign = usable[r.nextInt(usable.length)];
      if (sign.key == last) continue; // never the same picture twice in a row
      last = sign.key;
      final others = byMode[sign.mode]!.where((o) => o.key != sign.key && o.english != sign.english).toList();
      final lie = r.nextBool() && others.isNotEmpty;
      cards.add(TfCard(sign: sign.key, shown: lie ? others[r.nextInt(others.length)].key : sign.key));
    }
    return cards;
  }
}
