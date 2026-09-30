import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'screens/dictionary_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/recognize_screen.dart';
import 'services/crash_report.dart';
import 'services/app_settings.dart';
import 'services/user_data.dart';
import 'theme/app_theme.dart';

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
          home: const HomeShell(),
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

  @override
  void initState() {
    super.initState();
    _checkCrash();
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
