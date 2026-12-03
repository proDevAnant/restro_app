import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import 'address.dart';
import 'order_track.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  String _type = 'delivery';
  String? _pay;
  Map<String, dynamic>? _addr;
  List<Map<String, dynamic>> _addresses = [];
  String _coupon = '';
  Map<String, dynamic>? _quote;
  bool _quoting = false, _placing = false;
  Timer? _debounce;
  final _couponCtl = TextEditingController(), _note = TextEditingController(), _table = TextEditingController();

  AppState get s => context.read<AppState>();

  List<String> _typesOf(AppState st) => ((st.restaurant['order_types'] as List?) ?? const []).map((e) => e.toString()).toList();
  List<String> _methodsOf(AppState st, String t) => (((st.restaurant['payment_methods'] as Map?)?[t] as List?) ?? const []).map((e) => e.toString()).toList();
  List<String> get _types => _typesOf(s);
  List<String> _methods(String t) => _methodsOf(s, t);

  @override
  void initState() {
    super.initState();
    final types = _types;
    if (types.isNotEmpty) _type = types.contains('delivery') ? 'delivery' : types.first;
    final m = _methods(_type);
    _pay = m.isNotEmpty ? m.first : null;
    _loadAddresses();
    _requote();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _couponCtl.dispose();
    _note.dispose();
    _table.dispose();
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    try {
      final r = await s.api.get('addresses');
      if (!mounted) return;
      setState(() {
        _addresses = mapList(r['addresses']);
        _addr ??= _addresses.isNotEmpty ? _addresses.first : null;
      });
      _requote();
    } catch (_) {}
  }

  void _requote() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _doQuote);
  }

  Future<void> _doQuote() async {
    if (!mounted || s.cart.isEmpty) return;
    setState(() => _quoting = true);
    try {
      final r = await s.api.post('quote', {
        'items': s.cart.map((l) => l.toJson()).toList(),
        'order_type': _type,
        'pincode': _type == 'delivery' ? (_addr?['pincode'] ?? '') : '',
        'coupon': _coupon,
      });
      if (!mounted) return;
      setState(() => _quote = r);
      if (_coupon.isNotEmpty && r['coupon_error'] != null) {
        toast(context, r['coupon_error'].toString(), error: true);
        setState(() => _coupon = '');
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _place() async {
    if (_type == 'delivery' && _addr == null) {
      toast(context, 'Please add a delivery address', error: true);
      return;
    }
    if (_pay == null) {
      toast(context, 'Please choose a payment method', error: true);
      return;
    }
    setState(() => _placing = true);
    try {
      final a = _addr ?? const <String, dynamic>{};
      final r = await s.api.post('orders', {
        'items': s.cart.map((l) => l.toJson()).toList(),
        'order_type': _type,
        'payment_method': _pay,
        'coupon': _coupon,
        'instructions': _note.text.trim(),
        'table_no': _table.text.trim(),
        if (_type == 'delivery') ...{
          'address': a['address'],
          'landmark': a['landmark'],
          'city': a['city'],
          'pincode': a['pincode'],
          'lat': a['lat'],
          'lng': a['lng'],
        },
      });
      if (!mounted) return;
      s.clearCart();
      final order = Map<String, dynamic>.from(r['order'] as Map);
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OrderSuccess(order: order, whatsappLink: r['whatsapp_link']?.toString())));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (st.cart.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart')),
        body: EmptyView(
          emoji: '🛒',
          title: 'Your cart is empty',
          subtitle: 'Add something delicious from the menu',
          action: FilledButton(
            onPressed: () {
              st.goTab(1);
              Navigator.pop(context);
            },
            child: const Text('Browse menu'),
          ),
        ),
      );
    }
    final q = _quote;
    final errors = q == null ? <String>[] : ((q['errors'] as List?) ?? const []).map((e) => e.toString()).toList();
    final methods = _methodsOf(st, _type);
    final canPlace = st.isOpen && errors.isEmpty && q != null && !_quoting;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
        if (!st.isOpen)
          InfoCard(color: const Color(0xFFFFF4E0), child: Text('⏰ Restaurant is closed now. Ordering opens at ${st.restaurant['opening_time']}.', style: const TextStyle(fontWeight: FontWeight.w600))),
        // ---- items ----
        InfoCard(
          child: Column(children: [
            for (final l in st.cart) _line(l, st),
            const Divider(height: 22),
            InkWell(
              onTap: () {
                st.goTab(1);
                Navigator.pop(context);
              },
              child: Row(children: [Icon(Icons.add_circle_outline, color: cs.primary), const SizedBox(width: 8), Text('Add more items', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700))]),
            ),
          ]),
        ),
        // ---- order type ----
        _title('How do you want it?'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Row(children: [
            for (final t in _typesOf(st))
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _selectTile(
                    on: _type == t,
                    onTap: () {
                      setState(() {
                        _type = t;
                        final m = _methodsOf(st, t);
                        if (!m.contains(_pay)) _pay = m.isNotEmpty ? m.first : null;
                      });
                      _requote();
                    },
                    child: Column(children: [Icon(typeIcon(t), color: _type == t ? cs.primary : Colors.black54), const SizedBox(height: 4), Text(typeLabel(t).split(' /').first, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))]),
                  ),
                ),
              ),
          ]),
        ),
        // ---- address / table ----
        if (_type == 'delivery')
          InfoCard(
            child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(color: fade(cs.primary, .12), borderRadius: BorderRadius.circular(12)), child: Icon(Icons.location_on, color: cs.primary)),
              const SizedBox(width: 12),
              Expanded(
                child: _addr == null
                    ? const Text('Add delivery address', style: TextStyle(fontWeight: FontWeight.w700))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Deliver to ${_addr!['label']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${_addr!['address']}, ${_addr!['city']} - ${_addr!['pincode']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 13)),
                      ]),
              ),
              TextButton(
                onPressed: () async {
                  final picked = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => const AddressBook(pick: true)));
                  if (picked != null && mounted) {
                    setState(() => _addr = picked);
                    _requote();
                    _loadAddresses();
                  }
                },
                child: Text(_addr == null ? 'ADD' : 'CHANGE'),
              ),
            ]),
          ),
        if (_type == 'dinein')
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: TextField(controller: _table, decoration: field('Table number (optional)', icon: Icons.table_restaurant))),
        // ---- payment ----
        _title('Payment method'),
        InfoCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: methods.isEmpty
              ? const Padding(padding: EdgeInsets.all(10), child: Text('No payment method available for this order type.'))
              : Column(children: [
                  for (final m in methods)
                    ListTile(
                      onTap: () => setState(() => _pay = m),
                      leading: Text(m == 'upi' ? '📱' : '💵', style: const TextStyle(fontSize: 24)),
                      title: Text(payLabel(m), style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: m == 'upi' ? const Text('Pay with any UPI app after placing the order') : null,
                      trailing: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(_pay == m ? Icons.radio_button_checked : Icons.radio_button_off, key: ValueKey(_pay == m), color: _pay == m ? cs.primary : Colors.black26),
                      ),
                    ),
                ]),
        ),
        // ---- coupon & note ----
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: _coupon.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: fade(kGreen, .1), borderRadius: BorderRadius.circular(14), border: Border.all(color: fade(kGreen, .4))),
                  child: Row(children: [
                    const Text('🎉', style: TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(child: Text('$_coupon applied – you save ${money(toD(q?['discount']))}', style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700))),
                    TextButton(onPressed: () { setState(() => _coupon = ''); _requote(); }, child: const Text('Remove')),
                  ]),
                )
              : Row(children: [
                  Expanded(child: TextField(controller: _couponCtl, textCapitalization: TextCapitalization.characters, decoration: field('Coupon code', icon: Icons.local_offer_outlined))),
                  const SizedBox(width: 10),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(minimumSize: const Size(80, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () {
                      final c = _couponCtl.text.trim().toUpperCase();
                      if (c.isEmpty) return;
                      setState(() => _coupon = c);
                      _requote();
                    },
                    child: const Text('APPLY'),
                  ),
                ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: TextField(controller: _note, maxLength: 300, decoration: field('Instructions for restaurant (optional)', icon: Icons.edit_note))),
        // ---- bill ----
        _title('Bill details'),
        InfoCard(
          child: q == null
              ? const Center(child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator()))
              : AnimatedOpacity(
                  opacity: _quoting ? .5 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Column(children: [
                    _bill('Item total', money(toD(q['subtotal']))),
                    if (toD(q['discount']) > 0) _bill('Coupon discount', '−${money(toD(q['discount']))}', color: kGreen),
                    if (_type == 'delivery') _bill('Delivery fee', q['needs_pincode'] == true ? 'Add address' : (toD(q['delivery_charge']) == 0 ? 'FREE' : money(toD(q['delivery_charge'])))),
                    if (toD(q['tax']) > 0) _bill('Taxes (${q['tax_label']})', money(toD(q['tax']))),
                    const Divider(height: 20),
                    _bill('To pay', money(toD(q['total'])), bold: true),
                    for (final e in errors)
                      Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [const Icon(Icons.info_outline, color: kRed, size: 18), const SizedBox(width: 6), Expanded(child: Text(e, style: const TextStyle(color: kRed)))])),
                  ]),
                ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: BigButton(
            label: q == null ? 'Calculating…' : 'Place order  ·  ${money(toD(q['total']))}',
            loading: _placing,
            onTap: canPlace ? _place : null,
            icon: Icons.check_circle,
          ),
        ),
      ),
    );
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 10), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));

  Widget _line(CartLine l, AppState st) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          VegMark(l.item.veg, size: 13),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (l.details.isNotEmpty) Text(l.details, style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ]),
          ),
          QtyStepper(
            compact: true,
            qty: l.qty,
            onAdd: () {
              st.setQty(l, l.qty + 1);
              _requote();
            },
            onRemove: () {
              st.setQty(l, l.qty - 1);
              _requote();
            },
          ),
          SizedBox(width: 74, child: Text(money(l.total), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _bill(String a, String b, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w500, fontSize: bold ? 17 : 14))),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600, fontSize: bold ? 17 : 14, color: color)),
        ]),
      );

  Widget _selectTile({required bool on, required VoidCallback onTap, required Widget child}) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: on ? fade(cs.primary, .08) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on ? cs.primary : Colors.black12, width: on ? 2 : 1),
      ),
      child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6), child: child)),
    );
  }
}

