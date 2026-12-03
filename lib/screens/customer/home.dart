import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import '../../widgets/home_widgets.dart';
import 'booking.dart';
import 'food_tile.dart';

/// Food-delivery style home: coloured header (location, rotating search, VEG switch,
/// quick tabs, auto-sliding offers, deal tiles) + top picks, categories, value meals and all dishes.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  int _quick = 0; // quick tab under the search
  String _sort = 'popular';
  bool _under = false, _best = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final r = s.restaurant;
    final cs = Theme.of(context).colorScheme;
    final primary = cs.primary;
    final emojiOf = {for (final c in s.categories) c.id: c.icon};
    final all = s.visibleItems;
    final avail = all.where((i) => i.available).toList();

    var picks = avail.where((i) => i.popular || i.special || i.recommended).toList();
    if (picks.length < 4) picks = avail.take(8).toList();
    final deals = avail.where((i) => i.mrp > i.price).toList();
    final value = avail.where((i) => i.startPrice <= 149).toList()..sort((a, b) => a.startPrice.compareTo(b.startPrice));
    final special = avail.where((i) => i.special).toList();
    final maxOff = deals.isEmpty ? 0 : deals.map((i) => ((i.mrp - i.price) / i.mrp * 100).round()).reduce((a, b) => a > b ? a : b);

    // list at the bottom
    var list = all.toList();
    if (_quick == 1) list = deals;
    if (_quick == 2) list = list.where((i) => i.popular).toList();
    if (_quick == 3) list = special;
    if (_under) list = list.where((i) => i.startPrice <= 149).toList();
    if (_best) list = list.where((i) => i.popular || i.recommended).toList();
    if (_sort == 'low') list.sort((a, b) => a.startPrice.compareTo(b.startPrice));
    if (_sort == 'high') list.sort((a, b) => b.startPrice.compareTo(a.startPrice));
    if (_sort == 'popular') list.sort((a, b) => (b.popular ? 1 : 0).compareTo(a.popular ? 1 : 0));

    final slides = <PromoSlide>[
      for (final o in s.offers)
        PromoSlide(
          title: o['label'].toString(),
          subtitle: '${(o['description'] ?? '').toString().isEmpty ? 'On your order' : o['description']} · Code ${o['code']}',
          cta: 'COPY CODE',
          emoji: '🎁',
          colors: const [Color(0xFFFFD84D), Color(0xFFFFB800)],
          textColor: kDark,
          onTap: () {
            Clipboard.setData(ClipboardData(text: o['code'].toString()));
            toast(context, 'Code ${o['code']} copied – apply it in the cart');
          },
        ),
      if (special.isNotEmpty)
        PromoSlide(
          title: "Today's Special",
          subtitle: '${special.first.name} – fresh & hot, just ${money(special.first.startPrice)}',
          cta: 'ORDER NOW',
          emoji: '🍛',
          colors: [const Color(0xFFFF6B3D), primary],
          onTap: () => quickAdd(context, special.first),
        ),
      PromoSlide(
        title: 'Party? Book a table!',
        subtitle: 'Birthdays, family dinners & get-togethers',
        cta: 'BOOK NOW',
        emoji: '🎉',
        colors: const [Color(0xFF7C3AED), Color(0xFFDB2777)],
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookingScreen())),
      ),
      if ((r['offer_banner'] ?? '').toString().isNotEmpty)
        PromoSlide(
          title: 'Special Offer',
          subtitle: r['offer_banner'].toString(),
          cta: 'SEE MENU',
          emoji: '🍕',
          colors: const [Color(0xFF0EA5A4), Color(0xFF14532D)],
          onTap: () => s.goTab(1),
        ),
    ];

    final names = [...avail.where((i) => i.popular), ...avail.where((i) => !i.popular)].map((i) => i.name).toList();

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: CustomScrollView(slivers: [
        // ================= coloured header =================
        SliverToBoxAdapter(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(primary, Colors.black, .25)!, primary]),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
              ),
              padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // location row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    const Icon(Icons.location_on, color: Colors.white, size: 28),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900))),
                          const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                        ]),
                        Row(children: [
                          if (s.isOpen) const Pulse(color: Color(0xFF7BE0A5), size: 6) else const Icon(Icons.circle, size: 8, color: Color(0xFFFF8A80)),
                          const SizedBox(width: 4),
                          Flexible(child: Text(s.deliverySubtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13))),
                        ]),
                      ]),
                    ),
                    GestureDetector(
                      onTap: () => s.goTab(3),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(color: fade(Colors.white, .2), shape: BoxShape.circle, border: Border.all(color: fade(Colors.white, .4))),
                        alignment: Alignment.center,
                        child: Text(((s.user?['name'] ?? '?').toString().trim().isEmpty ? '?' : (s.user?['name'] ?? '?').toString().trim()[0]).toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                // search + veg
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Expanded(child: RotatingSearchBox(words: names.take(8).toList(), onTap: () => s.goTab(1, search: true))),
                    const SizedBox(width: 10),
                    const VegSwitch(),
                  ]),
                ),
                const SizedBox(height: 14),
                // quick tabs
                SizedBox(
                  height: 64,
                  child: Row(children: [
                    for (final (i, ic, label) in [(0, Icons.grid_view_rounded, 'All'), (1, Icons.local_offer, 'Offers'), (2, Icons.local_fire_department, 'Bestseller'), (3, Icons.star_rounded, 'Special')])
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _quick = i),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            AnimatedScale(scale: _quick == i ? 1.15 : 1, duration: const Duration(milliseconds: 250), child: Icon(ic, color: Colors.white, size: 26)),
                            const SizedBox(height: 4),
                            Text(label, style: TextStyle(color: _quick == i ? Colors.white : Colors.white70, fontWeight: _quick == i ? FontWeight.w900 : FontWeight.w600, fontSize: 13)),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.only(top: 4),
                              height: 3,
                              width: _quick == i ? 44 : 0,
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
                Divider(color: fade(Colors.white, .2), height: 18),
                if (!s.isOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: fade(Colors.black, .2), borderRadius: BorderRadius.circular(14)),
                      child: Text('⏰ We are closed right now. Ordering opens at ${r['opening_time'] ?? ''}. You can still explore the menu!',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    ),
                  ),
                PromoCarousel(slides: slides),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    DealTile(
                      title: 'Unbeatable\nDeals',
                      big: maxOff > 0 ? '$maxOff% OFF' : 'BEST',
                      emoji: '🏷️',
                      onTap: () => s.goTab(1, filter: 'offers'),
                    ),
                    const SizedBox(width: 12),
                    DealTile(
                      title: 'Meals\nunder ₹149',
                      big: '₹149',
                      emoji: '🍱',
                      onTap: () => s.goTab(1, filter: 'under149'),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),

        // ================= top picks =================
        if (picks.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionTitle('Top picks for you')),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 238,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: picks.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => FadeIn(index: i, child: TopPickCard(item: picks[i], emoji: emojiOf[picks[i].categoryId] ?? '🍽️')),
              ),
            ),
          ),
        ],

        // ================= categories =================
        const SliverToBoxAdapter(child: SectionTitle("What's on your mind?")),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 112,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              scrollDirection: Axis.horizontal,
              itemCount: s.categories.length,
              itemBuilder: (_, i) {
                final c = s.categories[i];
                return FadeIn(index: i, child: CategoryBubble(cat: c, image: s.categoryImage(c.id), onTap: () => s.goTab(1, category: c.id)));
              },
            ),
          ),
        ),

        // ================= value meals =================
        if (value.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 18, 12, 4),
              padding: const EdgeInsets.fromLTRB(14, 16, 0, 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFEFF6FF), Color(0xFFFFF7ED)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFDDE7F5)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: kDark, borderRadius: BorderRadius.circular(10)),
                    child: const Text('VALUE MEALS', style: TextStyle(color: Color(0xFFFFE37A), fontWeight: FontWeight.w900, letterSpacing: .5)),
                  ),
                  const Spacer(),
                  TextButton(onPressed: () => s.goTab(1, filter: 'under149'), child: const Text('View All ›', style: TextStyle(fontWeight: FontWeight.w800))),
                ]),
                const Padding(
                  padding: EdgeInsets.only(top: 2, bottom: 12),
                  child: Row(children: [Icon(Icons.verified, size: 18), SizedBox(width: 6), Text('Tasty meals under ₹149', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))]),
                ),
                SizedBox(
                  height: 210,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(right: 14),
                    itemCount: value.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (_, i) => FadeIn(index: i, child: MiniFoodCard(item: value[i], emoji: emojiOf[value[i].categoryId] ?? '🍽️')),
                  ),
                ),
              ]),
            ),
          ),

        // ================= book table strip =================
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
            child: Material(
              color: kDark,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookingScreen())),
                child: const Padding(
                  padding: EdgeInsets.all(18),
                  child: Row(children: [
                    Text('🍽️', style: TextStyle(fontSize: 36)),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Dine in with family', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                        Text('Reserve your table in 10 seconds', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ]),
                    ),
                    Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
                  ]),
                ),
              ),
            ),
          ),
        ),

        // ================= filters + all dishes =================
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 6),
            child: Text(
              ['All dishes', 'Dishes on offer', 'Bestsellers', "Today's specials"][_quick] + (s.vegOnly ? ' · Veg' : ''),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              children: [
                PillChip(
                  label: {'popular': 'Sort: Popular', 'low': 'Price: Low → High', 'high': 'Price: High → Low'}[_sort]!,
                  on: _sort != 'popular',
                  icon: Icons.keyboard_arrow_down,
                  onTap: _pickSort,
                ),
                PillChip(label: 'Under ₹149', on: _under, onTap: () => setState(() => _under = !_under)),
                PillChip(label: '🔥 Bestseller', on: _best, onTap: () => setState(() => _best = !_best)),
                PillChip(label: '🟢 Pure veg', on: s.vegOnly, onTap: s.toggleVeg),
              ],
            ),
          ),
        ),
        if (list.isEmpty)
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 20), child: EmptyView(emoji: '🍽️', title: 'Nothing here yet', subtitle: 'Try another filter')))
        else
          SliverList.builder(
            itemCount: list.length,
            itemBuilder: (_, i) => FoodTile(key: ValueKey('h${list[i].id}'), item: list[i], emoji: emojiOf[list[i].categoryId] ?? '🍽️', index: i),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ]),
    );
  }

  Future<void> _pickSort() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Sort by', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          for (final (k, l) in [('popular', 'Popularity'), ('low', 'Price: Low to High'), ('high', 'Price: High to Low')])
            ListTile(
              title: Text(l, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Icon(_sort == k ? Icons.radio_button_checked : Icons.radio_button_off, color: _sort == k ? Theme.of(context).colorScheme.primary : Colors.black26),
              onTap: () => Navigator.pop(c, k),
            ),
          const SizedBox(height: 10),
        ]),
      ),
    );
    if (v != null && mounted) setState(() => _sort = v);
  }
}
