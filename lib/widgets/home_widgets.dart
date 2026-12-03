import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../screens/customer/food_tile.dart';
import '../state.dart';
import '../util.dart';
import 'common.dart';

/// Search box hint that rolls through dish names: Search for 'Biryani' → 'Pizza' → …
class RotatingSearchBox extends StatefulWidget {
  final List<String> words;
  final VoidCallback onTap;
  const RotatingSearchBox({super.key, required this.words, required this.onTap});
  @override
  State<RotatingSearchBox> createState() => _RotatingSearchBoxState();
}

class _RotatingSearchBoxState extends State<RotatingSearchBox> {
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 2400), (_) {
      if (mounted && widget.words.length > 1) setState(() => _i = (_i + 1) % widget.words.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.words.isEmpty ? 'dishes' : widget.words[_i % widget.words.length];
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: widget.onTap,
        child: SizedBox(
          height: 56,
          child: Row(children: [
            const SizedBox(width: 16),
            const Icon(Icons.search, size: 26, color: Colors.black54),
            const SizedBox(width: 10),
            const Text('Search for ', style: TextStyle(fontSize: 16, color: Colors.black54)),
            Expanded(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  transitionBuilder: (c, a) => SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
                    child: FadeTransition(opacity: a, child: c),
                  ),
                  layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, if (cur != null) cur]),
                  child: Text("'$word'", key: ValueKey(word), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, color: Colors.black54, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
            Container(width: 1, height: 26, color: Colors.black12),
            const SizedBox(width: 12),
            Icon(Icons.tune, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
          ]),
        ),
      ),
    );
  }
}

/// White "VEG" box with an animated switch – filters the whole app.
class VegSwitch extends StatelessWidget {
  const VegSwitch({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return GestureDetector(
      onTap: () {
        s.toggleVeg();
        toast(context, s.vegOnly ? 'Showing only veg dishes 🟢' : 'Showing all dishes');
      },
      child: Container(
        width: 64,
        height: 56,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('VEG', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, letterSpacing: .5)),
          const SizedBox(height: 4),
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            width: 34,
            height: 16,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: s.vegOnly ? fade(kGreen, .25) : Colors.black12, borderRadius: BorderRadius.circular(10)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              alignment: s.vegOnly ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3), border: Border.all(color: kGreen, width: 1.5)),
                alignment: Alignment.center,
                child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: kGreen, shape: BoxShape.circle)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One slide of the promo carousel
class PromoSlide {
  final String title, subtitle, cta, emoji;
  final List<Color> colors;
  final Color textColor;
  final VoidCallback onTap;
  const PromoSlide({required this.title, required this.subtitle, required this.cta, required this.emoji, required this.colors, required this.onTap, this.textColor = Colors.white});
}

/// Auto-sliding promo banner with scale effect + animated dots
class PromoCarousel extends StatefulWidget {
  final List<PromoSlide> slides;
  final double height;
  const PromoCarousel({super.key, required this.slides, this.height = 168});
  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final _pc = PageController(viewportFraction: .9);
  Timer? _t;
  double _page = 0;

  @override
  void initState() {
    super.initState();
    _pc.addListener(() => setState(() => _page = _pc.page ?? 0));
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pc.hasClients || widget.slides.length < 2) return;
      final next = ((_pc.page ?? 0).round() + 1) % widget.slides.length;
      _pc.animateToPage(next, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.slides.length;
    if (n == 0) return const SizedBox.shrink();
    return Column(children: [
      SizedBox(
        height: widget.height,
        child: PageView.builder(
          controller: _pc,
          itemCount: n,
          itemBuilder: (_, i) {
            final d = (_page - i).abs().clamp(0.0, 1.0);
            final sl = widget.slides[i];
            return Transform.scale(
              scale: 1 - d * .07,
              child: GestureDetector(
                onTap: sl.onTap,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: sl.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: fade(sl.colors.first, .35), blurRadius: 18, offset: const Offset(0, 8))],
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(sl.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: sl.textColor, fontSize: 25, fontWeight: FontWeight.w900, height: 1.05, letterSpacing: -.5)),
                        const SizedBox(height: 6),
                        Text(sl.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: fade(sl.textColor, .85), fontSize: 13.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(color: sl.textColor == Colors.white ? Colors.white : kDark, borderRadius: BorderRadius.circular(20)),
                          child: Text(sl.cta, style: TextStyle(color: sl.textColor == Colors.white ? sl.colors.first : Colors.white, fontWeight: FontWeight.w900, fontSize: 12.5)),
                        ),
                      ]),
                    ),
                    _Floaty(child: Text(sl.emoji, style: const TextStyle(fontSize: 72))),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < n; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: (_page.round() == i) ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(color: (_page.round() == i) ? Colors.white : fade(Colors.white, .45), borderRadius: BorderRadius.circular(4)),
          ),
      ]),
    ]);
  }
}

