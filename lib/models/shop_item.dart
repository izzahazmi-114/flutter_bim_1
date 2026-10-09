import 'package:flutter/foundation.dart';

import 'bimo_sticker.dart';
import 'bimo_effect.dart';

/// What a shop item is for. Collectibles are kept once bought; streak freezes
/// are used up.
enum ShopKind {
  outfit('Bimo outfits', '🎩'),
  effect('Floating effects', '✨'),
  frame('Avatar frames', '🖼️'),
  dance('Dances', '💃'),
  pet('Pet companions', '🐾'),
  expression('Expressions', '😊'),
  song('Songs', '🎵'),
  bubble('Speech bubbles', '💬'),
  sticker('Bimo stickers', '🃏'),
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

  static final all = List<ShopItem>.unmodifiable([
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
    ShopItem('rainy', ShopKind.outfit, 'Rainy day', '🌧️', 380, 'Yellow raincoat and boots', slot: OutfitSlot.costume),
    ShopItem('chefhat', ShopKind.outfit, 'Chef', '👨‍🍳', 400, 'Apron and chef hat', slot: OutfitSlot.costume),
    ShopItem('doctor', ShopKind.outfit, 'Doctor', '🩺', 420, 'White coat and stethoscope', slot: OutfitSlot.costume),
    ShopItem('festival', ShopKind.outfit, 'Festival', '🎉', 390, 'Festive colours and accessories', slot: OutfitSlot.costume),
    ShopItem('beach', ShopKind.outfit, 'Beach day', '🏖️', 360, 'Sun hat and sunglasses', slot: OutfitSlot.costume),
    ShopItem('pajamas', ShopKind.outfit, 'Pajamas', '🌙', 350, 'Cosy sleepwear and slippers', slot: OutfitSlot.costume),
    ShopItem('gardener', ShopKind.outfit, 'Gardener', '🪴', 420, 'Overalls, gloves and a watering can', slot: OutfitSlot.costume),
    ShopItem(
      'sherlock',
      ShopKind.outfit,
      'Detective',
      '🕵️',
      420,
      'Deerstalker and magnifying glass',
      slot: OutfitSlot.costume,
    ),
    ShopItem('astronaut', ShopKind.outfit, 'Astronaut', '👨‍🚀', 480, 'Spacesuit and helmet', slot: OutfitSlot.costume),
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
    for (final effect in BimoEffect.all)
      ShopItem(effect.id, ShopKind.effect, effect.name, effect.emoji, effect.price, effect.description),
    // Dances: Bimo continuously performs the equipped choreography.
    ShopItem('hop', ShopKind.dance, 'Happy hop', '🐰', 120, 'Bouncing for joy'),
    ShopItem('shimmy', ShopKind.dance, 'Shimmy', '🕺', 160, 'A quick wiggle'),
    ShopItem('robot', ShopKind.dance, 'Robot', '🤖', 200, 'Beep boop, step by step'),
    ShopItem('joget', ShopKind.dance, 'Joget', '🇲🇾', 250, 'A gentle Malay dance sway'),
    ShopItem('moonwalk', ShopKind.dance, 'Moonwalk', '🌙', 320, 'Smooth slide backwards'),
    ShopItem('twirl', ShopKind.dance, 'Twirl', '🌀', 400, 'A full spin on the spot'),
    ShopItem('disco', ShopKind.dance, 'Disco point', '🪩', 280, 'Point to the beat'),
    ShopItem('stomp', ShopKind.dance, 'Stomp', '🥁', 260, 'Big alternating steps'),
    ShopItem('jumpingjack', ShopKind.dance, 'Jumping jack', '⭐', 340, 'Jump and spread wide'),
    ShopItem('heeltoe', ShopKind.dance, 'Heel-Toe Hustle', '👟', 450, 'Rare · Cross-step footwork with swivelling heels'),
    ShopItem('kickswitch', ShopKind.dance, 'Kick Switch', '🔥', 500, 'Rare · Low crouches and sharp alternating high kicks'),
    ShopItem('liquidwave', ShopKind.dance, 'Liquid Wave', '🌊', 700, 'Epic · A flowing wave from fingertips through the body'),
    ShopItem('gravitylean', ShopKind.dance, 'Gravity Lean', '🕴️', 850, 'Epic · Lean impossibly far, freeze, then snap upright'),
    ShopItem('cosmicfloat', ShopKind.dance, 'Cosmic Float', '🛸', 1200, 'Legendary · Lift off, float with tucked feet, then land softly'),
    // One companion follows Bimo at a time.
    ShopItem('pet_cat', ShopKind.pet, 'Cat', '🐱', 300, 'A curious cat that pads beside Bimo'),
    ShopItem('pet_bird', ShopKind.pet, 'Bird', '🐦', 300, 'A little bird that flutters beside Bimo'),
    ShopItem('pet_robot', ShopKind.pet, 'Robot', '🤖', 360, 'A tiny robot that rolls along with Bimo'),
    ShopItem('pet_bunny', ShopKind.pet, 'Bunny Boo', '🐰', 320, 'A floppy-eared rabbit that hops beside Bimo'),
    ShopItem('pet_panda', ShopKind.pet, 'Panda Puff', '🐼', 360, 'A chubby panda that rolls around'),
    ShopItem('pet_fox', ShopKind.pet, 'Foxy', '🦊', 380, 'A little fox that chases its own tail'),
    ShopItem('pet_penguin', ShopKind.pet, 'Waddle', '🐧', 340, 'A baby penguin that slides on its belly'),
    ShopItem('pet_frog', ShopKind.pet, 'Froggy', '🐸', 320, 'A green frog that jumps and catches flies'),
    ShopItem('pet_duck', ShopKind.pet, 'Ducky', '🦆', 300, 'A yellow duckling that waddles behind Bimo'),
    // Fantasy and magical companions.
    ShopItem('pet_dragon', ShopKind.pet, 'Mini Dragon', '🐉', 520, 'A baby dragon that breathes tiny colourful flames'),
    ShopItem('pet_ghost', ShopKind.pet, 'Boo Ghost', '👻', 420, 'A friendly ghost that floats and plays peekaboo'),
    ShopItem('pet_unicorn', ShopKind.pet, 'Tiny Unicorn', '🦄', 540, 'A miniature unicorn that leaves rainbow sparkles'),
    ShopItem('pet_cloud', ShopKind.pet, 'Cloudy', '☁️', 390, 'A smiling cloud that changes expressions'),
    ShopItem('pet_flame', ShopKind.pet, 'Flamey', '🔥', 440, 'A tiny living flame that dances beside Bimo'),
    ShopItem('pet_star', ShopKind.pet, 'Starry', '⭐', 480, 'A floating star that spins when a lesson is finished'),
    ShopItem('pet_moon', ShopKind.pet, 'Luna', '🌙', 460, 'A sleepy crescent moon that glows softly'),
    ShopItem('pet_mushroom', ShopKind.pet, 'Mushie', '🍄', 390, 'A walking mushroom with a tiny smiling face'),
    // Funny and weird companions.
    ShopItem('pet_blob', ShopKind.pet, 'Blobbo', '🟢', 360, 'A jelly slime that changes shape when jumping'),
    ShopItem('pet_potato', ShopKind.pet, 'Potato Buddy', '🥔', 340, 'A potato with tiny legs that trips over itself'),
    ShopItem('pet_toast', ShopKind.pet, 'Toastie', '🍞', 360, 'A walking slice of toast that pops up when excited'),
    ShopItem('pet_boba', ShopKind.pet, 'Boba Buddy', '🧋', 390, 'A bubble tea cup with bouncing tapioca pearls'),
    ShopItem('pet_fish', ShopKind.pet, 'Flying Fish', '🐟', 390, 'A fish that swims through the air'),
    ShopItem('pet_cheese', ShopKind.pet, 'Cheesy', '🧀', 340, 'A walking cheese cube that wiggles when happy'),
    ShopItem('pet_egg', ShopKind.pet, 'Eggy', '🥚', 360, 'A little egg that cracks open when surprised'),
    // Rare faces change Bimo's calm and happy look without hiding feedback moods.
    ShopItem('expr_galaxy', ShopKind.expression, 'Galaxy Gaze', '🌟', 650, 'Rare star pupils and shimmering cheeks'),
    ShopItem('expr_crazy', ShopKind.expression, 'Crazy Face', '🤪', 220, 'Uneven eyes and a tongue out'),
    ShopItem('expr_cheeky', ShopKind.expression, 'Cheeky Face', '😜', 220, 'A wink with a tongue out'),
    ShopItem('expr_dizzy', ShopKind.expression, 'Dizzy Face', '🥴', 240, 'Uneven eyes and a crooked smile'),
    ShopItem('expr_xeyes', ShopKind.expression, 'X-X Eyes', '😵', 250, 'X-shaped eyes and an open mouth'),
    ShopItem('expr_nerd', ShopKind.expression, 'Nerd Face', '🤓', 260, 'Buck teeth and raised eyebrows'),
    ShopItem('expr_puppy', ShopKind.expression, 'Puppy Face', '🥺', 280, 'Huge watery eyes and a tiny mouth'),
    ShopItem('expr_sus', ShopKind.expression, 'Sus Face', '😏', 240, 'Raised eyebrow and suspicious side-eye'),
    ShopItem('expr_deadpan', ShopKind.expression, 'Deadpan Face', '😑', 180, 'A perfectly blank stare'),
    ShopItem('expr_drool', ShopKind.expression, 'Drooling Face', '🤤', 240, 'Sleepy eyes and a little drool'),
    ShopItem('expr_drama', ShopKind.expression, 'Drama Queen', '😭', 320, 'Big cartoon tears'),
    ShopItem('expr_evil', ShopKind.expression, 'Evil Giggle', '😈', 300, 'Narrowed eyes and a mischievous grin'),
    ShopItem('expr_melting', ShopKind.expression, 'Melting Face', '🫠', 320, 'Eyes and mouth sliding down'),
    ShopItem('expr_awkward', ShopKind.expression, 'Awkward Smile', '😬', 230, 'A wide grin full of nervous teeth'),
    ShopItem('expr_eyeroll', ShopKind.expression, 'Eye Roll', '🙄', 220, 'Eyes looking dramatically upward'),
    ShopItem('expr_fish', ShopKind.expression, 'Fish Face', '😗', 220, 'Puffed cheeks and puckered lips'),
    ShopItem('expr_bleh', ShopKind.expression, 'Bleh Face', '😝', 230, 'Squinted eyes and a big tongue'),
    ShopItem('expr_shocked', ShopKind.expression, 'Shocked Face', '🫨', 300, 'Wobbly eyes and a huge open mouth'),
    ShopItem('expr_disguise', ShopKind.expression, 'Disguise Face', '🥸', 340, 'Fake moustache, big nose and bold eyebrows'),
    // Background music; the original Bimo theme stays free.
    ShopItem('song_sunny', ShopKind.song, 'Sunny Steps', '☀️', 260, 'A bright, bouncy tune for learning'),
    ShopItem('song_calm', ShopKind.song, 'Moonlight Calm', '🌙', 280, 'A gentle tune for quiet practice'),
    ShopItem('song_arcade', ShopKind.song, 'Arcade Bounce', '🕹️', 320, 'A playful electronic beat'),
    // Bubble packs change both the frame and Bimo's catchphrases.
    ShopItem('bubble_comic', ShopKind.bubble, 'Comic Bubble', '💥', 260, 'BOOM! POW! BAM! WOW!'),
    ShopItem('bubble_pixel', ShopKind.bubble, 'Pixel Bubble', '👾', 280, 'GG! LEVEL UP! XP+! 404!'),
    ShopItem('bubble_cloud', ShopKind.bubble, 'Cloud Bubble', '☁️', 240, 'Hehe! Yay! Oops! Hihi!'),
    ShopItem('bubble_neon', ShopKind.bubble, 'Neon Bubble', '✨', 320, 'ZAP! GLOW! HYPE! LIT!'),
    ShopItem('bubble_funny', ShopKind.bubble, 'Funny Bubble', '🤪', 280, 'BRUH! LOL! SUS! OOF!'),
    ShopItem('bubble_victory', ShopKind.bubble, 'Victory Bubble', '🏆', 360, 'EZ! WIN! NICE! PRO!'),
    for (final sticker in BimoSticker.all)
      ShopItem(sticker.id, ShopKind.sticker, sticker.name, sticker.emoji, sticker.rarity.price, sticker.description),
    streakFreeze,
  ]);

