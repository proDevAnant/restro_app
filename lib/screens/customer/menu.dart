import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import '../../widgets/home_widgets.dart';
import 'food_tile.dart';

class MenuTab extends StatefulWidget {
  const MenuTab({super.key});
  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<MenuTab> {
  String _q = '';
  String _sort = 'menu';
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (s.focusSearch && s.tab == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focus.requestFocus();
        s.focusSearch = false;
      });
    }
    final cat = s.menuCategory;
    final f = s.menuFilter;
    final q = _q.toLowerCase();
    var list = s.visibleItems.where((i) {
      if (cat != null && i.categoryId != cat) return false;
      if (f == 'offers' && !(i.mrp > i.price)) return false;
      if (f == 'under149' && i.startPrice > 149) return false;
      if (f == 'bestseller' && !(i.popular || i.recommended)) return false;
      if (f == 'special' && !i.special) return false;
      if (q.isNotEmpty && !i.name.toLowerCase().contains(q) && !i.description.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    if (_sort == 'low') list.sort((a, b) => a.startPrice.compareTo(b.startPrice));
    if (_sort == 'high') list.sort((a, b) => b.startPrice.compareTo(a.startPrice));

    final rows = <Widget>[];
    var idx = 0;
    if (_sort != 'menu') {
      final emojiOf = {for (final c in s.categories) c.id: c.icon};
      for (final it in list) {
        rows.add(FoodTile(key: ValueKey('m${it.id}'), item: it, emoji: emojiOf[it.categoryId] ?? '🍽️', index: idx++));
      }
    } else {
      for (final c in s.categories) {
        final its = list.where((i) => i.categoryId == c.id).toList();
        if (its.isEmpty) continue;
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Row(children: [
            Text(c.icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            Expanded(child: Text(c.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
              decoration: BoxDecoration(color: fade(cs.primary, .12), borderRadius: BorderRadius.circular(10)),
              child: Text('${its.length}', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
            ),
          ]),
        ));
        for (final it in its) {
          rows.add(FoodTile(key: ValueKey('m${it.id}'), item: it, emoji: c.icon, index: idx++));
        }
      }
    }

    final filterLabel = const {'offers': 'On offer', 'under149': 'Under ₹149', 'bestseller': 'Bestseller', 'special': "Today's special"};

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            floating: true,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            title: const Text('Menu', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24)),
            actions: const [Padding(padding: EdgeInsets.only(right: 12), child: SizedBox(height: 46, child: VegSwitch()))],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(178),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: TextField(
                    controller: _search,
                    focusNode: _focus,
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: field('Search dishes…', icon: Icons.search).copyWith(
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      suffixIcon: _q.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() {
                                _search.clear();
                                _q = '';
                              }),
                            ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    children: [
                      _allBubble(cat == null, () => s.goTab(1, filter: f), cs.primary),
                      for (final c in s.categories)
                        CategoryBubble(cat: c, image: s.categoryImage(c.id), size: 60, selected: cat == c.id, onTap: () => s.goTab(1, category: c.id, filter: f)),
                    ],
                  ),
                ),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 2, 8, 6),
                    children: [
                      PillChip(
                        label: const {'menu': 'Sort', 'low': 'Price ↑', 'high': 'Price ↓'}[_sort]!,
                        on: _sort != 'menu',
                        icon: Icons.swap_vert,
                        onTap: () => setState(() => _sort = _sort == 'menu' ? 'low' : (_sort == 'low' ? 'high' : 'menu')),
                      ),
                      for (final e in filterLabel.entries)
                        PillChip(label: e.value, on: f == e.key, onTap: () => s.goTab(1, category: cat, filter: f == e.key ? '' : e.key)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
        body: RefreshIndicator(
          onRefresh: s.loadMenu,
          child: list.isEmpty
              ? ListView(children: const [SizedBox(height: 60), EmptyView(emoji: '🔍', title: 'No dishes found', subtitle: 'Try another search, category or filter')])
              : ListView(padding: const EdgeInsets.only(bottom: 100, top: 4), children: rows),
        ),
      ),
    );
  }

  Widget _allBubble(bool on, VoidCallback tap, Color c) => InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(40),
        child: SizedBox(
          width: 76,
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? c : kCream,
                boxShadow: [BoxShadow(color: fade(Colors.black, .08), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              alignment: Alignment.center,
              child: Icon(Icons.grid_view_rounded, color: on ? Colors.white : c),
            ),
            const SizedBox(height: 6),
            Text('All', style: TextStyle(fontWeight: on ? FontWeight.w900 : FontWeight.w600, color: on ? c : Colors.black87)),
          ]),
        ),
      );
}
