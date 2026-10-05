import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/achievements.dart';
import '../services/app_settings.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'achievements_screen.dart';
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
            const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 8), child: _ProfileHeader()),
            FutureBuilder<List<Sign>>(
              future: SignRepository.instance.all(),
              builder: (context, snap) {
                final all = snap.data ?? const <Sign>[];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    spacing: 8,
                    children: [
                      _Stat(value: '${data.learnedCount(all)}/${all.length}', label: 'Learned', color: BimColors.teal),
                      _Stat(value: '${data.favorites.length}', label: 'Favorites', color: const Color(0xFFCA8A04)),
                      _Stat(value: '${data.history.length}', label: 'Recognised', color: theme.colorScheme.primary),
                    ],
                  ),
                );
              },
            ),
            const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: _BadgesCard()),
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
              secondary: const Icon(Icons.volume_up_outlined),
              title: const Text('Sound effects'),
              value: settings.soundEffects,
              onChanged: (v) => settings.soundEffects = v,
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
              applicationIcon: BrandMark(size: 48),
              aboutBoxChildren: [
                Text('Malaysian Sign Language (BIM/MSL) recognition and learning app.\n\n'
                    'Sign images and training data: "Malaysian Sign Language (MSL) Image Dataset" '
                    'by Pradeep Isawasan / Atikah Zolkefly, Kaggle, licensed CC BY-SA 4.0.\n\n'
                    'Moving word signs: model trained on "BIM-SIGN Pose: Malaysian Sign Language '
                    'Skeletal Pose Dataset" by Nurul Japar and Muhammad Tasnimsyamim Abdul Raki, '
                    'Zenodo (2026), doi.org/10.5281/zenodo.21631884, licensed CC BY-NC 4.0 '
                    '(non-commercial use).\n\n'
                    'Hand tracking: Google MediaPipe.\n\n'
                    '$bimTagline'),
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
  const _Stat({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color)),
              Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Brand mark, guest name and the app tagline on a bordered card.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(AppTheme.radius),
        ),
        child: Row(
          children: [
            const BrandMark(size: 48),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi, Guest', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 2),
                  Text(
                    bimTagline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ListenableBuilder(
                    listenable: UserData.instance,
                    builder: (context, _) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF97316).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '🔥 ${UserData.instance.streak}-day streak · best ${UserData.instance.bestStreak}',
                        style: const TextStyle(color: Color(0xFFF97316), fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your progress is saved on this phone',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge count and the latest unlocked medals; opens [AchievementsScreen].
class _BadgesCard extends StatelessWidget {
  const _BadgesCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = Achievements.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final unlocked = service.all.where((a) => service.levelOf(a) > 0).toList();
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AchievementsScreen())),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🏅 Badges', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          '${unlocked.length} of ${service.all.length} unlocked',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  for (final a in unlocked.take(4))
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: AchievementMedal(a, level: service.levelOf(a), size: 34),
                    ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
