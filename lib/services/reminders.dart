import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
// latest_all, not latest: the smaller sets leave out alias zones such as
// Asia/Kuala_Lumpur, which is what Malaysian phones report.
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app_settings.dart';
import 'sign_repository.dart';
import 'user_data.dart';

/// Daily practice reminder at [AppSettings.reminderTime].
///
/// Instead of one repeating notification, the next [_days] days are scheduled
/// one by one, so today's can be skipped once the user has practised, and the
/// text can mention the streak and reviews due. Rescheduled when the app
/// starts or comes back, when the settings change, and after the first
/// activity of the day. If the app isn't opened for a week they stop, rather
/// than nagging forever.
class Reminders {
  Reminders._();

  static final Reminders instance = Reminders._();

  static const _days = 7;
  static const _firstId = 100;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Reschedules run one after another, so an older one can't finish last.
  Future<void> _queue = Future.value();

  // What the schedule was last made for, to skip needless reschedules.
  (bool, int)? _settingsSeen;
  bool? _activeSeen;

  /// Only phones can schedule reminders.
  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!supported) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Asked for when reminders are switched on, not at app start.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Reminders: could not start ($e)');
      return;
    }
    AppSettings.instance.addListener(_onSettings);
    UserData.instance.addListener(_onUserData);
    // Registers itself with the app; lives as long as the app.
    AppLifecycleListener(onResume: reschedule);
    await reschedule();
  }

  /// Asks for permission to notify. Returns false if the user said no.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final granted = switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        await _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission(),
      _ =>
        await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
          alert: true,
          sound: true,
        ),
    };
    return granted ?? false;
  }

  void _onSettings() {
    final s = AppSettings.instance;
    if (_settingsSeen != (s.reminders, s.reminderMinutes)) reschedule();
  }

  void _onUserData() {
    // First activity today: today's reminder isn't needed any more.
    if (_activeSeen != UserData.instance.activeToday) reschedule();
  }

  Future<void> reschedule() => _queue = _queue.then((_) => _reschedule());

  Future<void> _reschedule() async {
    if (!_ready) return;
    final settings = AppSettings.instance;
    final data = UserData.instance;
    _settingsSeen = (settings.reminders, settings.reminderMinutes);
    _activeSeen = data.activeToday;
    try {
      for (var i = 0; i < _days; i++) {
        await _plugin.cancel(id: _firstId + i);
      }
      if (!settings.reminders) return;

      final dueToday = data.dueForReview(await SignRepository.instance.all()).length;
      final now = tz.TZDateTime.now(tz.local);
      final time = settings.reminderTime;
      for (var i = 0; i < _days; i++) {
        final at = tz.TZDateTime(tz.local, now.year, now.month, now.day + i, time.hour, time.minute);
        if (i == 0 && (data.activeToday || !at.isAfter(now))) continue;
        final (title, body) = _message(i, streak: data.streak, activeToday: data.activeToday, dueToday: dueToday);
        await _plugin.zonedSchedule(
          id: _firstId + i,
          scheduledDate: at,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'reminders',
              'Practice reminders',
              channelDescription: 'A daily nudge to practise your signs',
            ),
            iOS: DarwinNotificationDetails(),
          ),
          // Inexact needs no special alarm permission; a few minutes late is fine.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Reminders: could not schedule ($e)');
    }
  }

  /// Text for the reminder [day] days from now. Only today's and tomorrow's
  /// can know the streak and reviews; later ones take turns with friendly nudges.
  static (String, String) _message(int day, {required int streak, required bool activeToday, required int dueToday}) {
    // The streak is still alive on this day if the user hasn't missed one yet.
    final streakAlive = streak > 0 && (day == 0 || (day == 1 && activeToday));
    if (streakAlive) {
      return ('Keep your $streak-day streak 🔥', 'A few minutes of signing keeps it going. Jom!');
    }
    if (day == 0 && dueToday > 0) {
      return ('$dueToday sign${dueToday == 1 ? '' : 's'} to review 🧠', 'Quick review so you don\'t forget them.');
    }
    const nudges = [
      ('Jom belajar BIM! 👋', 'Bimo is ready when you are.'),
      ('Bimo misses you 👋', 'Learn a new sign today?'),
      ('5 minutes today? ⏱️', 'A quick quiz or game keeps your signs fresh.'),
      ('Your daily goal is waiting ⭐', 'Earn some XP and climb the leaderboard.'),
    ];
    return nudges[day % nudges.length];
  }
}
