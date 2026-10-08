import 'package:flutter/foundation.dart';

/// What a shop item is for. Outfits, frames and colours are kept once bought
/// and one of each can be worn; streak freezes are used up.
enum ShopKind {
  outfit('Bimo outfits', '🎩'),
  frame('Avatar frames', '🖼️'),
  theme('App colours', '🎨'),
  dance('Dances', '💃'),
  freeze('Boosts', '❄️');

  const ShopKind(this.title, this.emoji);

  final String title;
  final String emoji;
}

/// Where on Bimo an outfit goes. One item per slot is worn, so they mix
/// and match; a costume replaces the head, face, palm and wrist items.
enum OutfitSlot {
  head('Hats & Headwear', '🎩'),
  face('Face', '👓'),
  palm('Palm Accessories', '🎀'),
  wrist('Wrist Accessories', '⌚'),
  shoes('Shoes', '👟'),
  effect('Effects', '✨'),
  costume('Full Costumes', '🦸');

  const OutfitSlot(this.title, this.emoji);

  final String title;
  final String emoji;

  /// Hidden while a costume is worn.
  bool get underCostume => this == head || this == face || this == palm || this == wrist;
}

/// Something to buy in the shop with coins (1 coin per XP earned).
@immutable
class ShopItem {
  const ShopItem(this.id, this.kind, this.name, this.emoji, this.price, this.description, {this.slot});

  final String id;
  final ShopKind kind;
  final String name;
  final String emoji;
  final int price;
  final String description;

  /// Outfits only: where on Bimo it goes.
  final OutfitSlot? slot;

  static const streakFreeze = ShopItem(
    'freeze',
    ShopKind.freeze,
    'Streak freeze',
    '❄️',
    60,
    'Covers a day you miss, so your streak keeps going',
  );

