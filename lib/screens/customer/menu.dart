import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import 'food_tile.dart';

class MenuTab extends StatefulWidget {
  const MenuTab({super.key});
  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<MenuTab> {
  String _q = '';
  bool _vegOnly = false;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final cat = s.menuCategory;
    final q = _q.toLowerCase();
    final list = s.items.where((i) {
      if (cat != null && i.categoryId != cat) return false;
      if (_vegOnly && !i.veg) return false;
      if (q.isNotEmpty && !i.name.toLowerCase().contains(q) && !i.description.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    // group by category, keeping menu order
    final rows = <Widget>[];
    var idx = 0;
    for (final c in s.categories) {
      final its = list.where((i) => i.categoryId == c.id).toList();
      if (its.isEmpty) continue;
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
        child: Text('${c.icon}  ${c.name}  (${its.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      ));
      for (final it in its) {
        rows.add(FoodTile(key: ValueKey('m${it.id}'), item: it, emoji: c.icon, index: idx++));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(118),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: field('Search dishes…', icon: Icons.search).copyWith(
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      suffixIcon: _q.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _search.clear(); _q = ''; })),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilterChip(
                  avatar: const VegMark(true, size: 14),
                  label: const Text('Veg'),
                  selected: _vegOnly,
                  showCheckmark: false,
                  selectedColor: fade(kGreen, .15),
                  onSelected: (v) => setState(() => _vegOnly = v),
                ),
              ]),
            ),
            SizedBox(
              height: 50,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                children: [
                  _catChip('✨ All', cat == null, () => s.goTab(1), cs.primary),
                  for (final c in s.categories) _catChip('${c.icon} ${c.name}', cat == c.id, () => s.goTab(1, category: c.id), cs.primary),
                ],
              ),
            ),
          ]),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: s.loadMenu,
        child: list.isEmpty
            ? ListView(children: const [SizedBox(height: 60), EmptyView(emoji: '🔍', title: 'No dishes found', subtitle: 'Try another search or category')])
            : ListView(padding: const EdgeInsets.only(bottom: 100), children: rows),
      ),
    );
  }

  Widget _catChip(String label, bool on, VoidCallback tap, Color c) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: on ? c : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? c : Colors.black12),
            boxShadow: on ? [BoxShadow(color: fade(c, .35), blurRadius: 10, offset: const Offset(0, 4))] : [],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: tap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(label, style: TextStyle(color: on ? Colors.white : Colors.black87, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
}
