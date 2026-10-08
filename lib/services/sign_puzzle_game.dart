import 'dart:math';

import 'package:flutter/foundation.dart';

import 'speed_run_words.dart';

/// How a guessed letter compares with the hidden word.
enum LetterResult { absent, present, correct }

/// Sign Puzzle rules, without any UI so they can be tested: guess a hidden
/// five-letter Malay word in six tries, each guess marked green (right
/// place), yellow (in the word) or grey.
class SignPuzzle extends ChangeNotifier {
  SignPuzzle({required this.word}) : assert(word.word.length == length);

  static const length = 5;
  static const maxGuesses = 6;

  /// A random word from [words], not [avoid] (the last one played).
  static SpeedRunWord pickWord(Random random, {String? avoid}) {
    final pool = [
      for (final w in words)
        if (w.word != avoid) w,
    ];
    return pool[random.nextInt(pool.length)];
  }

  /// Marks [guess] against [answer] like Wordle: greens first, then yellows
  /// only for letters the answer still has left over (so a double letter in
  /// the guess isn't yellow twice for one in the answer).
  static List<LetterResult> score(String guess, String answer) {
    final result = List.filled(guess.length, LetterResult.absent);
    final left = <String, int>{};
    for (var i = 0; i < guess.length; i++) {
      if (guess[i] == answer[i]) {
        result[i] = LetterResult.correct;
      } else {
        left[answer[i]] = (left[answer[i]] ?? 0) + 1;
      }
    }
    for (var i = 0; i < guess.length; i++) {
      if (result[i] == LetterResult.correct) continue;
      final n = left[guess[i]] ?? 0;
      if (n > 0) {
        result[i] = LetterResult.present;
        left[guess[i]] = n - 1;
      }
    }
    return result;
  }

  final SpeedRunWord word;

  String get answer => word.word;

  /// Submitted guesses, oldest first.
  final guesses = <String>[];

  /// The row being typed.
  String current = '';

  bool get won => guesses.isNotEmpty && guesses.last == answer;

  bool get over => won || guesses.length == maxGuesses;

  /// Each letter's best result so far, for colouring the keyboard.
  Map<String, LetterResult> get keyResults {
    final keys = <String, LetterResult>{};
    for (final g in guesses) {
      for (final (i, r) in score(g, answer).indexed) {
        final before = keys[g[i]];
        if (before == null || r.index > before.index) keys[g[i]] = r;
      }
    }
    return keys;
  }

  void type(String letter) {
    if (over || current.length == length) return;
    current += letter;
    notifyListeners();
  }

  void backspace() {
    if (over || current.isEmpty) return;
    current = current.substring(0, current.length - 1);
    notifyListeners();
  }

  /// Submits [current]. Returns false (and keeps it) if it's too short.
  bool submit() {
    if (over || current.length < length) return false;
    guesses.add(current);
    current = '';
    notifyListeners();
    return true;
  }

