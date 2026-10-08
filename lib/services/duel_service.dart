import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import 'account.dart';
import 'coop_sprint_game.dart';
import 'sign_motion.dart';
import 'sign_repository.dart';
import 'speed_run_words.dart';
import 'true_false_game.dart';

/// Which game a duel is played with.
enum DuelGame {
  quiz('Quiz', '❓'),
  memory('Memory Match', '🧠'),
  speedrun('Speed Run', '⚡'),
  truefalse('True or False', '✅'),

  /// Co-op: both players' signs add up toward a team goal.
  coop('Co-op Sprint', '🤝');

  const DuelGame(this.title, this.emoji);

  final String title;
  final String emoji;

  /// Memory is won with fewer moves; the others with more points.
  bool get lowerWins => this == memory;

  /// What the score counts, e.g. "18 moves".
  String scoreText(int score) => switch (this) {
    memory => '$score moves',
    coop => '$score signs',
    _ => '$score pts',
  };
}

/// One card of a Memory Match duel, in board order.
typedef DuelCard = ({String sign, bool picture});

/// A sign picture and four meanings to choose from (sign keys, e.g. "alphabet:A").
class DuelQuestion {
  const DuelQuestion({required this.answer, required this.options});

  factory DuelQuestion.fromJson(Map<String, dynamic> j) =>
      DuelQuestion(answer: j['answer'] as String, options: (j['options'] as List).cast<String>());

  final String answer;
  final List<String> options;

  Map<String, dynamic> toJson() => {'answer': answer, 'options': options};
}

/// What a player chose for one question (null = time ran out).
class DuelAnswer {
  const DuelAnswer({required this.chosen, required this.points});

  factory DuelAnswer.fromJson(Map<String, dynamic> j) =>
      DuelAnswer(chosen: j['chosen'] as String?, points: j['points'] as int? ?? 0);

  final String? chosen;
  final int points;

  Map<String, dynamic> toJson() => {'chosen': chosen, 'points': points};
}

class DuelPlayer {
  const DuelPlayer({
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.score,
    this.correct,
    this.timeMs,
    this.answers = const [],
    this.stats = const {},
    this.finished = false,
  });

  factory DuelPlayer.fromRow(Map<String, dynamic> r) => DuelPlayer(
    userId: r['user_id'] as String,
    name: r['name'] as String,
    avatarUrl: r['avatar_url'] as String?,
    score: r['score'] as int?,
    correct: r['correct'] as int?,
    timeMs: r['time_ms'] as int?,
    answers: [for (final a in (r['answers'] as List?) ?? const []) DuelAnswer.fromJson(a as Map<String, dynamic>)],
    stats: (r['stats'] as Map?)?.cast<String, dynamic>() ?? const {},
    finished: r['finished_at'] != null,
  );

  final String userId;
  final String name;
  final String? avatarUrl;
  final int? score;
  final int? correct;
  final int? timeMs;
  final List<DuelAnswer> answers;

  /// Game extras: memory {"pairs"}, speed run {"words", "topSpeed"}.
  final Map<String, dynamic> stats;
  final bool finished;
}

enum DuelOutcome { waiting, won, lost, draw }

class Duel {
  const Duel({
    required this.id,
    required this.code,
    required this.mode,
    this.game = DuelGame.quiz,
    required this.content,
    required this.createdAt,
    required this.expiresAt,
    required this.players,
  });

  factory Duel.fromRow(Map<String, dynamic> r) => Duel(
    id: r['id'] as String,
    code: r['code'] as String,
    mode: SignMode.values.byName(r['category'] as String),
    game: DuelGame.values.asNameMap()[r['game']] ?? DuelGame.quiz,
    content: [for (final q in r['questions'] as List) q as Map<String, dynamic>],
    createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    expiresAt: DateTime.parse(r['expires_at'] as String).toLocal(),
    players: [for (final p in (r['duel_players'] as List?) ?? const []) DuelPlayer.fromRow(p as Map<String, dynamic>)],
  );

  final String id;
  final String code;
  final SignMode mode;
  final DuelGame game;

  /// The game's content as stored (see supabase/012_duel_games.sql).
  final List<Map<String, dynamic>> content;

  List<DuelQuestion> get questions => [for (final q in content) DuelQuestion.fromJson(q)];

  List<DuelCard> get cards => [for (final c in content) (sign: c['sign'] as String, picture: c['picture'] as bool)];

  List<SpeedRunWord> get words => [for (final w in content) SpeedRunWord.fromJson(w)];

  List<TfCard> get tfCards => [for (final c in content) TfCard.fromJson(c)];

  /// Co-op: the sign keys to make, in order.
  List<String> get coopSigns => [for (final c in content) c['sign'] as String];

