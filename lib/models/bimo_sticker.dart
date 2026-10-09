/// A collectible illustration. Stickers never change the live mascot's face.
enum StickerRarity {
  common('Common', 100),
  rare('Rare', 180),
  epic('Epic', 300),
  legendary('Legendary', 450);

  const StickerRarity(this.label, this.price);
  final String label;
  final int price;
}

enum StickerMilestone {
  learned5('Learn 5 signs'),
  learned15('Learn 15 signs'),
  learned30('Learn 30 signs'),
  checkpoint1('Pass 1 checkpoint'),
  checkpoint3('Pass 3 checkpoints'),
  checkpoint5('Pass 5 checkpoints'),
  quiz5('Finish 5 quizzes'),
  quiz10('Finish 10 quizzes'),
  perfect1('Get a perfect quiz score');

  const StickerMilestone(this.hint);
  final String hint;
}

class BimoSticker {
  const BimoSticker(this.id, this.name, this.emoji, this.rarity, this.description,
      {this.expression = '', this.outfit = '', this.milestone});

  final String id;
  final String name;
  final String emoji;
  final StickerRarity rarity;
  final String description;
  final String expression;
  final String outfit;
  final StickerMilestone? milestone;

  static const all = <BimoSticker>[
    BimoSticker('sticker_approved', 'Bimo Approved', '👍', StickerRarity.common, 'A big smile and a thumbs-up', milestone: StickerMilestone.learned5),
    BimoSticker('sticker_lol', 'LOL Bimo', '😂', StickerRarity.common, 'Laughing with tears flying', expression: 'expr_drama'),
    BimoSticker('sticker_cool', 'Cool Bimo', '😎', StickerRarity.common, 'Sunglasses and a confident smile', outfit: 'sunglasses'),
    BimoSticker('sticker_omg', 'OMG Bimo', '😱', StickerRarity.common, 'Huge eyes and a shocked face', expression: 'expr_shocked'),
    BimoSticker('sticker_sleepy', 'Sleepy Bimo', '😴', StickerRarity.common, 'Yawning under a sleeping cap', outfit: 'beanie', expression: 'expr_drool'),
    BimoSticker('sticker_angry', 'Angry Bimo', '😤', StickerRarity.common, 'Puffed cheeks and an angry face', expression: 'expr_fish'),
    BimoSticker('sticker_champion', 'Champion Bimo', '🏆', StickerRarity.common, 'Celebrating with a gold trophy', milestone: StickerMilestone.checkpoint1),
    BimoSticker('sticker_sus', 'SUS Bimo', '🤨', StickerRarity.common, 'A suspicious side-eye', expression: 'expr_sus'),
    BimoSticker('sticker_puppy', 'Puppy Bimo', '🥺', StickerRarity.rare, 'Big sparkling puppy eyes', expression: 'expr_puppy', milestone: StickerMilestone.learned15),
    BimoSticker('sticker_crazy', 'Crazy Bimo', '🤪', StickerRarity.rare, 'Crossed eyes and a tongue out', expression: 'expr_crazy', milestone: StickerMilestone.quiz5),
    BimoSticker('sticker_exe', 'Bimo.exe', '💀', StickerRarity.rare, 'Frozen with funny error eyes', expression: 'expr_xeyes'),
    BimoSticker('sticker_king', 'King Bimo', '👑', StickerRarity.rare, 'Wearing a golden crown', outfit: 'crown'),
    BimoSticker('sticker_fire', 'Fire Bimo', '🔥', StickerRarity.rare, 'Confident among the flames'),
    BimoSticker('sticker_heartbroken', 'Heartbroken Bimo', '💔', StickerRarity.rare, 'Crying over a broken heart', expression: 'expr_drama'),
    BimoSticker('sticker_party', 'Party Bimo', '🎉', StickerRarity.rare, 'Party hat and confetti', outfit: 'partyhat', milestone: StickerMilestone.checkpoint3),
    BimoSticker('sticker_mindblown', 'Mind Blown Bimo', '🤯', StickerRarity.rare, 'A burst of colourful stars', expression: 'expr_shocked'),
    BimoSticker('sticker_melting', 'Melting Bimo', '🫠', StickerRarity.epic, 'Melting into a funny puddle', expression: 'expr_melting'),
    BimoSticker('sticker_ghost', 'Ghost Bimo', '👻', StickerRarity.epic, 'A cute little ghost costume'),
    BimoSticker('sticker_perfect', 'Perfect Bimo', '💯', StickerRarity.epic, 'Proudly holding a 100% sign', milestone: StickerMilestone.perfect1),
    BimoSticker('sticker_disco', 'Disco Bimo', '🕺', StickerRarity.epic, 'A funny disco pose', milestone: StickerMilestone.quiz10),
    BimoSticker('sticker_hungry', 'Hungry Bimo', '🍟', StickerRarity.epic, 'Drooling over French fries', expression: 'expr_drool'),
    BimoSticker('sticker_rich', 'Rich Bimo', '🤑', StickerRarity.epic, 'Money eyes and flying coins', expression: 'expr_galaxy'),
    BimoSticker('sticker_detective', 'Detective Bimo', '🕵️', StickerRarity.legendary, 'Holding a magnifying glass', outfit: 'tophat'),
    BimoSticker('sticker_bigbrain', 'Big Brain Bimo', '🧠', StickerRarity.legendary, 'A graduation cap and glowing brain', outfit: 'gradcap', milestone: StickerMilestone.learned30),
    BimoSticker('sticker_space', 'Space Bimo', '🚀', StickerRarity.legendary, 'Floating in an astronaut helmet', outfit: 'astronaut', milestone: StickerMilestone.checkpoint5),
  ];

  static BimoSticker? byId(String? id) {
    for (final sticker in all) {
      if (sticker.id == id) return sticker;
    }
    return null;
  }
}