  static const bubbleWords = <String, List<String>>{
    'bubble_comic': ['BOOM!', 'POW!', 'BAM!', 'WOW!'],
    'bubble_pixel': ['GG!', 'LEVEL UP!', 'XP+!', '404!'],
    'bubble_cloud': ['HEHE!', 'YAY!', 'OOPS!', 'HIHI!'],
    'bubble_neon': ['ZAP!', 'GLOW!', 'HYPE!', 'LIT!'],
    'bubble_funny': ['BRUH!', 'LOL!', 'SUS!', 'OOF!'],
    'bubble_victory': ['EZ!', 'WIN!', 'NICE!', 'PRO!'],
  };

  static const petGroups = <String, List<String>>{
    'Animal friends': [
      'pet_cat', 'pet_bird', 'pet_robot', 'pet_bunny', 'pet_panda', 'pet_fox',
      'pet_penguin', 'pet_frog', 'pet_duck',
    ],
    'Fantasy & magical pets': [
      'pet_dragon', 'pet_ghost', 'pet_unicorn', 'pet_cloud', 'pet_flame',
      'pet_star', 'pet_moon', 'pet_mushroom',
    ],
    'Funny & weird pets': [
      'pet_blob', 'pet_potato', 'pet_toast', 'pet_boba', 'pet_fish',
      'pet_cheese', 'pet_egg',
    ],
  };

  static ShopItem? byId(String? id) => all.where((i) => i.id == id).firstOrNull;
}

/// What the player wears right now, for widgets drawn all over the app
/// (Bimo's outfits and selected floating effect). Kept up to date by
/// UserData; costumes hide some outfit slots but not the effect.
final wornOutfits = ValueNotifier<List<String>>(const []);

/// Bimo's equipped dance (null = idle, with a wave when tapped).
final wornDance = ValueNotifier<String?>(null);

/// The companion currently following Bimo (null = no pet).
final wornPet = ValueNotifier<String?>(null);

/// A lesson finish gives Starry its one-shot spin on visible Bimo mascots.
final lessonCompletedPulse = ValueNotifier<int>(0);

/// Bimo's chosen expression in calm moments (null = original face).
final wornExpression = ValueNotifier<String?>(null);

/// The selected background song (null = Bimo's original theme).
final wornSong = ValueNotifier<String?>(null);

/// Bimo's selected speech bubble pack (null = no bubble).
final wornBubble = ValueNotifier<String?>(null);