  static const all = [
    // Bimo outfits (drawn in Mascot), by slot.
    ShopItem('cap', ShopKind.outfit, 'Cap', '🧢', 190, 'Sporty and cool', slot: OutfitSlot.head),
    ShopItem('beanie', ShopKind.outfit, 'Beanie', '🧶', 160, 'A warm knitted hat', slot: OutfitSlot.head),
    ShopItem('partyhat', ShopKind.outfit, 'Party hat', '🥳', 200, 'Every sign is a celebration', slot: OutfitSlot.head),
    ShopItem('hardhat', ShopKind.outfit, 'Hard hat', '👷', 220, 'Building new signs every day', slot: OutfitSlot.head),
    ShopItem(
      'flowers',
      ShopKind.outfit,
      'Flower crown',
      '🌼',
      240,
      'A flower on every fingertip',
      slot: OutfitSlot.head,
    ),
    ShopItem(
      'headphones',
      ShopKind.outfit,
      'Headphones',
      '🎧',
      250,
      'Grooving to the theme song',
      slot: OutfitSlot.head,
    ),
    ShopItem('songkok', ShopKind.outfit, 'Songkok', '🇲🇾', 280, 'Smart for Hari Raya', slot: OutfitSlot.head),
    ShopItem(
      'bungaraya',
      ShopKind.outfit,
      'Bunga raya',
      '🌺',
      300,
      'Malaysia\'s national flower',
      slot: OutfitSlot.head,
    ),
    ShopItem('pirate', ShopKind.outfit, 'Pirate', '🏴‍☠️', 330, 'Hat and eyepatch, arr!', slot: OutfitSlot.head),
    ShopItem('gradcap', ShopKind.outfit, 'Graduation cap', '🎓', 350, 'Graduated in BIM', slot: OutfitSlot.head),
    ShopItem('tophat', ShopKind.outfit, 'Top hat', '🎩', 400, 'A magician of signs', slot: OutfitSlot.head),
    ShopItem('wizard', ShopKind.outfit, 'Wizard hat', '🧙', 420, 'Signs are a kind of magic', slot: OutfitSlot.head),
    ShopItem('crown', ShopKind.outfit, 'Crown', '👑', 500, 'For the king of signs', slot: OutfitSlot.head),
    ShopItem(
      'froghat',
      ShopKind.outfit,
      'Froggy bucket hat',
      '🐸',
      230,
      'A little pond pal on your head',
      slot: OutfitSlot.head,
    ),
    ShopItem(
      'dragonhorns',
      ShopKind.outfit,
      'Dragon horns',
      '🐲',
      320,
      'Golden horns with tiny emerald scales',
      slot: OutfitSlot.head,
    ),
    ShopItem('glasses', ShopKind.outfit, 'Round glasses', '🤓', 130, 'For the clever ones', slot: OutfitSlot.face),
    ShopItem('sunglasses', ShopKind.outfit, 'Sunglasses', '😎', 150, 'Too cool for school', slot: OutfitSlot.face),
    ShopItem('mask', ShopKind.outfit, 'Hero mask', '🦹', 170, 'A secret superhero identity', slot: OutfitSlot.face),
    ShopItem(
      'starglasses',
      ShopKind.outfit,
      'Pop star shades',
      '🤩',
      210,
      'Pink star frames for the dance floor',
      slot: OutfitSlot.face,
    ),
    ShopItem('pin', ShopKind.outfit, 'I ❤ BIM badge', '📛', 110, 'Show your love for BIM', slot: OutfitSlot.palm),
    ShopItem('bowtie', ShopKind.outfit, 'Bow tie', '🎀', 120, 'Smart for every lesson', slot: OutfitSlot.palm),
    ShopItem('scarf', ShopKind.outfit, 'Scarf', '🧣', 180, 'Cosy in the air-con', slot: OutfitSlot.palm),
    ShopItem('medal', ShopKind.outfit, 'Gold medal', '🥇', 220, 'Champion signer', slot: OutfitSlot.palm),
    ShopItem('sash', ShopKind.outfit, 'Batik sash', '🎗️', 260, 'A batik wrap across the palm', slot: OutfitSlot.palm),
    ShopItem(
      'satchel',
      ShopKind.outfit,
      'Adventure satchel',
      '🎒',
      240,
      'A tiny bag with a mountain badge',
      slot: OutfitSlot.palm,
    ),
    ShopItem('wristband', ShopKind.outfit, 'Wristband', '🏃', 120, 'Ready for a workout', slot: OutfitSlot.wrist),
    ShopItem('bracelet', ShopKind.outfit, 'Beaded bracelet', '📿', 140, 'Colourful beads', slot: OutfitSlot.wrist),
    ShopItem('watch', ShopKind.outfit, 'Watch', '⌚', 160, 'Never late for practice', slot: OutfitSlot.wrist),
    ShopItem('ring', ShopKind.outfit, 'Diamond ring', '💍', 260, 'Sparkles on the ring finger', slot: OutfitSlot.wrist),
    ShopItem('bangle', ShopKind.outfit, 'Gold bangle', '✨', 280, 'Shiny and golden', slot: OutfitSlot.wrist),
    ShopItem(
      'cometcuff',
      ShopKind.outfit,
      'Comet cuff',
      '☄️',
      290,
      'A silver cuff with a shooting star',
      slot: OutfitSlot.wrist,
    ),
    ShopItem('selipar', ShopKind.outfit, 'Selipar', '🩴', 100, 'Easy-going flip-flops', slot: OutfitSlot.shoes),
    ShopItem('sneakers', ShopKind.outfit, 'Sneakers', '👟', 150, 'Red and fast', slot: OutfitSlot.shoes),
    ShopItem('boots', ShopKind.outfit, 'Boots', '🥾', 200, 'Ready for an adventure', slot: OutfitSlot.shoes),
    ShopItem('skates', ShopKind.outfit, 'Roller skates', '🛼', 300, 'Signing on wheels', slot: OutfitSlot.shoes),
    ShopItem('goldshoes', ShopKind.outfit, 'Golden shoes', '🏆', 450, 'For a champion', slot: OutfitSlot.shoes),
    ShopItem(
      'moonboots',
      ShopKind.outfit,
      'Moon boots',
      '🚀',
      330,
      'Silver boots with bright cosmic soles',
      slot: OutfitSlot.shoes,
    ),
    ShopItem('glow', ShopKind.outfit, 'Golden glow', '🌟', 250, 'A warm shine all around', slot: OutfitSlot.effect),
    ShopItem('bubbles', ShopKind.outfit, 'Bubbles', '🫧', 280, 'Bubbles floating up', slot: OutfitSlot.effect),
    ShopItem('sparkles', ShopKind.outfit, 'Sparkles', '✨', 300, 'Twinkling all around', slot: OutfitSlot.effect),
    ShopItem('stars', ShopKind.outfit, 'Orbiting stars', '💫', 400, 'Stars circling overhead', slot: OutfitSlot.effect),
    ShopItem(
      'fireflies',
      ShopKind.outfit,
      'Firefly friends',
      '✨',
      360,
      'Little glowing friends drift around Bimo',
      slot: OutfitSlot.effect,
    ),
    ShopItem('chefhat', ShopKind.outfit, 'Chef', '👨‍🍳', 400, 'Chef hat and neckerchief', slot: OutfitSlot.costume),
    ShopItem(
      'sherlock',
      ShopKind.outfit,
      'Detective',
      '🕵️',
      420,
      'Deerstalker and magnifying glass',
      slot: OutfitSlot.costume,
    ),
    ShopItem('astronaut', ShopKind.outfit, 'Astronaut', '👨‍🚀', 480, 'Signing in space', slot: OutfitSlot.costume),
    ShopItem(
      'cape',
      ShopKind.outfit,
      'Superhero',
      '🦸',
      550,
      'Cape and mask: super signing powers',
      slot: OutfitSlot.costume,
    ),
    ShopItem(
      'dragon',
      ShopKind.outfit,
      'Pocket dragon',
      '🐉',
      600,
      'Golden horns, fluttering wings and a swishy tail',
      slot: OutfitSlot.costume,
    ),
    // Avatar frames (drawn in UserAvatar), seen by friends and on the leaderboard.
    ShopItem('gold', ShopKind.frame, 'Gold', '🟡', 100, 'A shiny gold ring'),
    ShopItem('mint', ShopKind.frame, 'Mint', '🍃', 120, 'Fresh and green'),
    ShopItem('ocean', ShopKind.frame, 'Ocean', '🌊', 150, 'Cool blue waves'),
    ShopItem('sunset', ShopKind.frame, 'Sunset', '🌅', 150, 'Warm orange and pink'),
    ShopItem('bubblegum', ShopKind.frame, 'Bubblegum', '🍬', 150, 'Sweet pink and purple'),
    ShopItem('neon', ShopKind.frame, 'Neon', '⚡', 180, 'Glows in cyan and pink'),
    ShopItem('sakura', ShopKind.frame, 'Sakura', '🌸', 200, 'Soft pink blossom'),
    ShopItem('heart', ShopKind.frame, 'Heart', '❤️', 220, 'Full of love for BIM'),
    ShopItem('hibiscus', ShopKind.frame, 'Bunga raya', '🌺', 250, 'A red ring with a flower'),
    ShopItem('ice', ShopKind.frame, 'Ice', '❄️', 250, 'Frosty with a snowflake'),
    ShopItem('batik', ShopKind.frame, 'Batik', '🇲🇾', 280, 'Earthy batik colours'),
    ShopItem('rainbow', ShopKind.frame, 'Rainbow', '🌈', 300, 'Every colour at once'),
    ShopItem('fire', ShopKind.frame, 'Fire', '🔥', 300, 'Your streak is on fire'),
    ShopItem('merdeka', ShopKind.frame, 'Merdeka', '🇲🇾', 350, 'Jalur Gemilang stripes, moon and star'),
    ShopItem('starry', ShopKind.frame, 'Starry night', '⭐', 400, 'Purple sky and a star'),
    ShopItem('f1', ShopKind.frame, 'F1', '🏎️', 420, 'A race track with an F1 car'),
    ShopItem('galaxy', ShopKind.frame, 'Galaxy', '🌌', 450, 'Stars and swirling space'),
    ShopItem('royal', ShopKind.frame, 'Royal', '👑', 550, 'Purple with a gold edge and a crown'),
    ShopItem('diamond', ShopKind.frame, 'Diamond', '💎', 600, 'The rarest frame of all'),
    ShopItem('candy', ShopKind.frame, 'Candy sprinkles', '🍩', 230, 'Strawberry icing with rainbow sprinkles'),
    ShopItem('jungle', ShopKind.frame, 'Jungle explorer', '🌿', 280, 'A wreath of lush tropical leaves'),
    ShopItem('koi', ShopKind.frame, 'Koi pond', '🐟', 320, 'Two little koi swimming around your picture'),
    ShopItem('arcade', ShopKind.frame, 'Arcade hero', '👾', 360, 'Pixel blocks and a tiny arcade alien'),
    ShopItem('orbit', ShopKind.frame, 'Cosmic orbit', '🪐', 460, 'Tiny stars and a ringed planet'),
    ShopItem('dragonscale', ShopKind.frame, 'Dragon treasure', '🐲', 580, 'Emerald scales with a golden gem'),
    // App colours (buttons, switches and highlights).
    ShopItem('blue', ShopKind.theme, 'Ocean', '🌊', 200, 'Blue buttons and highlights'),
    ShopItem('rose', ShopKind.theme, 'Rose', '🌹', 200, 'Rose pink buttons and highlights'),
    ShopItem('green', ShopKind.theme, 'Forest', '🌳', 200, 'Green buttons and highlights'),
    ShopItem('orange', ShopKind.theme, 'Sunset', '🌅', 200, 'Orange buttons and highlights'),
    ShopItem('violet', ShopKind.theme, 'Grape', '🍇', 200, 'Purple buttons and highlights'),
    // Dances: Bimo does the one in use when tapped.
    ShopItem('hop', ShopKind.dance, 'Happy hop', '🐰', 120, 'Bouncing for joy'),
    ShopItem('shimmy', ShopKind.dance, 'Shimmy', '🕺', 160, 'A quick wiggle'),
    ShopItem('robot', ShopKind.dance, 'Robot', '🤖', 200, 'Beep boop, step by step'),
    ShopItem('joget', ShopKind.dance, 'Joget', '🇲🇾', 250, 'A gentle Malay dance sway'),
    ShopItem('moonwalk', ShopKind.dance, 'Moonwalk', '🌙', 320, 'Smooth slide backwards'),
    ShopItem('twirl', ShopKind.dance, 'Twirl', '🌀', 400, 'A full spin on the spot'),
    streakFreeze,
  ];

  static ShopItem? byId(String? id) => all.where((i) => i.id == id).firstOrNull;
}

/// What the player wears right now, for widgets drawn all over the app
/// (Bimo's outfits, the app colour). Kept up to date by UserData. The
/// outfits are only those showing (a costume hides some slots).
final wornOutfits = ValueNotifier<List<String>>(const []);
final wornTheme = ValueNotifier<String?>(null);

/// The dance Bimo does when tapped (null = the original wave).
final wornDance = ValueNotifier<String?>(null);
