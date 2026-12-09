import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/shop_item.dart';
import '../models/bimo_sticker.dart';
import '../models/sign.dart';
import '../services/account.dart';
import '../services/achievements.dart';
import '../services/app_settings.dart';
import '../services/reminders.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/bimo_sticker_art.dart';
import '../widgets/streak_card.dart';
import '../widgets/user_avatar.dart';
import 'achievements_screen.dart';
import 'classes_screen.dart';
import 'admin/admin_screen.dart';
import 'favorites_screen.dart';
import 'friends_screen.dart';
import 'history_screen.dart';
import 'learning_path_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'shop_screen.dart';
import 'sticker_board_screen.dart';

/// Profile (guest or logged-in learner) and settings.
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
        listenable: Listenable.merge([settings, data, Account.instance]),
        builder: (context, _) => ListView(
          children: [
            // Not const: it shows the account name, so it must rebuild on login.
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: _ProfileHeader()),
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
                      _Stat(value: '${data.totalXp}', label: 'XP', color: const Color(0xFF8B5CF6)),
                    ],
                  ),
                );
              },
            ),
            const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: _BadgesCard()),
            const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: _StickerCard()),
            const SizedBox(height: 8),
            ListTile(
              leading: const Text('🛍️', style: TextStyle(fontSize: 22)),
              title: const Text('Bimo\'s Shop'),
              subtitle: Text('🪙 ${data.coins} coins · outfits, stickers and more'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen())),
            ),
            ListTile(
              leading: const Text('👥', style: TextStyle(fontSize: 22)),
              title: const Text('Friends'),
              subtitle: const Text('Add friends, see their streaks, challenge them'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendsScreen())),
            ),
            ListTile(
              leading: const Text('🏫', style: TextStyle(fontSize: 22)),
              title: const Text('Classes'),
              subtitle: const Text('Join your class, or create one as a teacher'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClassesScreen())),
            ),
            if (Account.instance.signedIn) ...[
              ListTile(
                leading: const Icon(Icons.phone_outlined),
                title: const Text('Phone number'),
                subtitle: Text(Account.instance.phoneNumber ?? 'Add a phone number to your account'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editPhoneNumber(context),
              ),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Name'),
                subtitle: Text(Account.instance.name),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editName(context),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Log out'),
                subtitle: Text(Account.instance.email ?? ''),
                onTap: () => _confirmLogout(context),
              ),
            ] else
              ListTile(
                leading: const Icon(Icons.login),
                title: const Text('Log in or create account'),
                subtitle: const Text('Keep your progress if you change phones'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
              ),
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Learning path'),
              subtitle: const Text('Step by step, with checkpoints'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LearningPathScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: const Text('How to use the app'),
              subtitle: const Text('Camera tips and the placement quiz'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OnboardingScreen())),
            ),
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
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Daily goal'),
              subtitle: Text(
                settings.dailyGoal == 0
                    ? 'Off'
                    : '${AppSettings.dailyGoals[settings.dailyGoal] ?? 'Custom'} · ${settings.dailyGoal} XP a day',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showDailyGoalPicker(context),
            ),
            if (Reminders.supported) ...[
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Practice reminder'),
                subtitle: const Text('A daily nudge if you haven\'t practised yet'),
                value: settings.reminders,
                onChanged: (v) => _setReminders(context, v),
              ),
              if (settings.reminders)
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Reminder time'),
                  trailing: Text(settings.reminderTime.format(context), style: theme.textTheme.titleMedium),
                  onTap: () => _pickReminderTime(context),
                ),
            ],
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
              secondary: const Icon(Icons.music_note_outlined),
              title: const Text('Background music'),
              subtitle: const Text('Plays your selected shop song across the app'),
              value: settings.music,
              onChanged: (v) => settings.music = v,
            ),
            if (settings.music)
              ListTile(
                leading: const Icon(Icons.volume_down_outlined),
                title: Slider(
                  value: settings.musicVolume,
                  divisions: 10,
                  label: '${(settings.musicVolume * 100).round()}%',
                  onChanged: (v) => settings.musicVolume = v,
                ),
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
            if (Account.instance.signedIn)
              ListTile(
                leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                title: Text('Delete account', style: TextStyle(color: theme.colorScheme.error)),
                subtitle: const Text('Removes your account, progress, duels and picture'),
                onTap: () => _confirmDelete(context),
              ),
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

/// Turns reminders on (after asking to notify) or off.
Future<void> _setReminders(BuildContext context, bool on) async {
  if (on && !await Reminders.instance.requestPermission()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notifications are off for BIM Sign. Turn them on in your phone\'s settings.')),
      );
    }
    return;
  }
  AppSettings.instance.reminders = on;
}

Future<void> _pickReminderTime(BuildContext context) async {
  final settings = AppSettings.instance;
  final t = await showTimePicker(context: context, initialTime: settings.reminderTime, helpText: 'Remind me at');
  if (t != null) settings.reminderMinutes = t.hour * 60 + t.minute;
}

Future<void> _confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text('Your progress stays saved in your account. This phone will start fresh as a guest.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Log out')),
      ],
    ),
  );
  if (ok == true) await Account.instance.signOut();
}

