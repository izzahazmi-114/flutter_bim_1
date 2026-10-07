import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// A short phrase made of dictionary word signs, in signing order.
@immutable
class SignPhrase {
  const SignPhrase(this.labels, this.english);

  /// Word sign labels, e.g. ['SAYA', 'MAKAN', 'NASI'].
  final List<String> labels;
  final String english;

  /// Built-in phrases. Every label must be a word in the dictionary
  /// (checked by test/sign_builder_test.dart). Natural Malay word order;
  /// worth having a BIM teacher check them.
  static const all = [
    SignPhrase(['SAYA', 'MAKAN', 'NASI'], 'I eat rice'),
    SignPhrase(['SAYA', 'MINUM', 'AIR'], 'I drink water'),
    SignPhrase(['MANA', 'TANDAS'], 'Where is the toilet?'),
    SignPhrase(['SELAMAT PAGI', 'APA KHABAR'], 'Good morning, how are you?'),
    SignPhrase(['KHABAR BAIK', 'TERIMA KASIH'], 'I am fine, thank you'),
    SignPhrase(['AYAH', 'PERGI', 'KEDAI'], 'Father goes to the shop'),
    SignPhrase(['SIAPA', 'NAMA', 'AWAK'], 'What is your name?'),
    SignPhrase(['AWAK', 'PERGI', 'MANA'], 'Where are you going?'),
    SignPhrase(['NENEK', 'SUDAH', 'TIDUR'], 'Grandmother is already asleep'),
    SignPhrase(['KERETAPI', 'SUDAH', 'SAMPAI'], 'The train has arrived'),
    SignPhrase(['JANGAN', 'CURI', 'DUIT'], "Don't steal money"),
    SignPhrase(['TOLONG', 'AMBIL', 'PAYUNG'], 'Please take the umbrella'),
    SignPhrase(['BERAPA', 'DUIT', 'TEKSI'], 'How much is the taxi?'),
    SignPhrase(['DATUK', 'PERGI', 'HOSPITAL'], 'Grandfather goes to the hospital'),
    SignPhrase(['EMAK', 'BELI', 'NASI LEMAK'], 'Mother buys nasi lemak'),
    SignPhrase(['KAKAK', 'SUKA', 'TEH TARIK'], 'My older sister likes teh tarik'),
    SignPhrase(['SAYA', 'LUPA', 'NAMA', 'AWAK'], 'I forgot your name'),
    SignPhrase(['ADIK LELAKI', 'SUKA', 'MAIN', 'BOLA'], 'My younger brother likes playing ball'),
    SignPhrase(['SAYA', 'BELAJAR', 'BAHASA ISYARAT'], 'I learn sign language'),
    SignPhrase(['ESOK', 'SAYA', 'PERGI', 'SEKOLAH'], 'Tomorrow I go to school'),
    SignPhrase(['ESOK', 'HUJAN', 'BAWA', 'PAYUNG'], 'It will rain tomorrow, bring an umbrella'),
    SignPhrase(['BOLEH', 'SAYA', 'PINJAM', 'PEN'], 'Can I borrow a pen?'),
    SignPhrase(['JANGAN', 'KACAU', 'ADIK PEREMPUAN'], "Don't bother your younger sister"),
    SignPhrase(['ABANG', 'PANDAI', 'MAIN', 'BOLA'], 'My older brother is good at football'),
  ];
}

/// One question: the phrase, its signs in order, and the shuffled tiles
/// to build it from (the phrase's signs plus [extras] that don't belong).
@immutable
class BuilderRound {
  const BuilderRound({required this.phrase, required this.answer, required this.tiles});

  final SignPhrase phrase;
  final List<Sign> answer;
  final List<Sign> tiles;
}

enum BuildCheck { right, wrong, revealed }