/// Animated "order placed" screen
class OrderSuccess extends StatelessWidget {
  final Map<String, dynamic> order;
  final String? whatsappLink;
  const OrderSuccess({super.key, required this.order, this.whatsappLink});

  @override
  Widget build(BuildContext context) {
    final otp = order['delivery_otp'];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, v, c) => Transform.scale(scale: v, child: c),
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: kGreen, shape: BoxShape.circle, boxShadow: [BoxShadow(color: fade(kGreen, .4), blurRadius: 30, spreadRadius: 6)]),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 76),
              ),
            ),
            const SizedBox(height: 26),
            const FadeIn(index: 2, child: Text('Order placed!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
            const SizedBox(height: 8),
            FadeIn(index: 3, child: Text('Order #${order['order_no']} · ${money(toD(order['total']))}', style: const TextStyle(fontSize: 16, color: Colors.black54))),
            if (otp != null) ...[
              const SizedBox(height: 18),
              FadeIn(
                index: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(color: kCream, borderRadius: BorderRadius.circular(16)),
                  child: Text('Delivery OTP: $otp  (share only with the delivery partner)', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
            const Spacer(),
            BigButton(
              label: 'Track order',
              icon: Icons.delivery_dining,
              onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OrderTrack(orderNo: order['order_no'].toString()))),
            ),
            if (whatsappLink != null) ...[
              const SizedBox(height: 10),
              BigButton(label: 'Also send on WhatsApp', icon: Icons.chat, color: const Color(0xFF25D366), onTap: () => openLink(context, whatsappLink!)),
            ],
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to home')),
          ]),
        ),
      ),
    );
  }
}
