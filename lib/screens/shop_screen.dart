import 'package:flutter/material.dart';

import '../models/shop_item.dart';
import '../models/bimo_sticker.dart';
import '../models/bimo_effect.dart';
import '../services/account.dart';
import '../services/app_settings.dart';
import '../services/music.dart';
import '../services/sfx.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/mascot.dart';
import '../widgets/bimo_sticker_art.dart';
import '../widgets/user_avatar.dart';
import 'sticker_board_screen.dart';

const _gold = Color(0xFFF59E0B);
const _colors = [Color(0xFFFACC15), Color(0xFFF97316)];

/// Bimo's Shop: spend coins (1 per XP earned) on collectibles and boosts.
/// Spending doesn't lower XP.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, this.initialKind = ShopKind.outfit});

  final ShopKind initialKind;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late ShopKind _kind = widget.initialKind;

  /// The outfit Bimo models in the header (last one tapped), with what he
  /// wears in the other slots; null = just what he wears.
  ShopItem? _trying;

  /// The dance Bimo shows off in the header (last one tapped): '' = wave.
  String? _tryingDance;
  String? _tryingPet;
  String? _tryingExpression;
  String? _tryingBubble;
  final _bimo = MascotController();
  int _bought = 0;

  @override
  void dispose() {
    Music.instance.stopPreview();
    super.dispose();
  }

  Future<void> _tap(ShopItem item) async {
    final data = UserData.instance;
    if (item.kind == ShopKind.sticker && data.owns(item)) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StickerBoardScreen()));
      return;
    }
    if (item.kind == ShopKind.outfit || item.kind == ShopKind.effect) setState(() => _trying = item);
    if (item.kind == ShopKind.dance) _showDance(item.id);
    if (item.kind == ShopKind.pet) setState(() => _tryingPet = item.id);
    if (item.kind == ShopKind.expression) setState(() => _tryingExpression = item.id);
    if (item.kind == ShopKind.song) Music.instance.preview(item.id);
    if (item.kind == ShopKind.bubble) {
      setState(() => _tryingBubble = item.id);
      WidgetsBinding.instance.addPostFrameCallback((_) => _bimo.say());
    }
    if (item.kind != ShopKind.freeze && data.owns(item)) {
      // Owned: wear it, or take it off.
      final wearing = data.isWearing(item);
      if (item.slot case final slot? when wearing) {
        data.takeOff(slot);
        setState(() => _trying = null);
      } else {
        data.wear(item.kind, wearing ? null : item);
        if (item.kind == ShopKind.dance && wearing) _showDance('');
        if (item.kind == ShopKind.effect && wearing) setState(() => _trying = null);
        if (item.kind == ShopKind.pet && wearing) setState(() => _tryingPet = '');
        if (item.kind == ShopKind.expression && wearing) setState(() => _tryingExpression = '');
        if (item.kind == ShopKind.bubble && wearing) setState(() => _tryingBubble = '');
      }
      return;
    }
    if (!data.canBuy(item)) {
      final why = item.kind == ShopKind.freeze && data.freezesLeft >= UserData.maxFreezes
          ? 'You can hold ${UserData.maxFreezes} streak freezes at a time.'
          : 'You need ${item.price - data.coins} more coins. Keep learning to earn them!';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(why)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${item.emoji} ${item.name}'),
        content: Text('${item.description}.\n\nBuy it for 🪙 ${item.price}?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Buy')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (data.buy(item)) {
      Sfx.play(Sound.badge);
      _bimo.celebrate();
      setState(() => _bought++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🛍️ Bimo\'s Shop')),
      body: ListenableBuilder(
        listenable: UserData.instance,
        builder: (context, _) => Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _header(context),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final kind in ShopKind.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('${kind.emoji} ${kind.title}'),
                            selected: _kind == kind,
                            onSelected: (_) {
                              if (_kind == ShopKind.song && kind != _kind) Music.instance.stopPreview();
                              setState(() => _kind = kind);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_kind == ShopKind.freeze) _freezeInfo(context),
                if (_kind == ShopKind.song)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      AppSettings.instance.music
                          ? 'Tap a song to hear an 8-second preview. Your chosen song plays while music is on.'
                          : 'Turn on Background music in Profile to hear song previews.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_kind == ShopKind.bubble)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Tap a pack to try it, or tap Bimo to see another catchphrase.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_kind == ShopKind.pet)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Choose one companion to follow Bimo. Scroll for animal, magical and funny pets.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_kind == ShopKind.effect)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Tap an effect to preview it on Bimo above. One effect can float around him at a time, even with a costume.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_kind == ShopKind.sticker)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Collect mini Bimo illustrations with coins or by learning signs and passing challenges. Place up to three on your profile.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                  children: [
                    // The look before anything was bought: free, always there.
                    if (_kind != ShopKind.freeze && _kind != ShopKind.sticker)
                      _OriginalCard(
                        key: ValueKey('original-${_kind.name}'),
                        kind: _kind,
                        onTap: () {
                          if (_kind == ShopKind.outfit) setState(() => _trying = null);
                          if (_kind == ShopKind.effect) setState(() => _trying = null);
                          if (_kind == ShopKind.dance) _showDance('');
                          if (_kind == ShopKind.pet) setState(() => _tryingPet = '');
                          if (_kind == ShopKind.expression) setState(() => _tryingExpression = '');
                          if (_kind == ShopKind.song) Music.instance.preview(null);
                          if (_kind == ShopKind.bubble) setState(() => _tryingBubble = '');
                          UserData.instance.wear(_kind, null);
                        },
                      ),
                    if (_kind != ShopKind.outfit && _kind != ShopKind.pet && _kind != ShopKind.effect)
                      for (final item in ShopItem.all.where((i) => i.kind == _kind))
                        _ItemCard(key: ValueKey(item.id), item: item, onTap: () => _tap(item)),
                  ],
                ),
                if (_kind == ShopKind.pet)
                  for (final group in ShopItem.petGroups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                      child: Text(
                        group.key,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                      children: [
                        for (final id in group.value)
                          if (ShopItem.byId(id) case final item?)
                            _ItemCard(key: ValueKey(item.id), item: item, onTap: () => _tap(item)),
                      ],
                    ),
                  ],
                if (_kind == ShopKind.effect)
                  for (final group in EffectGroup.values) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                      child: Text(
                        group.title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                      children: [
                        for (final effect in BimoEffect.all.where((e) => e.group == group))
                          if (ShopItem.byId(effect.id) case final item?)
                            _ItemCard(key: ValueKey(item.id), item: item, onTap: () => _tap(item)),
                      ],
                    ),
                  ],
                // Outfits: a section per slot; one of each can be worn at once.
                if (_kind == ShopKind.outfit)
                  for (final slot in OutfitSlot.values) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${slot.emoji} ${slot.title}',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          Text(
                            slot == OutfitSlot.costume
                                ? 'A costume replaces hats, face, palm and wrist items'
                                : 'Wear one with your other items · tap again to take it off',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                      children: [
                        for (final item in ShopItem.all.where((i) => i.slot == slot))
                          _ItemCard(key: ValueKey(item.id), item: item, onTap: () => _tap(item)),
                      ],
                    ),
                  ],
              ],
            ),
            if (_bought > 0)
              Positioned.fill(
                child: IgnorePointer(child: Confetti(key: ValueKey(_bought), pieces: 40)),
              ),
          ],
        ),
      ),
    );
  }

  /// Bimo in the header performs [id] ('' = a wave), to try before buying.
  void _showDance(String id) {
    setState(() => _tryingDance = id);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bimo.dance());
  }

  /// What Bimo shows in the header, including a tapped outfit or effect.
  /// Costumes hide head, face, palm and wrist outfits.
  List<String> _preview() {
    final data = UserData.instance;
    final trying = _trying;
    final worn = {
      for (final slot in OutfitSlot.values)
        if (data.wornIn(slot) case final item?) slot: item.id,
    };
    if (trying?.slot case final slot?) {
      worn[slot] = trying!.id;
      if (slot.underCostume) worn.remove(OutfitSlot.costume);
    }
    final costume = worn.containsKey(OutfitSlot.costume);
    final effect = trying?.kind == ShopKind.effect ? trying!.id : data.worn(ShopKind.effect)?.id;
    return [
      for (final MapEntry(key: slot, value: id) in worn.entries)
        if (!(costume && slot.underCostume)) id,
      if (effect != null) effect,
    ];
  }

  Widget _header(BuildContext context) {
    final data = UserData.instance;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: _gold.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const GameBubbles(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Row(
              children: [
                Mascot(size: 120, controller: _bimo, mood: MascotMood.happy, outfits: _preview(), dance: _tryingDance, pet: _tryingPet, expression: _tryingExpression, bubble: _tryingBubble),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your coins',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: data.coins.toDouble()),
                          duration: const Duration(milliseconds: 600),
                          builder: (context, v, _) => Text(
                            '🪙 ${v.round()}',
                            key: const ValueKey('coins'),
                            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      Text(
                        'Earn 1 coin for every XP. Spending coins never lowers your XP.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _freezeInfo(BuildContext context) {
    final data = UserData.instance;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Text('❄️', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You have ${data.freezesLeft} of ${UserData.maxFreezes} streak freezes. '
              'If you miss a day, one is used up automatically and your 🔥 ${data.streak}-day streak keeps going.',
            ),
          ),
        ],
      ),
    );
  }
}

