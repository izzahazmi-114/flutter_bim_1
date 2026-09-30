import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../models/sign.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../widgets/sign_card.dart';
import 'recognize_screen.dart';
import '../widgets/sign_image.dart';

class SignDetailScreen extends StatelessWidget {
  const SignDetailScreen({super.key, required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(sign.label), actions: [FavoriteButton(sign: sign)]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            child: Hero(tag: 'sign-${sign.key}', child: SignImage(sign)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(sign.label, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
              ),
              ListenableBuilder(
                listenable: UserData.instance,
                builder: (context, _) => UserData.instance.isLearned(sign)
                    ? const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Chip(avatar: Icon(Icons.check_circle, color: Colors.green), label: Text('Learned')),
                      )
                    : const SizedBox.shrink(),
              ),
              Chip(label: Text(sign.mode.title)),
            ],
          ),
          const SizedBox(height: 8),
          _Row(label: 'Malay', value: sign.malay),
          _Row(label: 'English', value: sign.english),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Listen'),
                  onPressed: () => Speech.instance.speak(sign.spoken),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.back_hand_outlined),
                  label: const Text('Practise'),
                  // The camera model can't detect signs added after training.
                  onPressed: !sign.recognizable
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => RecognizeScreen(target: sign)),
                          ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Image: Malaysian Sign Language (MSL) Image Dataset, Kaggle (CC BY-SA 4.0).',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 80, child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor))),
          Expanded(child: Text(value, style: theme.textTheme.titleMedium)),
        ],
      ),
    );
  }
}