/// Gentle up-down floating animation
class _Floaty extends StatefulWidget {
  final Widget child;
  const _Floaty({required this.child});
  @override
  State<_Floaty> createState() => _FloatyState();
}

class _FloatyState extends State<_Floaty> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, c) => Transform.translate(offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)), child: Transform.rotate(angle: .08 * _c.value, child: c)),
        child: widget.child,
      );
}

/// Green-style deal tile inside the header
class DealTile extends StatelessWidget {
  final String title, big, emoji;
  final VoidCallback onTap;
  const DealTile({super.key, required this.title, required this.big, required this.emoji, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: fade(Colors.white, .16),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            height: 112,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: fade(Colors.white, .25))),
            child: Stack(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, height: 1.15)),
                const Spacer(),
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(Icons.arrow_forward, size: 18, color: Theme.of(context).colorScheme.primary),
                ),
              ]),
              Positioned(
                right: -4,
                bottom: -4,
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(emoji, style: const TextStyle(fontSize: 34)),
                  Text(big, style: const TextStyle(color: Color(0xFFFFE37A), fontWeight: FontWeight.w900, fontSize: 22, height: 1)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Big photo card with dark gradient and price text (Top picks)
class TopPickCard extends StatelessWidget {
  final FoodItem item;
  final String emoji;
  const TopPickCard({super.key, required this.item, this.emoji = '🍽️'});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final fav = s.favs.contains(item.id);
    final off = item.mrp - item.price;
    return SizedBox(
      width: 160,
      child: GestureDetector(
        onTap: () => quickAdd(context, item),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 176,
            child: Stack(children: [
              Positioned.fill(child: FoodImage(url: item.image, radius: 22, emoji: emoji, height: 176)),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [.45, 1], colors: [Colors.transparent, fade(Colors.black, .8)]),
                  ),
                ),
              ),
              if (item.special || item.popular)
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: Text(item.special ? '⭐ Special' : '🔥 Bestseller', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
              Positioned(
                right: 6,
                top: 4,
                child: IconButton(
                  onPressed: () => s.toggleFav(item.id),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                    child: Icon(fav ? Icons.favorite : Icons.favorite_border, key: ValueKey(fav), color: fav ? const Color(0xFFFF4D6D) : Colors.white, size: 26),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (off > 0)
                    Text('${money(off)} OFF', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1))
                  else
                    Text(item.variants.isNotEmpty ? 'FROM ${money(item.startPrice)}' : 'AT ${money(item.price)}',
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1)),
                  if (off > 0) Text('NOW ${money(item.price)}', style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            VegMark(item.veg, size: 13),
            const SizedBox(width: 6),
            Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          ]),
          Text(item.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black45, fontSize: 12.5)),
        ]),
      ),
    );
  }
}