Future<void> _editName(BuildContext context) async {
  final controller = TextEditingController(text: Account.instance.name);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Your name'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(helperText: 'Shown on the leaderboard and in duels'),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(context).pop(controller.text), child: const Text('Save')),
      ],
    ),
  );
  controller.dispose();
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty || trimmed == Account.instance.name || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Account.instance.setName(trimmed);
    messenger.showSnackBar(SnackBar(content: Text('Hi, $trimmed!')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not save your name. Check your internet connection.')));
  }
}

Future<void> _editPhoneNumber(BuildContext context) async {
  final account = Account.instance;
  final controller = TextEditingController(text: account.phoneNumber ?? '');
  final formKey = GlobalKey<FormState>();
  final phone = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Phone number'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.phone,
              maxLength: 24,
              decoration: const InputDecoration(labelText: 'Phone number', hintText: '+60 12 345 6789'),
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                if ((value ?? '').trim().isNotEmpty && (digits.length < 7 || digits.length > 15)) {
                  return 'Enter 7–15 digits, including your country code.';
                }
                return null;
              },
              onFieldSubmitted: (_) {
                if (formKey.currentState!.validate()) Navigator.of(context).pop(controller.text.trim());
              },
            ),
            const Text('Saved privately to your account. This number is not verified or shown to other learners.'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        if (account.phoneNumber != null)
          TextButton(onPressed: () => Navigator.of(context).pop(''), child: const Text('Remove')),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.of(context).pop(controller.text.trim());
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (phone == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await account.setPhoneNumber(phone.isEmpty ? null : phone);
    messenger.showSnackBar(SnackBar(content: Text(phone.isEmpty ? 'Phone number removed.' : 'Phone number saved.')));
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('Could not save phone number: $error')));
  }
}

/// Asks the user to type DELETE before deleting the account for good.
Future<void> _confirmDelete(BuildContext context) async {
  final typed = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error, size: 36),
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This deletes your account for good: your progress, XP, badges, leaderboard place, '
              'duels and profile picture. It can\'t be undone.',
            ),
            const SizedBox(height: 12),
            const Text('Type DELETE to confirm:'),
            TextField(
              controller: typed,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: typed.text.trim().toUpperCase() == 'DELETE' ? () => Navigator.of(context).pop(true) : null,
            child: const Text('Delete'),
          ),
        ],
      ),
    ),
  );
  typed.dispose();
  if (ok != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    await Account.instance.deleteAccount();
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Your account was deleted. Thanks for learning with BIM Sign!')));
  } catch (e) {
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          e is PostgrestException && e.code == 'PGRST202'
              ? 'Deleting accounts isn\'t set up yet (supabase/015_delete_account.sql).'
              : 'Could not delete your account. Check your internet connection and try again.',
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
            if (Account.instance.signedIn) const _ProfilePhoto() else const BrandMark(size: 48),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi, ${Account.instance.name}', style: theme.textTheme.headlineSmall),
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
                    Account.instance.signedIn
                        ? 'Your progress is saved to your account'
                        : 'Your progress is saved on this phone only',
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

/// The user's profile picture with a camera badge; tap to change it.
class _ProfilePhoto extends StatefulWidget {
  const _ProfilePhoto();

  @override
  State<_ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<_ProfilePhoto> {
  bool _busy = false;

  Future<void> _change() async {
    final account = Account.instance;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(context).pop('camera'),
            ),
            if (account.avatarUrl != null)
              ListTile(
                leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                title: Text('Remove photo', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () => Navigator.of(context).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (choice == 'remove') {
        setState(() => _busy = true);
        await account.removeAvatar();
      } else {
        final photo = await ImagePicker().pickImage(
          source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          preferredCameraDevice: CameraDevice.front,
          // Small and square-ish: plenty for a profile picture, quick to upload.
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 80,
        );
        if (photo == null) return;
        setState(() => _busy = true);
        await account.setAvatar(photo);
        messenger.showSnackBar(const SnackBar(content: Text('Profile picture updated')));
      }
    } on StorageException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not upload the picture: ${e.message}')));
    } on AuthException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save the picture: ${e.message}')));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            choice == 'camera'
                ? 'Could not open the camera. Allow camera access for BIM Sign in the phone settings.'
                : 'Could not change the picture. Check your internet connection.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = Account.instance;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: 'Change profile picture',
      child: GestureDetector(
        onTap: _busy ? null : _change,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ListenableBuilder(
              listenable: account,
              builder: (context, _) => UserAvatar(
                name: account.name,
                url: account.avatarUrl,
                frame: UserData.instance.worn(ShopKind.frame)?.id,
                size: 64,
              ),
            ),
            if (_busy)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black38),
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  ),
                ),
              ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.colorScheme.surface, width: 2),
                ),
                child: Icon(Icons.photo_camera, size: 13, color: theme.colorScheme.onPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickerCard extends StatelessWidget {
  const _StickerCard();

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    final collected = BimoSticker.all.where((s) => data.owns(ShopItem.byId(s.id)!)).length;
    final slots = data.placedStickers;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StickerBoardScreen())),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('🃏 Bimo Stickers', style: Theme.of(context).textTheme.titleMedium),
                    Text('$collected of ${BimoSticker.all.length} collected', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              for (final id in slots)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: _ProfileStickerSlot(id),
                ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileStickerSlot extends StatelessWidget {
  const _ProfileStickerSlot(this.id);
  final String? id;

  @override
  Widget build(BuildContext context) {
    final sticker = BimoSticker.byId(id);
    if (sticker != null) return BimoStickerArt(sticker, size: 42);
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.add, size: 17),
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
