import 'package:flutter/foundation.dart';

/// What a shop item is for. Outfits, frames and colours are kept once bought
/// and one of each can be worn; streak freezes are used up.
enum ShopKind {
  outfit('Bimo outfits', '🎩'),
  frame('Avatar frames', '🖼️'),
  theme('App colours', '🎨'),
  freeze('Boosts', '❄️');

  const ShopKind(this.title, this.emoji);

  final String title;
  final String emoji;
}

/// Something to buy in the shop with coins (1 coin per XP earned).
@immutable
class ShopItem {
  const ShopItem(this.id, this.kind, this.name, this.emoji, this.price, this.description);

  final String id;
  final ShopKind kind;
  final String name;
  final String emoji;
  final int price;
  final String description;

  static const streakFreeze = ShopItem(
    'freeze',
    ShopKind.freeze,
    'Streak freeze',
    '❄️',
    60,
    'Covers a day you miss, so your streak keeps going',
  );

  static const all = [
    // Bimo outfits (drawn in Mascot).
    ShopItem('bowtie', ShopKind.outfit, 'Bow tie', '🎀', 120, 'Smart for every lesson'),
    ShopItem('sunglasses', ShopKind.outfit, 'Sunglasses', '😎', 150, 'Too cool for school'),
    ShopItem('partyhat', ShopKind.outfit, 'Party hat', '🥳', 200, 'Every sign is a celebration'),
    ShopItem('headphones', ShopKind.outfit, 'Headphones', '🎧', 250, 'Grooving to the theme song'),
    ShopItem('bungaraya', ShopKind.outfit, 'Bunga raya', '🌺', 300, 'Malaysia\'s national flower'),
    ShopItem('crown', ShopKind.outfit, 'Crown', '👑', 500, 'For the king of signs'),
    // Avatar frames (drawn in UserAvatar), seen by friends and on the leaderboard.
    ShopItem('gold', ShopKind.frame, 'Gold', '🟡', 100, 'A shiny gold ring'),
    ShopItem('ocean', ShopKind.frame, 'Ocean', '🌊', 150, 'Cool blue waves'),
    ShopItem('sunset', ShopKind.frame, 'Sunset', '🌅', 150, 'Warm orange and pink'),
    ShopItem('hibiscus', ShopKind.frame, 'Bunga raya', '🌺', 250, 'A red ring with a flower'),
    ShopItem('rainbow', ShopKind.frame, 'Rainbow', '🌈', 300, 'Every colour at once'),
    ShopItem('starry', ShopKind.frame, 'Starry night', '⭐', 400, 'Purple sky and a star'),
    // App colours (buttons, switches and highlights).
    ShopItem('blue', ShopKind.theme, 'Ocean', '🌊', 200, 'Blue buttons and highlights'),
    ShopItem('rose', ShopKind.theme, 'Rose', '🌹', 200, 'Rose pink buttons and highlights'),
    ShopItem('green', ShopKind.theme, 'Forest', '🌳', 200, 'Green buttons and highlights'),
    ShopItem('orange', ShopKind.theme, 'Sunset', '🌅', 200, 'Orange buttons and highlights'),
    ShopItem('violet', ShopKind.theme, 'Grape', '🍇', 200, 'Purple buttons and highlights'),
    streakFreeze,
  ];

  static ShopItem? byId(String? id) => all.where((i) => i.id == id).firstOrNull;
}

/// What the player wears right now, for widgets drawn all over the app
/// (Bimo's outfit, the app colour). Kept up to date by UserData.
final wornOutfit = ValueNotifier<String?>(null);
final wornTheme = ValueNotifier<String?>(null);
