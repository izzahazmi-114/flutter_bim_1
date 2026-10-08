import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'duel_service.dart';
import 'user_data.dart';

/// Notices, while the app is open, when a friend finishes a duel: checks
/// on start, when the app comes back to the front and every minute. Each
/// finished duel is announced once ([pending]); the first check on a phone
/// only remembers existing results, so old duels don't all pop up at once.
///
/// When the app is closed nothing runs; that would need push notifications.
class DuelWatcher extends ChangeNotifier with WidgetsBindingObserver {
  DuelWatcher._();

  static final DuelWatcher instance = DuelWatcher._();

  static const _seenKey = 'duelsAnnounced';
  static const _every = Duration(minutes: 1);

  late SharedPreferences _prefs;
  late Set<String> _seen;
  final _queue = <Duel>[];
  Timer? _timer;
  bool _checking = false;
  bool _foreground = true;

  void init(SharedPreferences prefs) {
    _prefs = prefs;
    _seen = (prefs.getStringList(_seenKey) ?? []).toSet();
    WidgetsBinding.instance.addObserver(this);
    Account.instance.addListener(_onAccount);
    _onAccount();
  }

  /// Next finished duel to announce, if any. Call [take] once shown.
  Duel? get pending => _queue.firstOrNull;

  void take() {
    if (_queue.isNotEmpty) _queue.removeAt(0);
  }

  /// The result is on screen already (e.g. the player opened it): don't
  /// announce it again, and count it for the badges.
  void markSeen(Duel duel) {
    if (duel.outcome == DuelOutcome.waiting) return;
    UserData.instance.recordDuelResult(duel.id, won: duel.outcome == DuelOutcome.won, coop: duel.isCoop);
    _queue.removeWhere((d) => d.id == duel.id);
    if (_seen.add(duel.id)) _save();
  }

  void _onAccount() {
    _timer?.cancel();
    _queue.clear();
    if (!Account.instance.signedIn) return;
    check();
    _timer = Timer.periodic(_every, (_) {
      if (_foreground) check();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && Account.instance.signedIn) check();
  }

  Future<void> check() async {
    if (_checking || !Account.instance.signedIn) return;
    _checking = true;
    try {
      final duels = await DuelService.mine();
      // First check on this phone: just remember what's already finished.
      final first = !_prefs.containsKey(_seenKey);
      var added = false;
      for (final d in duels) {
        if (d.outcome == DuelOutcome.waiting || _seen.contains(d.id)) continue;
        _seen.add(d.id);
        UserData.instance.recordDuelResult(d.id, won: d.outcome == DuelOutcome.won, coop: d.isCoop);
        if (!first) {
          _queue.add(d);
          added = true;
        }
      }
      _save();
      if (added) notifyListeners();
    } catch (e) {
      debugPrint('DuelWatcher: could not check duels ($e)');
    } finally {
      _checking = false;
    }
  }

  void _save() => _prefs.setStringList(_seenKey, _seen.toList());
}
