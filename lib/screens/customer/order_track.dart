import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../config.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import 'cart.dart';

/// Live order tracking – refreshes every 10 seconds while the order is active.
class OrderTrack extends StatefulWidget {
  final String orderNo;
  const OrderTrack({super.key, required this.orderNo});
  @override
  State<OrderTrack> createState() => _OrderTrackState();
}

class _OrderTrackState extends State<OrderTrack> {
  Map<String, dynamic>? _o;
  String? _error;
  Timer? _timer;
  final _map = MapController();
  final _utr = TextEditingController();
  bool _busy = false;

  bool get _active => _o != null && !['delivered', 'cancelled'].contains(_o!['status']);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_active) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _utr.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final r = await context.read<AppState>().api.get('orders/${widget.orderNo}');
      if (!mounted) return;
      final o = Map<String, dynamic>.from(r['order'] as Map);
      final changed = _o != null && _o!['status'] != o['status'];
      setState(() { _o = o; _error = null; });
      if (changed) {
        HapticFeedback.mediumImpact();
        toast(context, '🔔 ${statusLabel(o['status'].toString())}');
      }
      final rd = o['rider'];
      if (rd is Map && rd['lat'] != null) {
        try {
          _map.move(LatLng(toD(rd['lat']), toD(rd['lng'])), 15);
        } catch (_) {}
      }
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.message);
    }
  }

  Future<void> _post(String path, [Map<String, dynamic>? body]) async {
    setState(() => _busy = true);
    try {
      final r = await context.read<AppState>().api.post('orders/${widget.orderNo}/$path', body);
      if (mounted) setState(() => _o = Map<String, dynamic>.from(r['order'] as Map));
      if (mounted) toast(context, path == 'cancel' ? 'Order cancelled' : 'Payment reference sent. The restaurant will verify it.');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(title: Text('Order #${widget.orderNo}', style: const TextStyle(fontWeight: FontWeight.w900))),
      body: o == null
          ? (_error != null
              ? EmptyView(emoji: '📡', title: 'Could not load order', subtitle: _error!, action: FilledButton(onPressed: _load, child: const Text('Retry')))
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.only(top: 10, bottom: 30), children: [
                if (o['order_type'] == 'delivery' && _active) _mapCard(o),
                _statusCard(o),
                if (o['delivery_otp'] != null && _active) _otpCard(o),
                if (o['rider'] is Map) _riderCard(Map<String, dynamic>.from(o['rider'] as Map), o),
                if (o['upi'] is Map && o['payment_status'] == 'pending' && o['status'] != 'cancelled') _upiCard(Map<String, dynamic>.from(o['upi'] as Map), o),
                _itemsCard(o),
                _actions(o),
              ]),
            ),
    );
  }

  Widget _mapCard(Map<String, dynamic> o) {
    final store = o['store'] is Map ? Map<String, dynamic>.from(o['store'] as Map) : <String, dynamic>{};
    final rider = o['rider'] is Map ? Map<String, dynamic>.from(o['rider'] as Map) : null;
    LatLng? p(dynamic lat, dynamic lng) => (toDN(lat) != null && toDN(lng) != null) ? LatLng(toD(lat), toD(lng)) : null;
    final sp = p(store['lat'], store['lng']), cp = p(o['lat'], o['lng']), rp = rider == null ? null : p(rider['lat'], rider['lng']);
    final center = rp ?? cp ?? sp;
    if (center == null) return const SizedBox.shrink();
    final markers = <Marker>[
      if (sp != null) Marker(point: sp, width: 44, height: 44, child: const _Pin(emoji: '🏪')),
      if (cp != null) Marker(point: cp, width: 44, height: 44, child: const _Pin(emoji: '🏠')),
      if (rp != null && o['status'] == 'out_for_delivery')
        Marker(point: rp, width: 64, height: 64, child: const Stack(alignment: Alignment.center, children: [Pulse(color: Color(0xFFE87932), size: 22), Text('🛵', style: TextStyle(fontSize: 26))])),
    ];
    return InfoCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 230,
          child: Stack(children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(initialCenter: center, initialZoom: 14.5),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: AppConfig.packageId),
                if (sp != null && cp != null)
                  PolylineLayer(polylines: [Polyline(points: [sp, if (rp != null && o['status'] == 'out_for_delivery') rp, cp], strokeWidth: 4, color: fade(Theme.of(context).colorScheme.primary, .7))]),
                MarkerLayer(markers: markers),
              ],
            ),
            const Positioned(left: 6, bottom: 4, child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.black54))),
          ]),
        ),
      ),
    );
  }

  Widget _statusCard(Map<String, dynamic> o) {
    final status = o['status'].toString();
    final cs = Theme.of(context).colorScheme;
    final steps = o['order_type'] == 'delivery'
        ? ['received', 'accepted', 'preparing', 'out_for_delivery', 'delivered']
        : ['received', 'accepted', 'preparing', 'ready', 'delivered'];
    final icons = {'received': '🧾', 'accepted': '👍', 'preparing': '👨‍🍳', 'ready': '🛍️', 'out_for_delivery': '🛵', 'delivered': '✅'};
    var idx = steps.indexOf(status);
    if (idx < 0 && status == 'ready') idx = 2;
    final progress = idx <= 0 ? 0.0 : idx / (steps.length - 1);
    return InfoCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (_active) const Pulse(size: 8),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Text(statusLabel(status), key: ValueKey(status), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: statusColor(status))),
            ),
          ),
        ]),
        Text('${typeLabel(o['order_type'].toString())} · ${niceDate(o['created_at']?.toString())}${o['table_no'] != null ? ' · Table ${o['table_no']}' : ''}',
            style: const TextStyle(color: Colors.black54)),
        if (status == 'cancelled')
          Padding(padding: const EdgeInsets.only(top: 10), child: Text('Reason: ${o['cancel_reason'] ?? '—'}', style: const TextStyle(color: kRed)))
        else ...[
          const SizedBox(height: 18),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: const Color(0xFFF1E8DE), color: cs.primary),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < steps.length; i++)
              Expanded(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 400),
                  opacity: i <= idx ? 1 : .35,
                  child: Column(children: [
                    AnimatedScale(scale: i == idx ? 1.25 : 1, duration: const Duration(milliseconds: 400), child: Text(icons[steps[i]] ?? '•', style: const TextStyle(fontSize: 22))),
                    const SizedBox(height: 4),
                    Text(statusLabel(steps[i]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
          ]),
        ],
      ]),
    );
  }

  Widget _otpCard(Map<String, dynamic> o) {
    final otp = o['delivery_otp'].toString();
    return InfoCard(
      color: kDark,
      child: Row(children: [
        const Icon(Icons.lock_outline, color: Colors.white70),
        const SizedBox(width: 10),
        const Expanded(child: Text('Share this OTP with the delivery partner only when you receive your order', style: TextStyle(color: Colors.white70, fontSize: 12.5))),
        const SizedBox(width: 10),
        Row(children: [
          for (final ch in otp.split(''))
            Container(
              margin: const EdgeInsets.only(left: 4),
              width: 30,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
              child: Text(ch, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            ),
        ]),
      ]),
    );
  }

  Widget _riderCard(Map<String, dynamic> r, Map<String, dynamic> o) => InfoCard(
        child: Row(children: [
          const CircleAvatar(radius: 24, backgroundColor: kCream, child: Text('🛵', style: TextStyle(fontSize: 24))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(o['status'] == 'out_for_delivery' ? 'is on the way with your order' : 'will pick up your order soon', style: const TextStyle(color: Colors.black54)),
              if ((r['vehicle'] ?? '').toString().isNotEmpty) Text(r['vehicle'].toString(), style: const TextStyle(color: Colors.black45, fontSize: 12)),
            ]),
          ),
          IconButton.filled(onPressed: () => callNumber(context, r['mobile']?.toString()), icon: const Icon(Icons.call)),
        ]),
      );

  Widget _upiCard(Map<String, dynamic> u, Map<String, dynamic> o) => InfoCard(
        color: kCream,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pay ${money(toD(o['total']))} by UPI', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('UPI ID: ${u['id']}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          BigButton(label: 'Pay with UPI app', icon: Icons.account_balance_wallet, onTap: () => openLink(context, u['link'].toString())),
          const SizedBox(height: 12),
          if (u['utr'] != null)
            Text('✅ UTR ${u['utr']} sent – waiting for the restaurant to confirm', style: const TextStyle(color: kGreen, fontWeight: FontWeight.w600))
          else
            Row(children: [
              Expanded(child: TextField(controller: _utr, keyboardType: TextInputType.number, decoration: field('UPI transaction ID (UTR)'))),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : () => _post('utr', {'utr': _utr.text.trim()}),
                style: FilledButton.styleFrom(minimumSize: const Size(70, 54)),
                child: const Text('Send'),
              ),
            ]),
        ]),
      );

  Widget _itemsCard(Map<String, dynamic> o) {
    final items = mapList(o['items']);
    Widget row(String a, String b, {bool bold = false, Color? c}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w500))),
            Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600, color: c)),
          ]),
        );
    return InfoCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Order summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 3), child: VegMark(it['veg'] == true, size: 12)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    '${it['name']}${it['variant'] != null ? ' (${it['variant']})' : ''} × ${it['qty']}${(it['addons'] ?? '').toString().isNotEmpty ? '\n+ ${it['addons']}' : ''}'),
              ),
              Text(money(toD(it['total']))),
            ]),
          ),
        const Divider(),
        row('Item total', money(toD(o['subtotal']))),
        if (toD(o['discount']) > 0) row('Discount (${o['coupon_code']})', '−${money(toD(o['discount']))}', c: kGreen),
        if (o['order_type'] == 'delivery') row('Delivery fee', toD(o['delivery_charge']) == 0 ? 'FREE' : money(toD(o['delivery_charge']))),
        if (toD(o['tax']) > 0) row('Taxes', money(toD(o['tax']))),
        row('Total', money(toD(o['total'])), bold: true),
        const SizedBox(height: 6),
        Text('${payLabel(o['payment_method'].toString())} · ${o['payment_status'] == 'paid' ? 'Paid ✅' : 'Payment pending'}', style: const TextStyle(color: Colors.black54)),
        if (o['order_type'] == 'delivery' && o['address'] != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('📍 ${o['address']}, ${o['city']} - ${o['pincode']}', style: const TextStyle(color: Colors.black54))),
      ]),
    );
  }

  Widget _actions(Map<String, dynamic> o) {
    final s = context.watch<AppState>();
    final store = o['store'] is Map ? Map<String, dynamic>.from(o['store'] as Map) : <String, dynamic>{};
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        if (o['can_cancel'] == true)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(50)),
              onPressed: _busy
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Cancel this order?'),
                          content: const Text('You can cancel only before the restaurant accepts it.'),
                          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes, cancel'))],
                        ),
                      );
                      if (ok == true) _post('cancel');
                    },
              icon: const Icon(Icons.close),
              label: const Text('Cancel order'),
            ),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () {
                final n = s.reorder(mapList(o['items']));
                if (n == 0) {
                  toast(context, 'These items are not available right now', error: true);
                  return;
                }
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
              },
              icon: const Icon(Icons.replay),
              label: const Text('Reorder'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () => callNumber(context, store['phone']?.toString()),
              icon: const Icon(Icons.call),
              label: const Text('Call restaurant'),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Pin extends StatelessWidget {
  final String emoji;
  const _Pin({required this.emoji});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: fade(Colors.black, .25), blurRadius: 8)]),
        alignment: Alignment.center,
        child: Text(emoji, style: const TextStyle(fontSize: 22)),
      );
}
