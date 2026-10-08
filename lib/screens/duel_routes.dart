import 'package:flutter/widgets.dart';

import '../services/duel_service.dart';
import 'coop_play_screen.dart';
import 'duel_play_screen.dart';
import 'memory_match_screen.dart';
import 'speed_run_screen.dart';
import 'true_false_screen.dart';

/// The screen that plays [duel]'s game in duel mode.
Widget duelGameScreen(Duel duel) => switch (duel.game) {
  DuelGame.quiz => DuelPlayScreen(duel: duel),
  DuelGame.memory => MemoryMatchScreen(duel: duel),
  DuelGame.speedrun => SpeedRunScreen(duel: duel),
  DuelGame.truefalse => TrueFalseScreen(duel: duel),
  DuelGame.coop => CoopPlayScreen(duel: duel),
};
