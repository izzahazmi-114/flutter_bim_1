import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../screens/sign_detail_screen.dart';
import '../services/user_data.dart';
import 'sign_image.dart';

/// Grid tile for a sign: image, label, meaning, and learned/favorite badges.
class SignCard extends StatelessWidget {
  const SignCard({super.key, required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SignDetailScreen(sign: sign))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(tag: 'sign-${sign.key}', child: SignImage(sign, fit: BoxFit.cover)),
                  ListenableBuilder(
                    listenable: data,
                    builder: (context, _) => Positioned(
                      top: 4,
                      right: 4,
                      child: Row(
                        children: [
                          if (data.isLearned(sign)) const _Badge(icon: Icons.check_circle, color: Colors.green),
                          if (data.isFavorite(sign)) const _Badge(icon: Icons.star, color: Colors.amber),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sign.label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  Text(sign.english, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 2),
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: 18),
    );
  }
}

/// Star toggle for app bars and result cards.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        final fav = data.isFavorite(sign);
        return IconButton(
          tooltip: fav ? 'Remove from favorites' : 'Add to favorites',
          icon: Icon(fav ? Icons.star : Icons.star_border, color: fav ? Colors.amber : null),
          onPressed: () => data.toggleFavorite(sign),
        );
      },
    );
  }
}

/// Grid of [SignCard]s used by the dictionary, favorites and lessons.
class SignGrid extends StatelessWidget {
  const SignGrid({super.key, required this.signs, this.padding = const EdgeInsets.fromLTRB(12, 0, 12, 12)});

  final List<Sign> signs;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        childAspectRatio: 0.8,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: signs.length,
      itemBuilder: (context, i) => SignCard(sign: signs[i]),
    );
  }
}