/// The original look (plain Bimo, no frame, default colours): free, and
/// worn whenever nothing else of its kind is.
class _OriginalCard extends StatelessWidget {
  const _OriginalCard({super.key, required this.kind, required this.onTap});

  final ShopKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    final wearing = kind == ShopKind.outfit
        ? OutfitSlot.values.every((slot) => data.wornIn(slot) == null)
        : data.worn(kind) == null;
    final (name, text) = switch (kind) {
      ShopKind.outfit => ('Original Bimo', 'Take everything off'),
      ShopKind.effect => ('No effect', 'Bimo without floating decorations'),
      ShopKind.frame => ('No frame', 'Your picture on its own'),
      ShopKind.dance => ('Just a wave', 'Bimo waves when you tap him'),
      ShopKind.pet => ('No companion', 'Bimo explores on his own'),
      ShopKind.expression => ('Original face', 'Bimo smiles as usual'),
      ShopKind.song => ('Bimo theme', 'The original cheerful loop'),
      ShopKind.bubble => ('No speech bubble', 'Bimo keeps quiet'),
      _ => ('Original', 'The app\'s own black and white'),
    };
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: wearing ? const Color(0xFF22C55E) : theme.colorScheme.outline,
          width: wearing ? 2.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: switch (kind) {
                    ShopKind.outfit => const Mascot(size: 96, outfit: '', pet: '', mood: MascotMood.happy),
                    ShopKind.effect => const Mascot(size: 96, outfit: '', pet: '', mood: MascotMood.happy),
                    ShopKind.dance => const Mascot(size: 96, outfit: '', pet: '', dance: '', mood: MascotMood.happy),
                    ShopKind.pet => const Mascot(size: 96, outfit: '', pet: '', mood: MascotMood.happy),
                    ShopKind.expression => const Mascot(size: 96, outfit: '', pet: '', expression: '', mood: MascotMood.happy),
                    ShopKind.song => const Icon(Icons.music_note_rounded, size: 72, color: Color(0xFF2563EB)),
                    ShopKind.bubble => const Icon(Icons.chat_bubble_outline_rounded, size: 72, color: Color(0xFF2563EB)),
                    ShopKind.frame => UserAvatar(
                      name: Account.instance.signedIn ? Account.instance.name : 'You',
                      url: Account.instance.avatarUrl,
                      size: 76,
                    ),
                    _ => const Icon(Icons.circle_outlined, size: 72),
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(name, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text(text, maxLines: 2, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: (wearing ? const Color(0xFF16A34A) : theme.colorScheme.primary).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  wearing
                      ? (kind == ShopKind.dance || kind == ShopKind.expression || kind == ShopKind.song || kind == ShopKind.bubble ? '✓ Using' : '✓ Wearing')
                      : (kind == ShopKind.dance || kind == ShopKind.expression || kind == ShopKind.song || kind == ShopKind.bubble ? 'Use · Free' : 'Wear · Free'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: wearing ? const Color(0xFF16A34A) : theme.colorScheme.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One item: its preview, name, and price or what you can do with it.
class _ItemCard extends StatelessWidget {
  const _ItemCard({super.key, required this.item, required this.onTap});

  final ShopItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    final owned = item.kind != ShopKind.freeze && data.owns(item);
    final wearing = owned && data.isWearing(item);
    final affordable = data.canBuy(item);
    final uses = {ShopKind.dance, ShopKind.expression, ShopKind.song, ShopKind.bubble}.contains(item.kind);
    final label = wearing
        ? item.kind == ShopKind.sticker ? '✓ On profile' : uses ? '✓ Using' : '✓ Wearing'
        : owned ? item.kind == ShopKind.sticker ? 'Place' : uses ? 'Use' : 'Wear'
        : '🪙 ${item.price}';
    final color = wearing
        ? const Color(0xFF16A34A)
        : owned ? theme.colorScheme.primary : affordable ? _gold : theme.colorScheme.onSurfaceVariant;
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: wearing ? const Color(0xFF22C55E) : theme.colorScheme.outline,
          width: wearing ? 2.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Expanded(child: Center(child: _preview(context))),
              const SizedBox(height: 6),
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
              Text(
                item.kind == ShopKind.sticker
                    ? '${BimoSticker.byId(item.id)!.rarity.label} · ${BimoSticker.byId(item.id)!.milestone?.hint ?? item.description}'
                    : item.kind == ShopKind.effect
                    ? '${BimoEffect.byId(item.id)!.rarity.label} · ${item.description}'
                    : item.description,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: color, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(BuildContext context) {
    return switch (item.kind) {
      ShopKind.outfit => Mascot(size: 96, outfit: item.id, pet: '', mood: MascotMood.happy),
      ShopKind.effect => Text(item.emoji, style: const TextStyle(fontSize: 64)),
      ShopKind.dance => Mascot(size: 96, outfit: '', pet: '', dance: item.id, danceLoop: true, mood: MascotMood.happy),
      ShopKind.pet => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mascot(size: 96, outfit: '', pet: item.id, mood: MascotMood.happy),
          Text(item.emoji, style: const TextStyle(fontSize: 32)),
        ],
      ),
      ShopKind.expression => Mascot(size: 96, outfit: '', pet: '', expression: item.id, mood: MascotMood.happy),
      ShopKind.song => Text(item.emoji, style: const TextStyle(fontSize: 64)),
      ShopKind.bubble => BubblePreview(packId: item.id, word: ShopItem.bubbleWords[item.id]!.first),
      ShopKind.sticker => BimoStickerArt(BimoSticker.byId(item.id)!, size: 94),
      ShopKind.frame => UserAvatar(
        name: Account.instance.signedIn ? Account.instance.name : 'You',
        url: Account.instance.avatarUrl,
        frame: item.id,
        size: 76,
      ),
      ShopKind.freeze => Stack(
        clipBehavior: Clip.none,
        children: [
          const Text('❄️', style: TextStyle(fontSize: 64)),
          Positioned(
            right: -10,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFF0EA5E9), borderRadius: BorderRadius.circular(999)),
              child: Text(
                '${UserData.instance.freezesLeft}/${UserData.maxFreezes}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    };
  }
}
