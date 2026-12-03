import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import 'booking.dart';
import 'food_tile.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final r = s.restaurant;
    final cs = Theme.of(context).colorScheme;
    final emojiOf = {for (final c in s.categories) c.id: c.icon};
    final specials = s.items.where((i) => i.special && i.available).toList();
    var popular = s.items.where((i) => i.popular).toList();
    if (popular.length < 4) popular = s.items.take(8).toList();
    final first = (s.user?['name'] ?? '').toString().split(' ').first;

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 250,
          pinned: true,
          stretch: true,
          backgroundColor: kDark,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
          flexibleSpace: FlexibleSpaceBar(
            stretchModes: const [StretchMode.zoomBackground],
            background: Stack(fit: StackFit.expand, children: [
              FoodImage(url: r['cover']?.toString(), radius: 0, emoji: '🍛', height: 300),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [fade(kDark, .55), fade(kDark, .2), fade(kDark, .92)]),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 18,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(first.isEmpty ? 'Welcome! 👋' : 'Hi $first 👋', style: const TextStyle(color: Colors.white70, fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text('What would you like to eat today?', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.2)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    _chip(s.isOpen ? const Pulse(size: 7) : const Icon(Icons.circle, size: 9, color: kRed), s.isOpen ? 'Open now' : 'Closed now'),
                    _chip(const Icon(Icons.schedule, size: 14, color: Colors.white), (r['timing'] ?? '').toString()),
                    if ((r['order_types'] as List?)?.contains('delivery') ?? false) _chip(const Icon(Icons.delivery_dining, size: 15, color: Colors.white), 'Delivery'),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        if (!s.isOpen)
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(14)),
              child: Text('⏰ We are closed right now. Ordering opens at ${r['opening_time'] ?? ''}.', style: const TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w600)),
            ),
          ),
        if (s.offers.isNotEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 112,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                scrollDirection: Axis.horizontal,
                itemCount: s.offers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final o = s.offers[i];
                  return FadeIn(
                    index: i,
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: o['code'].toString()));
                        toast(context, 'Code ${o['code']} copied – apply it in the cart');
                      },
                      child: Container(
                        width: 260,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [cs.primary, hexColor('#F6A45E', cs.primary)]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(children: [
                          const Text('🎁', style: TextStyle(fontSize: 34)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text(o['label'].toString(), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                              Text((o['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text('Use code ${o['code']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SectionTitle("What's on your mind?")),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 104,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              scrollDirection: Axis.horizontal,
              itemCount: s.categories.length,
              itemBuilder: (_, i) {
                final c = s.categories[i];
                return FadeIn(
                  index: i,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => s.goTab(1, category: c.id),
                    child: SizedBox(
                      width: 84,
                      child: Column(children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: fade(Colors.black, .07), blurRadius: 10)]),
                          alignment: Alignment.center,
                          child: Text(c.icon, style: const TextStyle(fontSize: 30)),
                        ),
                        const SizedBox(height: 6),
                        Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (specials.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionTitle("⭐ Today's Special")),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 236,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: specials.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => FadeIn(index: i, child: _SpecialCard(item: specials[i], emoji: emojiOf[specials[i].categoryId] ?? '🍽️')),
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SectionTitle('🔥 Bestsellers', trailing: TextButton(onPressed: () => s.goTab(1), child: const Text('Full menu →')))),
        SliverList.builder(itemCount: popular.length, itemBuilder: (_, i) => FoodTile(item: popular[i], emoji: emojiOf[popular[i].categoryId] ?? '🍽️', index: i)),
        SliverToBoxAdapter(
          child: InfoCard(
            color: kDark,
            child: Row(children: [
              const Text('🍽️', style: TextStyle(fontSize: 38)),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Book a table', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  Text('Family dinner or birthday? Reserve in 10 seconds.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              ),
              FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookingScreen())), child: const Text('Book')),
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 90)),
      ]),
    );
  }

  Widget _chip(Widget icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: fade(Colors.white, .16), borderRadius: BorderRadius.circular(20), border: Border.all(color: fade(Colors.white, .25))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 5), Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))]),
      );
}

class _SpecialCard extends StatelessWidget {
  final FoodItem item;
  final String emoji;
  const _SpecialCard({required this.item, required this.emoji});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: fade(Colors.black, .15),
        child: InkWell(
          onTap: () => quickAdd(context, item),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FoodImage(url: item.image, height: 130, width: 180, radius: 0, emoji: emoji),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [VegMark(item.veg, size: 13), const SizedBox(width: 6), Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)))]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
              child: Row(children: [
                Text(money(item.startPrice), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const Spacer(),
                Icon(Icons.add_circle, color: Theme.of(context).colorScheme.primary, size: 30),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
