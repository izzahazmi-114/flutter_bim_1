import 'package:flutter/material.dart';

import '../models/bimo_sticker.dart';
import '../models/shop_item.dart';
import '../services/user_data.dart';
import '../widgets/bimo_sticker_art.dart';
import 'shop_screen.dart';

/// A collection and a three-slot display for the user's profile.
class StickerBoardScreen extends StatelessWidget {
  const StickerBoardScreen({super.key});

  Widget _slotArt(String? id) {
    final sticker = BimoSticker.byId(id);
    return sticker == null
        ? const Icon(Icons.add_circle_outline, size: 42)
        : BimoStickerArt(sticker, size: 82);
  }

  Future<void> _chooseSlot(BuildContext context, BimoSticker sticker) async {
    final data = UserData.instance;
    final slot = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Place ${sticker.name} on your profile', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              for (var i = 0; i < 3; i++)
                ListTile(
                  leading: const Icon(Icons.dashboard_customize_outlined),
                  title: Text('Slot ${i + 1}'),
                  subtitle: Text(BimoSticker.byId(data.placedStickers[i])?.name ?? 'Empty'),
                  onTap: () => Navigator.pop(context, i),
                ),
            ],
          ),
        ),
      ),
    );
    if (slot != null) data.placeSticker(slot, sticker);
  }

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('🃏 Bimo Sticker Collection')),
      body: ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final count = BimoSticker.all.where((s) => data.owns(ShopItem.byId(s.id)!)).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text('$count of ${BimoSticker.all.length} collected', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 5),
              Text('Tap a collected sticker to place it. Tap a profile slot to remove it.', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var slot = 0; slot < 3; slot++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: data.placedStickers[slot] == null ? null : () => data.placeSticker(slot, null),
                          child: Container(
                            height: 125,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _slotArt(data.placedStickers[slot]),
                                const SizedBox(height: 4),
                                Text('Slot ${slot + 1}', style: Theme.of(context).textTheme.labelSmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen(initialKind: ShopKind.sticker))),
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Find stickers in the shop'),
              ),
              for (final rarity in StickerRarity.values) ...[
                const SizedBox(height: 20),
                Text(rarity.label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: BimoSticker.all.where((s) => s.rarity == rarity).length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisExtent: 192,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemBuilder: (context, index) {
                    final sticker = BimoSticker.all.where((s) => s.rarity == rarity).elementAt(index);
                    final owned = data.owns(ShopItem.byId(sticker.id)!);
                    return Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: owned ? () => _chooseSlot(context, sticker) : null,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              ColorFiltered(
                                colorFilter: owned
                                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                                    : const ColorFilter.matrix([.3, .59, .11, 0, 0, .3, .59, .11, 0, 0, .3, .59, .11, 0, 0, 0, 0, 0, 1, 0]),
                                child: BimoStickerArt(sticker, size: 100),
                              ),
                              const SizedBox(height: 6),
                              Text(sticker.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text(
                                owned ? 'Collected ✓' : sticker.milestone?.hint ?? '🪙 ${sticker.rarity.price} in shop',
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