  bool get isCoop => game == DuelGame.coop;

  /// Co-op: signs both players made so far.
  int get teamTotal => players.fold(0, (a, p) => a + (p.finished ? p.score ?? 0 : 0));
  final DateTime createdAt;
  final DateTime expiresAt;
  final List<DuelPlayer> players;

  DuelPlayer? get me => playerFor(Account.instance.user?.id);

  DuelPlayer? get opponent => opponentOf(Account.instance.user?.id);

  DuelPlayer? playerFor(String? userId) => players.where((p) => p.userId == userId).firstOrNull;

  DuelPlayer? opponentOf(String? userId) => players.where((p) => p.userId != userId).firstOrNull;

  /// Still open for a friend to join.
  bool get joinable => opponent == null && expiresAt.isAfter(DateTime.now());

  DuelOutcome get outcome => outcomeFor(Account.instance.user?.id);

  /// Better score wins (higher, or fewer moves in Memory); on a tie, the
  /// faster player. Co-op is won (by both) when the team reaches the goal.
  DuelOutcome outcomeFor(String? userId) {
    final me = playerFor(userId), them = opponentOf(userId);
    if (me == null || them == null || !me.finished || !them.finished) return DuelOutcome.waiting;
    if (isCoop) return teamTotal >= CoopSprint.goal ? DuelOutcome.won : DuelOutcome.lost;
    if (me.score != them.score) {
      return (me.score! > them.score!) != game.lowerWins ? DuelOutcome.won : DuelOutcome.lost;
    }
    if (me.timeMs != them.timeMs) return me.timeMs! < them.timeMs! ? DuelOutcome.won : DuelOutcome.lost;
    return DuelOutcome.draw;
  }
}

/// Friend Duels in Supabase (supabase/011_duels.sql).
class DuelService {
  DuelService._();

  static const questionCount = 10;
  static const questionTime = Duration(seconds: 10);

  static SupabaseClient get _db => Supabase.instance.client;

  /// 100 for a right answer, plus up to 50 for answering quickly.
  static int points({required bool correct, required Duration left}) =>
      correct ? 100 + (50 * left.inMilliseconds / questionTime.inMilliseconds).round().clamp(0, 50) : 0;

  /// Ten different signs from [signs], each with three other meanings to
  /// pick from. Words need a photo or a recording (otherwise the card would
  /// show the word itself).
  static Future<List<DuelQuestion>> makeQuestions(List<Sign> signs, {Random? random}) async {
    final r = random ?? Random();
    final pool = <Sign>[];
    for (final s in [...signs]..shuffle(r)) {
      if (s.hasImage || (s.mode == SignMode.word && await SignMotion.load(s.label) != null)) pool.add(s);
    }
    final picked = pool.take(questionCount).toList();
    return [
      for (final answer in picked)
        () {
          // Others with a different meaning, so there is only one right choice.
          final others = signs.where((s) => s.key != answer.key && s.english != answer.english).toList()..shuffle(r);
          final options = [answer.key, ...others.take(3).map((s) => s.key)]..shuffle(r);
          return DuelQuestion(answer: answer.key, options: options);
        }(),
    ];
  }

  /// Pairs in a Memory Match duel (the Medium board).
  static const memoryPairs = 8;

  /// Words in a Speed Run duel.
  static const speedRunWords = 10;

  /// A shuffled Memory Match board: each sign twice, picture and meaning.
  static Future<List<DuelCard>> makeMemoryCards(List<Sign> signs, {Random? random}) async {
    final r = random ?? Random();
    final picked = <Sign>[];
    for (final s in [...signs]..shuffle(r)) {
      if (s.hasImage || (s.mode == SignMode.word && await SignMotion.load(s.label) != null)) picked.add(s);
      if (picked.length == memoryPairs) break;
    }
    return [
      for (final s in picked) ...[(sign: s.key, picture: true), (sign: s.key, picture: false)],
    ]..shuffle(r);
  }

  /// Ten words, short ones first and long ones last, using only [letters].
  static List<SpeedRunWord> makeSpeedWords(List<SpeedRunWord> all, Set<String> letters, {Random? random}) {
    final r = random ?? Random();
    final usable = all.where((w) => w.word.split('').every(letters.contains)).toList()..shuffle(r);
    List<SpeedRunWord> take(WordLength l, int n) => usable.where((w) => w.length == l).take(n).toList();
    final words = [...take(WordLength.short, 3), ...take(WordLength.medium, 4), ...take(WordLength.long, 3)];
    // Top up from any length if a group is short of words.
    for (final w in usable) {
      if (words.length >= speedRunWords) break;
      if (!words.contains(w)) words.add(w);
    }
    words.sort((a, b) => a.length.index.compareTo(b.length.index));
    return words.take(speedRunWords).toList();
  }

