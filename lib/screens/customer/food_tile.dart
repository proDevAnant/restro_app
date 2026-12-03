import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

/// Opens the size / add-on chooser for customisable items
Future<void> openItemSheet(BuildContext context, FoodItem item) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ItemSheet(item: item),
  );
}

/// Add an item from a list: simple items go straight to the cart, others open the sheet
void quickAdd(BuildContext context, FoodItem item) {
  if (item.customizable) {
    openItemSheet(context, item);
  } else {
    context.read<AppState>().bumpSimple(item, 1);
    toast(context, '${item.name} added to cart');
  }
}

/// Swiggy-style horizontal food row: details on the left, photo + ADD on the right
class FoodTile extends StatelessWidget {
  final FoodItem item;
  final String emoji;
  final int index;
  const FoodTile({super.key, required this.item, this.emoji = '🍽️', this.index = 0});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final qty = s.qtyOf(item.id);
    final discounted = item.price < item.mrp;
    return FadeIn(
      index: index,
      child: Opacity(
        opacity: item.available ? 1 : .55,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: fade(Colors.black, .05), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VegMark(item.veg),
                  if (item.special) ...[const SizedBox(width: 6), _tag('⭐ Special', const Color(0xFF171717), const Color(0xFFFFD29E))],
                  if (!item.special && item.popular) ...[const SizedBox(width: 6), _tag('🔥 Bestseller', const Color(0xFFFFF0E3), const Color(0xFFC2570C))],
                ]),
                const SizedBox(height: 6),
                Text(item.name, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Row(children: [
                  Text(item.variants.isNotEmpty ? 'from ${money(item.startPrice)}' : money(item.price), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (discounted && item.variants.isEmpty) ...[
                    const SizedBox(width: 6),
                    Text(money(item.mrp), style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.black38, fontSize: 13)),
                  ],
                ]),
                const SizedBox(height: 6),
                Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 13, height: 1.35)),
              ]),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 120,
              height: 132,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                FoodImage(url: item.image, width: 120, height: 110, emoji: emoji),
                Positioned(
                  bottom: 0,
                  child: !item.available
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                          child: const Text('Sold out', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: (qty > 0 && !item.customizable)
                              ? QtyStepper(key: const ValueKey('q'), qty: qty, onAdd: () => s.bumpSimple(item, 1), onRemove: () => s.bumpSimple(item, -1))
                              : AddButton(key: const ValueKey('a'), label: qty > 0 ? 'ADD +$qty' : 'ADD', onTap: () => quickAdd(context, item)),
                        ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tag(String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

class ItemSheet extends StatefulWidget {
  final FoodItem item;
  const ItemSheet({super.key, required this.item});
  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  Option? _variant;
  final Set<int> _addons = {};
  int _qty = 1;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.item.variants.isNotEmpty) _variant = widget.item.variants.first;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  double get _unit => (_variant?.price ?? widget.item.price) + widget.item.addons.where((a) => _addons.contains(a.id)).fold<double>(0, (s, a) => s + a.price);

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final cs = Theme.of(context).colorScheme;
    return DraggableScrollableSheet(
      initialChildSize: .8,
      minChildSize: .5,
      maxChildSize: .95,
      builder: (_, ctrl) => Container(
        decoration: const BoxDecoration(color: Color(0xFFF8F5F1), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(children: [
          Expanded(
            child: ListView(controller: ctrl, padding: EdgeInsets.zero, children: [
              Stack(children: [
                FoodImage(url: it.image, height: 220, width: double.infinity, radius: 28),
                Positioned(
                  right: 12,
                  top: 12,
                  child: CircleAvatar(backgroundColor: Colors.white, child: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [VegMark(it.veg), const SizedBox(width: 8), Expanded(child: Text(it.name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)))]),
                  const SizedBox(height: 6),
                  Text(it.description, style: const TextStyle(color: Colors.black54)),
                ]),
              ),
              if (it.variants.isNotEmpty) _group('Choose size', it.variants.map((v) => _optTile(v.name, money(v.price), _variant?.id == v.id, () => setState(() => _variant = v), radio: true)).toList()),
              if (it.addons.isNotEmpty)
                _group('Add-ons', it.addons.map((a) => _optTile(a.name, '+${money(a.price)}', _addons.contains(a.id), () => setState(() => _addons.contains(a.id) ? _addons.remove(a.id) : _addons.add(a.id)))).toList()),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: TextField(controller: _note, maxLength: 200, decoration: field('Cooking instructions (optional)', icon: Icons.edit_note)),
              ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: fade(Colors.black, .08), blurRadius: 16, offset: const Offset(0, -4))]),
              child: Row(children: [
                QtyStepper(qty: _qty, onAdd: () => setState(() => _qty = (_qty + 1).clamp(1, 50)), onRemove: () => setState(() => _qty = (_qty - 1).clamp(1, 50))),
                const SizedBox(width: 14),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: cs.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () {
                      context.read<AppState>().addToCart(CartLine(
                            item: it,
                            variant: _variant,
                            addons: it.addons.where((a) => _addons.contains(a.id)).toList(),
                            note: _note.text.trim(),
                            qty: _qty,
                          ));
                      toast(context, '${it.name} added to cart');
                      Navigator.pop(context);
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text('Add item  ·  ${money(_unit * _qty)}', key: ValueKey(_unit * _qty), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _group(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), const SizedBox(height: 6), ...children]),
      );

  Widget _optTile(String name, String price, bool on, VoidCallback tap, {bool radio = false}) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(child: Text(name, style: const TextStyle(fontSize: 15))),
          Text(price, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: on ? cs.primary : Colors.transparent,
              shape: radio ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: radio ? null : BorderRadius.circular(6),
              border: Border.all(color: on ? cs.primary : Colors.black26, width: 2),
            ),
            child: on ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
          ),
        ]),
      ),
    );
  }
}
