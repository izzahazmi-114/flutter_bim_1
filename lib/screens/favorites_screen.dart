import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/sign_card.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: FutureBuilder<List<Sign>>(
        future: SignRepository.instance.all(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListenableBuilder(
            listenable: UserData.instance,
            builder: (context, _) {
              final favs = snap.data!.where(UserData.instance.isFavorite).toList();
              if (favs.isEmpty) {
                final color = Theme.of(context).hintColor;
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_border, size: 48, color: color),
                        const SizedBox(height: 8),
                        Text(
                          'Tap ☆ on any sign to save it here.',
                          style: TextStyle(color: color),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }
              return SignGrid(signs: favs, padding: const EdgeInsets.all(12));
            },
          );
        },
      ),
    );
  }
}