  /// Signs the camera can recognise in [mode] and that have a photo to
  /// hint with; not J or Z, which are signed with a movement.
  static List<Sign> coopPool(List<Sign> signs, SignMode mode) => [
    for (final s in signs)
      if (s.mode == mode && s.recognizable && s.hasImage && !(mode == SignMode.alphabet && 'JZ'.contains(s.label))) s,
  ];

  /// Makes the content for [game], creates the duel and returns it.
  /// Speed Run always uses letters; True or False mixes every kind.
  static Future<Duel> start(DuelGame game, SignMode mode) async {
    final category = game == DuelGame.speedrun || game == DuelGame.truefalse ? SignMode.alphabet : mode;
    final signs = game == DuelGame.truefalse
        ? await SignRepository.instance.all()
        : await SignRepository.instance.byMode(category);
    final List<Map<String, dynamic>> content = switch (game) {
      DuelGame.quiz => [for (final q in await makeQuestions(signs)) q.toJson()],
      DuelGame.memory => [
        for (final c in await makeMemoryCards(signs)) {'sign': c.sign, 'picture': c.picture},
      ],
      DuelGame.speedrun => [
        for (final w in makeSpeedWords(await SpeedRunWords.instance.all(), {
          for (final s in signs)
            if (s.hasImage && s.label.length == 1) s.label.toUpperCase(),
        }))
          w.toJson(),
      ],
      DuelGame.truefalse => [for (final c in await TrueFalseGame.makeCards(signs)) c.toJson()],
      DuelGame.coop => [
        for (final key in CoopSprint.makeList([for (final s in coopPool(signs, mode)) s.key], Random())) {'sign': key},
      ],
    };
    final created = await create(category, content, game: game);
    return fetch(created.id);
  }

  /// Creates a duel; the current user is its first player. [content] is
  /// the game's questions, cards or words as JSON.
  static Future<({String id, String code})> create(
    SignMode mode,
    List<Map<String, dynamic>> content, {
    DuelGame game = DuelGame.quiz,
  }) async {
    final rows = await _db.rpc(
      'create_duel',
      params: {
        'p_game': game.name,
        'p_category': mode.name,
        'p_questions': content,
        'p_name': Account.instance.name,
        'p_avatar': Account.instance.avatarUrl,
      },
    );
    final row = (rows as List).first as Map<String, dynamic>;
    return (id: row['id'] as String, code: row['code'] as String);
  }

  /// Joins a friend's duel; returns its id. Throws [PostgrestException]
  /// with a readable message for a wrong, full or expired code.
  static Future<String> join(String code) async {
    final id = await _db.rpc(
      'join_duel',
      params: {'p_code': code, 'p_name': Account.instance.name, 'p_avatar': Account.instance.avatarUrl},
    );
    return id as String;
  }

  /// Puts the current name and picture on all the user's duels, so friends
  /// see the new picture (the old file is deleted). Needs 014_duel_profile.sql.
  static Future<void> updateMyProfile() => _db.rpc(
    'update_my_duel_profile',
    params: {'p_name': Account.instance.name, 'p_avatar': Account.instance.avatarUrl},
  );

  static Future<Duel> fetch(String id) async {
    final row = await _db.from('duels').select('*, duel_players(*)').eq('id', id).single();
    return Duel.fromRow(row);
  }

  /// The user's duels, newest first.
  static Future<List<Duel>> mine() async {
    final rows = await _db.from('duels').select('*, duel_players(*)').order('created_at', ascending: false).limit(30);
    return [for (final r in rows) Duel.fromRow(r)];
  }

  /// Saves a Memory Match or Speed Run result.
  static Future<void> submitGame(
    String duelId, {
    required int score,
    required int timeMs,
    Map<String, dynamic> stats = const {},
  }) async {
    await _db
        .from('duel_players')
        .update({
          'score': score,
          'time_ms': timeMs,
          'stats': stats,
          'finished_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('duel_id', duelId)
        .eq('user_id', Account.instance.user!.id);
  }

  static Future<void> submit(String duelId, {required List<DuelAnswer> answers, required int timeMs}) async {
    final userId = Account.instance.user!.id;
    await _db
        .from('duel_players')
        .update({
          'score': answers.fold(0, (a, b) => a + b.points),
          'correct': answers.where((a) => a.points > 0).length,
          'time_ms': timeMs,
          'answers': [for (final a in answers) a.toJson()],
          'finished_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('duel_id', duelId)
        .eq('user_id', userId);
  }
}