/// Small product card with "+" on the photo and a highlighted price (value meals row)
class MiniFoodCard extends StatelessWidget {
  final FoodItem item;
  final String emoji;
  const MiniFoodCard({super.key, required this.item, this.emoji = '🍽️'});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final qty = s.qtyOf(item.id);
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 128,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 128,
          height: 128,
          child: Stack(children: [
            Positioned.fill(child: FoodImage(url: item.image, radius: 18, emoji: emoji, height: 128)),
            Positioned(
              right: 8,
              bottom: 8,
              child: _BouncyAdd(
                qty: qty,
                color: cs.primary,
                onTap: () => quickAdd(context, item),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: VegMark(item.veg, size: 12)),
          const SizedBox(width: 5),
          Expanded(child: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.2))),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          if (item.mrp > item.price) ...[
            Text(money(item.mrp), style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.black38, fontSize: 12.5)),
            const SizedBox(width: 5),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: const Color(0xFFFFE37A), borderRadius: BorderRadius.circular(5)),
            child: Text(money(item.startPrice), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
          ),
        ]),
      ]),
    );
  }
}

class _BouncyAdd extends StatefulWidget {
  final int qty;
  final Color color;
  final VoidCallback onTap;
  const _BouncyAdd({required this.qty, required this.color, required this.onTap});
  @override
  State<_BouncyAdd> createState() => _BouncyAddState();
}

class _BouncyAddState extends State<_BouncyAdd> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: TweenSequence<double>([
        TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 40),
        TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 60),
      ]).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut)),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        elevation: 3,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            _c.forward(from: 0);
            widget.onTap();
          },
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: widget.qty > 0
                  ? Text('${widget.qty}', style: TextStyle(color: widget.color, fontWeight: FontWeight.w900, fontSize: 16))
                  : Icon(Icons.add, color: widget.color, size: 26),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round photo category bubble
class CategoryBubble extends StatelessWidget {
  final MenuCategory cat;
  final String? image;
  final VoidCallback onTap;
  final bool selected;
  final double size;
  const CategoryBubble({super.key, required this.cat, required this.image, required this.onTap, this.selected = false, this.size = 74});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(size),
      onTap: onTap,
      child: SizedBox(
        width: size + 16,
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? cs.primary : Colors.transparent, width: 2.5),
              boxShadow: [BoxShadow(color: fade(Colors.black, selected ? .18 : .08), blurRadius: 12, offset: const Offset(0, 5))],
              color: Colors.white,
            ),
            child: ClipOval(
              child: (image ?? '').isNotEmpty
                  ? FoodImage(url: image, radius: size, emoji: cat.icon, width: size, height: size)
                  : Container(color: kCream, alignment: Alignment.center, child: Text(cat.icon, style: TextStyle(fontSize: size * .42))),
            ),
          ),
          const SizedBox(height: 6),
          Text(cat.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w900 : FontWeight.w600, color: selected ? cs.primary : Colors.black87)),
        ]),
      ),
    );
  }
}

/// Rounded pill chip used for filters / sort
class PillChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  const PillChip({super.key, required this.label, required this.on, required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: on ? fade(cs.primary, .1) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? cs.primary : Colors.black12, width: on ? 1.6 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? cs.primary : Colors.black87)),
              if (icon != null) ...[const SizedBox(width: 6), Icon(icon, size: 18, color: on ? cs.primary : Colors.black54)],
              if (on && icon == null) ...[const SizedBox(width: 4), Icon(Icons.close, size: 15, color: cs.primary)],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Animated bottom navigation bar with a sliding highlight
class FancyBottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, IconData, String)> items;
  final int badgeIndex;
  final int badge;
  const FancyBottomBar({super.key, required this.index, required this.onTap, required this.items, this.badgeIndex = -1, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: fade(Colors.black, .08), blurRadius: 16, offset: const Offset(0, -4))]),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Stack(clipBehavior: Clip.none, children: [
                      AnimatedScale(
                        scale: index == i ? 1.18 : 1,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        child: Icon(index == i ? items[i].$2 : items[i].$1, color: index == i ? cs.primary : Colors.black45, size: 27),
                      ),
                      if (i == badgeIndex && badge > 0)
                        Positioned(
                          right: -10,
                          top: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
                            child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    Text(items[i].$3, style: TextStyle(fontSize: 12, fontWeight: index == i ? FontWeight.w800 : FontWeight.w500, color: index == i ? cs.primary : Colors.black54)),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.only(top: 3),
                      width: index == i ? 18 : 0,
                      height: 3,
                      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(2)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