/// Sign Builder rules, without any UI so they can be tested: put the signs of
/// a phrase in order by tapping tiles into slots. [triesPerRound] checks per
/// phrase; after the last wrong one the answer is shown.
class SignBuilderGame extends ChangeNotifier {
  SignBuilderGame({required this.rounds}) : assert(rounds.isNotEmpty);

  static const roundCount = 8;
  static const triesPerRound = 3;

  /// Rounds from this one on get a tile that isn't in the phrase.
  static const extraFromRound = 3;

  final List<BuilderRound> rounds;

  int index = 0;
  int score = 0;

  /// Right (on any try) or not, per finished round.
  final results = <bool>[];

  /// Tile indexes placed in the slots, in order.
  final placed = <int>[];

  int triesLeft = triesPerRound;

  /// Set when the current round is over.
  BuildCheck? outcome;

  /// [roundCount] rounds from [phrases] whose signs are all in [signs]:
  /// shortest first, extra tiles from round [extraFromRound].
  static List<BuilderRound> makeRounds(List<SignPhrase> phrases, List<Sign> signs, Random random) {
    final words = {
      for (final s in signs)
        if (s.mode == SignMode.word) s.label: s,
    };
    final usable = [
      for (final p in phrases)
        if (p.labels.every(words.containsKey)) p,
    ]..shuffle(random);
    final chosen = usable.take(roundCount).toList()..sort((a, b) => a.labels.length.compareTo(b.labels.length));
    final pool = words.values.where((s) => s.hasPicture).toList();
    final rounds = <BuilderRound>[];
    for (var i = 0; i < chosen.length; i++) {
      final phrase = chosen[i];
      final answer = [for (final l in phrase.labels) words[l]!];
      final tiles = [...answer];
      if (i >= extraFromRound) {
        final others = pool.where((s) => !phrase.labels.contains(s.label)).toList();
        if (others.isNotEmpty) tiles.add(others[random.nextInt(others.length)]);
      }
      rounds.add(BuilderRound(phrase: phrase, answer: answer, tiles: tiles..shuffle(random)));
    }
    return rounds;
  }

  BuilderRound get current => rounds[index];

  bool get roundOver => outcome != null;

  bool get isLastRound => index == rounds.length - 1;

  bool get over => results.length == rounds.length;

  int get correctCount => results.where((r) => r).length;

  /// Slots are full: ready to check.
  bool get full => placed.length == current.answer.length;

  /// Points for getting it right now: 10 first try, 6 second, 3 third.
  int get pointsNow => const [3, 6, 10][triesLeft - 1];

  /// The signs in the slots, in order.
  List<Sign> get built => [for (final i in placed) current.tiles[i]];

  /// Puts tile [i] in the next empty slot.
  void place(int i) {
    if (roundOver || full || placed.contains(i)) return;
    placed.add(i);
    notifyListeners();
  }

  /// Takes the sign in slot [slot] back out; later ones move up.
  void remove(int slot) {
    if (roundOver || slot >= placed.length) return;
    placed.removeAt(slot);
    notifyListeners();
  }

  /// Checks a full answer. Signs are compared by label, so it doesn't
  /// matter which of two equal tiles was used.
  BuildCheck? check() {
    if (roundOver || !full) return null;
    final right = listEquals([for (final s in built) s.label], current.phrase.labels);
    if (right) {
      score += pointsNow;
      _finish(BuildCheck.right);
    } else if (--triesLeft == 0) {
      _finish(BuildCheck.revealed);
    } else {
      placed.clear();
    }
    notifyListeners();
    return right ? BuildCheck.right : (roundOver ? BuildCheck.revealed : BuildCheck.wrong);
  }

  void _finish(BuildCheck how) {
    outcome = how;
    results.add(how == BuildCheck.right);
  }

  /// Moves on after a finished round.
  void next() {
    if (!roundOver || isLastRound) return;
    index++;
    placed.clear();
    triesLeft = triesPerRound;
    outcome = null;
    notifyListeners();
  }
}
