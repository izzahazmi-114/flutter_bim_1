/// Animated decorations that surround Bimo. One effect is active at a time.
enum EffectGroup {
  classic('Classic effects'),
  cute('Cute & aesthetic'),
  funny('Funny & random'),
  magical('Magical & fantasy'),
  legendary('Rare & legendary');

  const EffectGroup(this.title);
  final String title;
}

enum EffectMotion { float, rise, fall, orbit, spin, dash, pulse }

enum EffectRarity {
  common('Common'), rare('Rare'), epic('Epic'), legendary('Legendary');

  const EffectRarity(this.label);
  final String label;
}

class BimoEffect {
  const BimoEffect(this.id, this.name, this.emoji, this.price, this.description, this.group, this.motion);

  final String id;
  final String name;
  final String emoji;
  final int price;
  final String description;
  final EffectGroup group;
  final EffectMotion motion;

  EffectRarity get rarity => price >= 1000
      ? EffectRarity.legendary
      : price >= 500 ? EffectRarity.epic : price >= 250 ? EffectRarity.rare : EffectRarity.common;

  static const all = <BimoEffect>[
    // Existing effects keep their IDs, so old purchases and selections migrate.
    BimoEffect('glow', 'Golden Glow', '🌟', 250, 'A warm glow breathing behind Bimo', EffectGroup.classic, EffectMotion.pulse),
    BimoEffect('sparkles', 'Sparkles', '✨', 300, 'Bright twinkles all around Bimo', EffectGroup.classic, EffectMotion.pulse),
    BimoEffect('stars', 'Orbiting Stars', '💫', 400, 'Golden stars circling overhead', EffectGroup.classic, EffectMotion.orbit),

    BimoEffect('effect_cloudy', 'Cloudy Day', '☁️', 150, 'Tiny fluffy clouds float around Bimo', EffectGroup.cute, EffectMotion.float),
    BimoEffect('effect_butterfly', 'Butterfly Garden', '🦋', 300, 'Colourful butterflies flutter nearby', EffectGroup.cute, EffectMotion.float),
    BimoEffect('effect_love', 'Love Bubble', '💕', 150, 'Pink hearts float upward', EffectGroup.cute, EffectMotion.rise),
    BimoEffect('effect_sakura', 'Sakura Bloom', '🌸', 180, 'Pink petals fall slowly', EffectGroup.cute, EffectMotion.fall),
    BimoEffect('effect_twinkle', 'Twinkle Stars', '⭐', 180, 'Little golden stars sparkle around Bimo', EffectGroup.cute, EffectMotion.pulse),
    BimoEffect('bubbles', 'Bubble Pop', '🫧', 180, 'Transparent bubbles float up and pop', EffectGroup.cute, EffectMotion.rise),
    BimoEffect('effect_rainbow', 'Rainbow Trail', '🌈', 200, 'Small rainbows appear and fade', EffectGroup.cute, EffectMotion.dash),
    BimoEffect('effect_clover', 'Lucky Clover', '🍀', 180, 'Four-leaf clovers spin around Bimo', EffectGroup.cute, EffectMotion.orbit),

    BimoEffect('effect_pizza', 'Pizza Rain', '🍕', 300, 'Tiny pizza slices rain down', EffectGroup.funny, EffectMotion.fall),
    BimoEffect('effect_duck', 'Duck Parade', '🦆', 340, 'Rubber ducks circle Bimo', EffectGroup.funny, EffectMotion.orbit),
    BimoEffect('effect_banana', 'Banana Madness', '🍌', 320, 'Bananas spin in the air', EffectGroup.funny, EffectMotion.spin),
    BimoEffect('effect_potato', 'Potato Party', '🥔', 300, 'Little potatoes bounce around', EffectGroup.funny, EffectMotion.float),
    BimoEffect('effect_skull', 'Skull Pop', '💀', 350, 'Cartoon skulls pop in and out', EffectGroup.funny, EffectMotion.pulse),
    BimoEffect('effect_cheese', 'Cheese Storm', '🧀', 320, 'Cheese cubes float around Bimo', EffectGroup.funny, EffectMotion.float),
    BimoEffect('effect_eyes', 'Googly Eyes', '👀', 320, 'Floating eyes follow Bimo', EffectGroup.funny, EffectMotion.float),
    BimoEffect('effect_fish', 'Fishy Business', '🐟', 340, 'Tiny fish swim through the air', EffectGroup.funny, EffectMotion.dash),

    BimoEffect('fireflies', 'Fireflies', '🔥', 360, 'Warm fireflies drift around Bimo', EffectGroup.magical, EffectMotion.float),
    BimoEffect('effect_moonlight', 'Moonlight', '🌙', 400, 'Tiny crescent moons orbit Bimo', EffectGroup.magical, EffectMotion.orbit),
    BimoEffect('effect_magic', 'Magic Dust', '🪄', 450, 'Purple and blue magical sparkles', EffectGroup.magical, EffectMotion.float),
    BimoEffect('effect_galaxy', 'Mini Galaxy', '🪐', 620, 'Small planets orbit around Bimo', EffectGroup.magical, EffectMotion.orbit),
    BimoEffect('effect_snow', 'Snowfall', '❄️', 350, 'Gentle snowflakes fall continuously', EffectGroup.magical, EffectMotion.fall),
    BimoEffect('effect_crystal', 'Crystal Orbit', '💎', 650, 'Glowing crystals circle Bimo', EffectGroup.magical, EffectMotion.orbit),
    BimoEffect('effect_electric', 'Electric Sparks', '⚡', 550, 'Lightning bolts flash around Bimo', EffectGroup.magical, EffectMotion.pulse),
    BimoEffect('effect_ghost', 'Ghost Parade', '👻', 600, 'Friendly ghosts float nearby', EffectGroup.magical, EffectMotion.float),

    BimoEffect('effect_blackhole', 'Black Hole', '🕳️', 1200, 'A tiny vortex pulls stars inward', EffectGroup.legendary, EffectMotion.orbit),
    BimoEffect('effect_cosmic', 'Cosmic Storm', '🌌', 1400, 'Nebula clouds and spinning stars', EffectGroup.legendary, EffectMotion.spin),
    BimoEffect('effect_dragon', 'Dragon Spirit', '🐉', 1300, 'A glowing mini dragon circles Bimo', EffectGroup.legendary, EffectMotion.orbit),
    BimoEffect('effect_pixel', 'Pixel Glitch', '👾', 700, 'Pixel particles blink in and out', EffectGroup.legendary, EffectMotion.pulse),
    BimoEffect('effect_royal', 'Royal Orbit', '👑', 750, 'Golden crowns and jewels orbit Bimo', EffectGroup.legendary, EffectMotion.orbit),
    BimoEffect('effect_coins', 'Coin Shower', '🪙', 700, 'Gold coins spin and fall', EffectGroup.legendary, EffectMotion.fall),
    BimoEffect('effect_meteor', 'Meteor Shower', '🌠', 750, 'Tiny shooting stars streak past Bimo', EffectGroup.legendary, EffectMotion.dash),
    BimoEffect('effect_portal', 'Portal Magic', '🌀', 1100, 'Colourful portals open and close', EffectGroup.legendary, EffectMotion.pulse),
  ];

  static BimoEffect? byId(String? id) {
    for (final effect in all) {
      if (effect.id == id) return effect;
    }
    return null;
  }
}
