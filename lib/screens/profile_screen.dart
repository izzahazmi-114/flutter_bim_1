import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/app_settings.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import 'admin/admin_screen.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';

/// Profile (guest for now — login comes with Supabase in Phase C) and settings.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = AppSettings.instance;
    final data = UserData.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListenableBuilder(
        listenable: Listenable.merge([settings, data]),
        builder: (context, _) => ListView(
          children: [
            const ListTile(
              contentPadding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              leading: CircleAvatar(radius: 24, child: Icon(Icons.person)),
              title: Text('Guest'),
              subtitle: Text('Your progress is saved on this phone'),
            ),
            FutureBuilder<List<Sign>>(
              future: SignRepository.instance.all(),
              builder: (context, snap) {
                final all = snap.data ?? const <Sign>[];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      _Stat(value: '${data.learnedCount(all)}/${all.length}', label: 'Learned'),
                      _Stat(value: '${data.favorites.length}', label: 'Favorites'),
                      _Stat(value: '${data.history.length}', label: 'Recognised'),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('Favorites'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Recognition history'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Admin'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminScreen())),
            ),
            const Divider(),
            _Header('Settings', theme),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: const Text('Theme'),
              trailing: DropdownButton<ThemeMode>(
                value: settings.themeMode,
                underline: const SizedBox.shrink(),
                onChanged: (v) => settings.themeMode = v!,
                items: const [
                  DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                  DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                ],
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.camera_front_outlined),
              title: const Text('Start with front camera'),
              value: settings.frontCamera,
              onChanged: (v) => settings.frontCamera = v,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.history_toggle_off),
              title: const Text('Save recognition history'),
              value: settings.saveHistory,
              onChanged: (v) => settings.saveHistory = v,
            ),
            ListTile(
              leading: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Speech speed'),
              subtitle: Slider(
                value: settings.speechRate,
                min: 0.2,
                max: 0.8,
                divisions: 6,
                label: settings.speechRate.toStringAsFixed(1),
                onChanged: (v) => settings.speechRate = v,
                onChangeEnd: (_) => Speech.instance.speak('terima kasih'),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Recognition strictness'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Slider(
                    value: settings.minConfidence,
                    min: 0.5,
                    max: 0.95,
                    divisions: 9,
                    label: '${(settings.minConfidence * 100).round()}%',
                    onChanged: (v) => settings.minConfidence = v,
                  ),
                  const Text('Higher = fewer wrong results, but signs must be clearer.'),
                ],
              ),
            ),
            const Divider(),
            _Header('About', theme),
            const AboutListTile(
              icon: Icon(Icons.info_outline),
              applicationName: 'BIM Sign',
              applicationVersion: '1.0.0',
              aboutBoxChildren: [
                Text('Malaysian Sign Language (BIM/MSL) recognition and learning app.\n\n'
                    'Sign images and training data: "Malaysian Sign Language (MSL) Image Dataset" '
                    'by Pradeep Isawasan / Atikah Zolkefly, Kaggle, licensed CC BY-SA 4.0.\n\n'
                    'Hand tracking: Google MediaPipe.'),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text, this.theme);

  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(text, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
