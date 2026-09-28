import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/dictionary_screen.dart';
import 'screens/recognize_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const BimApp());
}

class BimApp extends StatelessWidget {
  const BimApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1E4FA0);
    return MaterialApp(
      title: 'BIM Sign',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: const HomeShell(),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Not an IndexedStack on purpose: leaving the Recognize tab disposes the
      // camera so it doesn't keep running in the background.
      body: switch (_tab) {
        0 => const RecognizeScreen(),
        _ => const DictionaryScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.back_hand_outlined), selectedIcon: Icon(Icons.back_hand), label: 'Recognize'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Dictionary'),
        ],
      ),
    );
  }
}
