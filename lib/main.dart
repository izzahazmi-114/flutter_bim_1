import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'screens/dictionary_screen.dart';
import 'screens/duel_result_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/recognize_screen.dart';
import 'screens/achievements_screen.dart';
import 'screens/splash_screen.dart';
import 'services/achievements.dart';
import 'services/crash_report.dart';
import 'services/duel_watcher.dart';
import 'services/progress_sync.dart';
import 'services/sfx.dart';
import 'services/app_settings.dart';
import 'services/user_data.dart';
import 'theme/app_theme.dart';
import 'widgets/duel_toast.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
  );
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
  await Achievements.instance.init(prefs);
  ProgressSync.instance.init(prefs);
  DuelWatcher.instance.init(prefs);
  runApp(const BimApp());
}

class BimApp extends StatelessWidget {
  const BimApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      // shadcn_ui on top of Material: screens can mix Shad* and Material widgets.
      builder: (context, _) => ShadApp.custom(
        themeMode: AppSettings.instance.themeMode,
        theme: ShadThemeData(
          brightness: Brightness.light,
          colorScheme: const ShadZincColorScheme.light(),
        ),
        darkTheme: ShadThemeData(
          brightness: Brightness.dark,
          colorScheme: const ShadZincColorScheme.dark(),
        ),
        appBuilder: (context) => MaterialApp(
          title: 'BIM Sign',
          debugShowCheckedModeBanner: false,
          themeMode: AppSettings.instance.themeMode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          builder: (context, child) => ShadAppBuilder(child: child!),
          home: const SplashScreen(next: HomeShell()),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _checkedCrash = false;

  bool _showingBadge = false;

  @override
  void initState() {
    super.initState();
    _checkCrash();
    Achievements.instance.addListener(_showUnlocks);
    DuelWatcher.instance.addListener(_showDuelResults);
  }

  @override
  void dispose() {
    Achievements.instance.removeListener(_showUnlocks);
    DuelWatcher.instance.removeListener(_showDuelResults);
    super.dispose();
  }

  /// Celebrates new badges one at a time, on top of whatever screen is open.
  Future<void> _showUnlocks() async {
    if (_showingBadge) return;
    _showingBadge = true;
    // Let the action that unlocked it finish first (e.g. a quiz replacing
    // its route with the results), so the dialog lands on the new screen.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    while (true) {
      final unlock = Achievements.instance.pending;
      if (unlock == null || !mounted) break;
      Achievements.instance.takePending();
      Sfx.play(Sound.badge);
      await showAchievementUnlocked(context, unlock.achievement, unlock.level);
    }
    _showingBadge = false;
  }

  bool _showingDuel = false;

  /// "Your friend finished the duel" banners, one at a time.
  Future<void> _showDuelResults() async {
    if (_showingDuel) return;
    _showingDuel = true;
    while (mounted) {
      final duel = DuelWatcher.instance.pending;
      if (duel == null) break;
      DuelWatcher.instance.take();
      Sfx.play(Sound.badge);
      await showDuelToast(
        context,
        duel,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: duel.id))),
      );
    }
    _showingDuel = false;
  }

  /// If the app crashed last time, show the report and open on the Dictionary
  /// (not the camera), so a camera crash can't hide its own report.
  Future<void> _checkCrash() async {
    var crashed = false;
    await CrashReport.showIfAny(context).then((shown) => crashed = shown);
    if (!mounted) return;
    setState(() {
      _checkedCrash = true;
      if (crashed) _tab = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Not an IndexedStack on purpose: leaving the Recognize tab disposes the
      // camera so it doesn't keep running in the background.
      body: !_checkedCrash
          ? const SizedBox.shrink()
          : switch (_tab) {
              0 => const RecognizeScreen(),
              1 => const DictionaryScreen(),
              2 => const LearnScreen(),
              _ => const ProfileScreen(),
            },
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          // Each section has its own colour: Recognize blue, Dictionary yellow, Learn teal.
          indicatorColor: switch (_tab) {
            0 => FeatureColors.of(context).recognizeSoft,
            1 => FeatureColors.of(context).dictionarySoft,
            2 => FeatureColors.of(context).learnSoft,
            _ => FeatureColors.of(context).profileSoft,
          },
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.back_hand_outlined),
              selectedIcon: Icon(Icons.back_hand_rounded),
              label: 'Recognize',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Dictionary',
            ),
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school_rounded),
              label: 'Learn',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
