import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../config.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

class RiderOrderScreen extends StatefulWidget {
  final int orderId;
  final Position? Function() myPosition;
  const RiderOrderScreen({super.key, required this.orderId, required this.myPosition});
  @override
  State<RiderOrderScreen> createState() => _RiderOrderScreenState();
}

class _RiderOrderScreenState extends State<RiderOrderScreen> {
  Map<String, dynamic>? _o;
  String? _error;
  bool _busy = false;

  Api get api => context.read<AppState>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await api.get('rider/orders/${widget.orderId}');
      if (mounted) setState(() { _o = Map<String, dynamic>.from(r['order'] as Map); _error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _act(String action, [Map<String, dynamic>? body]) async {
    setState(() => _busy = true);
    try {
      final r = await api.post('rider/orders/${widget.orderId}/$action', body);
      if (!mounted) return;
      setState(() => _o = Map<String, dynamic>.from(r['order'] as Map));
      HapticFeedback.mediumImpact();
      if (action == 'deliver') {
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            icon: const Text('🎉', style: TextStyle(fontSize: 48)),
            title: const Text('Delivered!'),
            content: Text(toD(_o!['total']) > 0 && (_o!['payment_method'] == 'cod' || _o!['payment_method'] == 'cash_restaurant')
                ? 'Great job! Cash ${money(toD(_o!['total']))} is recorded as collected.'
                : 'Great job! Order completed.'),
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        );
        if (mounted) Navigator.pop(context);
      } else {
        toast(context, 'Picked up – drive safe! 🛵');
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deliver() async {
    final o = _o!;
    if (o['needs_otp'] != true) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Mark as delivered?'),
          content: Text(toD(o['collect_cash']) > 0 ? 'Collect ${money(toD(o['collect_cash']))} in cash before confirming.' : 'Confirm that the customer received the order.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delivered'))],
        ),
      );
      if (ok == true) _act('deliver', {'otp': ''});
      return;
    }
    final ctl = TextEditingController();
    final otp = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Enter delivery OTP'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Ask the customer for the 4-digit OTP shown in their app.'),
          if (toD(o['collect_cash']) > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text('💵 Collect ${money(toD(o['collect_cash']))} cash first', style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(height: 14),
          TextField(
            controller: ctl,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 4,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, letterSpacing: 14, fontWeight: FontWeight.w900),
            decoration: field('OTP').copyWith(counterText: ''),
          ),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Verify & deliver'))],
      ),
    );
    if (otp != null && otp.isNotEmpty) _act('deliver', {'otp': otp});
  }

  void _navigate(dynamic lat, dynamic lng, String address) {
    final la = toDN(lat), ln = toDN(lng);
    final dest = (la != null && ln != null) ? '$la,$ln' : Uri.encodeComponent(address);
    openLink(context, 'https://www.google.com/maps/dir/?api=1&destination=$dest&travelmode=driving');
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'Order' : 'Order #${o['order_no']}', style: const TextStyle(fontWeight: FontWeight.w900))),
      body: o == null
          ? (_error != null ? EmptyView(emoji: '📡', title: 'Could not load', subtitle: _error!, action: FilledButton(onPressed: _load, child: const Text('Retry'))) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(o)),
      bottomNavigationBar: o == null ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: _mainButton(o))),
    );
  }

  Widget _mainButton(Map<String, dynamic> o) {
    final st = o['status'].toString();
    if (st == 'delivered') return const BigButton(label: 'Delivered ✅', color: kGreen);
    if (st == 'cancelled') return const BigButton(label: 'Order cancelled', color: kRed);
    if (st == 'out_for_delivery') return BigButton(label: 'Mark delivered', icon: Icons.check_circle, color: kGreen, loading: _busy, onTap: _deliver);
    if (st == 'received') return const BigButton(label: 'Waiting for restaurant to accept…');
    return BigButton(label: st == 'ready' ? 'Food is ready – Picked up' : 'Picked up from restaurant', icon: Icons.shopping_bag, loading: _busy, onTap: () => _act('pickup'));
  }

  Widget _body(Map<String, dynamic> o) {
    final cs = Theme.of(context).colorScheme;
    final store = o['store'] is Map ? Map<String, dynamic>.from(o['store'] as Map) : <String, dynamic>{};
    final me = widget.myPosition();
    LatLng? p(dynamic a, dynamic b) => (toDN(a) != null && toDN(b) != null) ? LatLng(toD(a), toD(b)) : null;
    final sp = p(store['lat'], store['lng']), cp = p(o['lat'], o['lng']);
    final mp = me == null ? null : LatLng(me.latitude, me.longitude);
    final center = mp ?? cp ?? sp;
    final cash = toD(o['collect_cash']);
    final addr = '${o['address'] ?? ''}${(o['landmark'] ?? '').toString().isNotEmpty ? ', ${o['landmark']}' : ''}, ${o['city'] ?? ''} - ${o['pincode'] ?? ''}';
    return ListView(padding: const EdgeInsets.only(top: 10, bottom: 20), children: [
      if (center != null)
        InfoCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(initialCenter: center, initialZoom: 14),
                children: [
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: AppConfig.packageId),
                  MarkerLayer(markers: [
                    if (sp != null) Marker(point: sp, width: 40, height: 40, child: const Text('🏪', style: TextStyle(fontSize: 30))),
                    if (cp != null) Marker(point: cp, width: 40, height: 40, child: const Text('🏠', style: TextStyle(fontSize: 30))),
                    if (mp != null) Marker(point: mp, width: 60, height: 60, child: Stack(alignment: Alignment.center, children: [Pulse(color: cs.primary, size: 18), const Text('🛵', style: TextStyle(fontSize: 24))])),
                  ]),
                ],
              ),
            ),
          ),
        ),
      if (cash > 0)
        InfoCard(
          color: const Color(0xFFFFF4E0),
          child: Row(children: [
            const Text('💵', style: TextStyle(fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(child: Text('Collect ${money(cash)} in cash from the customer', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF8A5A00)))),
          ]),
        ),
      InfoCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [StatusChip(o['status'].toString()), const Spacer(), Text(money(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))]),
          const SizedBox(height: 14),
          _stop('1', 'Pickup', '${store['name'] ?? ''}\n${store['address'] ?? ''}', [
            _miniBtn(Icons.call, 'Call', () => callNumber(context, store['phone']?.toString())),
            _miniBtn(Icons.navigation, 'Navigate', () => _navigate(store['lat'], store['lng'], (store['address'] ?? '').toString())),
          ]),
          const Padding(padding: EdgeInsets.only(left: 14), child: SizedBox(height: 18, child: VerticalDivider(thickness: 2))),
          _stop('2', 'Deliver to ${o['customer_name'] ?? ''}', addr, [
            _miniBtn(Icons.call, 'Call', () => callNumber(context, o['mobile']?.toString())),
            _miniBtn(Icons.navigation, 'Navigate', () => _navigate(o['lat'], o['lng'], addr)),
          ]),
          if ((o['instructions'] ?? '').toString().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: kCream, borderRadius: BorderRadius.circular(12)),
              child: Text('📝 ${o['instructions']}'),
            ),
        ]),
      ),
      InfoCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Items', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          for (final it in mapList(o['items']))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('${it['qty']} × ${it['name']}${it['variant'] != null ? ' (${it['variant']})' : ''}${(it['addons'] ?? '').toString().isNotEmpty ? ' + ${it['addons']}' : ''}'),
            ),
          const SizedBox(height: 6),
          Text('Payment: ${payLabel(o['payment_method'].toString())} · ${o['payment_status'] == 'paid' ? 'Paid' : 'Not paid yet'}', style: const TextStyle(color: Colors.black54)),
        ]),
      ),
    ]);
  }

  Widget _stop(String n, String title, String sub, List<Widget> actions) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 15, backgroundColor: kDark, child: Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(sub, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: actions),
          ]),
        ),
      ]);

  Widget _miniBtn(IconData i, String t, VoidCallback f) => OutlinedButton.icon(
        onPressed: f,
        icon: Icon(i, size: 18),
        label: Text(t),
        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      );
}