  /// Five-letter Malay words learners will know. A–Z only; few with J or Z,
  /// whose signs move and are harder to read from a photo.
  static const words = [
    SpeedRunWord('RUMAH', 'House'),
    SpeedRunWord('MAKAN', 'Eat'),
    SpeedRunWord('MINUM', 'Drink'),
    SpeedRunWord('MALAM', 'Night'),
    SpeedRunWord('SIANG', 'Daytime'),
    SpeedRunWord('KAWAN', 'Friend'),
    SpeedRunWord('RAKAN', 'Friend'),
    SpeedRunWord('PASAR', 'Market'),
    SpeedRunWord('PANAS', 'Hot'),
    SpeedRunWord('KASIH', 'Love'),
    SpeedRunWord('CINTA', 'Love'),
    SpeedRunWord('TIDUR', 'Sleep'),
    SpeedRunWord('HUJAN', 'Rain'),
    SpeedRunWord('SEJUK', 'Cold'),
    SpeedRunWord('BUNGA', 'Flower'),
    SpeedRunWord('BULAN', 'Moon'),
    SpeedRunWord('POKOK', 'Tree'),
    SpeedRunWord('HUTAN', 'Forest'),
    SpeedRunWord('TANAH', 'Ground'),
    SpeedRunWord('PINTU', 'Door'),
    SpeedRunWord('LAMPU', 'Lamp'),
    SpeedRunWord('KATIL', 'Bed'),
    SpeedRunWord('CAWAN', 'Cup'),
    SpeedRunWord('GARAM', 'Salt'),
    SpeedRunWord('MANIS', 'Sweet'),
    SpeedRunWord('MASAM', 'Sour'),
    SpeedRunWord('PAHIT', 'Bitter'),
    SpeedRunWord('MASIN', 'Salty'),
    SpeedRunWord('PEDAS', 'Spicy'),
    SpeedRunWord('NANAS', 'Pineapple'),
    SpeedRunWord('TELUR', 'Egg'),
    SpeedRunWord('SAYUR', 'Vegetable'),
    SpeedRunWord('MERAH', 'Red'),
    SpeedRunWord('PUTIH', 'White'),
    SpeedRunWord('HITAM', 'Black'),
    SpeedRunWord('BESAR', 'Big'),
    SpeedRunWord('KECIL', 'Small'),
    SpeedRunWord('CEPAT', 'Fast'),
    SpeedRunWord('MARAH', 'Angry'),
    SpeedRunWord('SEDIH', 'Sad'),
    SpeedRunWord('TAKUT', 'Afraid'),
    SpeedRunWord('SAKIT', 'Sick'),
    SpeedRunWord('SIHAT', 'Healthy'),
    SpeedRunWord('LAPAR', 'Hungry'),
    SpeedRunWord('PENAT', 'Tired'),
    SpeedRunWord('DUDUK', 'Sit'),
    SpeedRunWord('MANDI', 'Bathe'),
    SpeedRunWord('MASAK', 'Cook'),
    SpeedRunWord('BASUH', 'Wash'),
    SpeedRunWord('TULIS', 'Write'),
    SpeedRunWord('LIHAT', 'See'),
    SpeedRunWord('CAKAP', 'Speak'),
    SpeedRunWord('BAYAR', 'Pay'),
    SpeedRunWord('PERGI', 'Go'),
    SpeedRunWord('BALIK', 'Go back'),
    SpeedRunWord('MASUK', 'Enter'),
    SpeedRunWord('TURUN', 'Go down'),
    SpeedRunWord('AMBIL', 'Take'),
    SpeedRunWord('TOLAK', 'Push'),
    SpeedRunWord('TARIK', 'Pull'),
    SpeedRunWord('TUTUP', 'Close'),
    SpeedRunWord('MURID', 'Pupil'),
    SpeedRunWord('KELAS', 'Class'),
    SpeedRunWord('SURAT', 'Letter'),
    SpeedRunWord('KEDAI', 'Shop'),
    SpeedRunWord('KOTAK', 'Box'),
    SpeedRunWord('KASUT', 'Shoe'),
    SpeedRunWord('MULUT', 'Mouth'),
    SpeedRunWord('PERUT', 'Stomach'),
    SpeedRunWord('LEHER', 'Neck'),
    SpeedRunWord('BIBIR', 'Lips'),
    SpeedRunWord('POLIS', 'Police'),
    SpeedRunWord('ABANG', 'Older brother'),
    SpeedRunWord('KAKAK', 'Older sister'),
    SpeedRunWord('NENEK', 'Grandmother'),
    SpeedRunWord('DATUK', 'Grandfather'),
    SpeedRunWord('SUAMI', 'Husband'),
    SpeedRunWord('LEMBU', 'Cow'),
    SpeedRunWord('TIKUS', 'Mouse'),
    SpeedRunWord('ARNAB', 'Rabbit'),
    SpeedRunWord('SEMUT', 'Ant'),
    SpeedRunWord('LEBAH', 'Bee'),
    SpeedRunWord('KATAK', 'Frog'),
    SpeedRunWord('TAHUN', 'Year'),
    SpeedRunWord('NANTI', 'Later'),
    SpeedRunWord('EMPAT', 'Four'),
    SpeedRunWord('LAPAN', 'Eight'),
    SpeedRunWord('RATUS', 'Hundred'),
    SpeedRunWord('BOLEH', 'Can'),
    SpeedRunWord('PERLU', 'Need'),
    SpeedRunWord('FAHAM', 'Understand'),
    SpeedRunWord('INGAT', 'Remember'),
    SpeedRunWord('RINDU', 'Miss someone'),
    SpeedRunWord('SALAM', 'Greeting'),
    SpeedRunWord('TAMAN', 'Park'),
    SpeedRunWord('DUNIA', 'World'),
    SpeedRunWord('ANGIN', 'Wind'),
    SpeedRunWord('KILAT', 'Lightning'),
    SpeedRunWord('GURUH', 'Thunder'),
    SpeedRunWord('KAPAL', 'Ship'),
    SpeedRunWord('TEKSI', 'Taxi'),
    SpeedRunWord('WARNA', 'Colour'),
    SpeedRunWord('FILEM', 'Film'),
    SpeedRunWord('SUKAN', 'Sport'),
    SpeedRunWord('LUKIS', 'Draw'),
    SpeedRunWord('KEDAH', 'State'),
    SpeedRunWord('SABAH', 'State'),
    SpeedRunWord('PERAK', 'State'),
    SpeedRunWord('JOHOR', 'State'),
    SpeedRunWord('GAJAH', 'Elephant'),
    SpeedRunWord('JALAN', 'Walk / road'),
    SpeedRunWord('KERJA', 'Work'),
  ];
}
