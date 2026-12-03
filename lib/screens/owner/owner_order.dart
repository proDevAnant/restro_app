import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

/// Next step(s) for an order: (status, button label, icon)
List<(String, String, IconData)> nextActions(Map<String, dynamic> o) {
  final st = o['status'].toString();
  final type = o['order_type'].toString();
  switch (st) {
    case 'received':
      return [('accepted', 'Accept', Icons.check_circle)];
    case 'accepted':
      return [('preparing', 'Start preparing', Icons.soup_kitchen)];
    case 'preparing':
      return type == 'delivery'
          ? [('out_for_delivery', 'Out for delivery', Icons.delivery_dining)]
          : [('ready', type == 'dinein' ? 'Ready to serve' : 'Ready for pickup', Icons.shopping_bag)];
    case 'ready':
      return [('delivered', type == 'dinein' ? 'Served' : 'Picked up', Icons.done_all)];
    case 'out_for_delivery':
      return [('delivered', 'Mark delivered', Icons.done_all)];
    default:
      return [];
  }
}

String timeAgo(String? s) {
  final d = DateTime.tryParse((s ?? '').replaceFirst(' ', 'T'));
  if (d == null) return '';
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 1440) return '${m ~/ 60} hr ago';
  return niceDate(s);
}

/// Shared order actions used by the list and the detail screen
class OwnerActions {
  static Future<Map<String, dynamic>?> setStatus(BuildContext context, int id, String status, {String note = ''}) async {
    try {
      final r = await context.read<AppState>().api.post('owner/orders/$id/status', {'status': status, 'note': note});
      if (context.mounted) toast(context, statusLabel(status));
      return Map<String, dynamic>.from(r['order'] as Map);
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
      return null;
    }
  }

  static Future<Map<String, dynamic>?> reject(BuildContext context, int id) async {
    const reasons = ['Item not available', 'Restaurant is busy', 'Closing time', 'Outside delivery area', 'Customer not reachable'];
    final reason = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Reject order – choose a reason', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          for (final r in reasons) ListTile(leading: const Icon(Icons.block, color: kRed), title: Text(r), onTap: () => Navigator.pop(c, r)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (reason == null || !context.mounted) return null;
    return setStatus(context, id, 'cancelled', note: reason);
  }

  static Future<Map<String, dynamic>?> assignRider(BuildContext context, Map<String, dynamic> o, List<Map<String, dynamic>> riders) async {
    if (riders.isEmpty) {
      toast(context, 'No delivery partners yet. Add them in the website admin → Delivery Partners.', error: true);
      return null;
    }
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Assign delivery partner', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          for (final r in riders)
            ListTile(
              leading: CircleAvatar(backgroundColor: r['online'] == true ? fade(kGreen, .15) : Colors.black12, child: const Text('🛵')),
              title: Text(r['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r['online'] == true ? '● Online' : 'Offline'}${toI(r['busy']) > 0 ? ' · ${r['busy']} active order(s)' : ' · free'}',
                  style: TextStyle(color: r['online'] == true ? kGreen : Colors.black45)),
              trailing: toI(o['rider_id']) == toI(r['id']) ? const Icon(Icons.check_circle, color: kGreen) : null,
              onTap: () => Navigator.pop(c, toI(r['id'])),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (picked == null || !context.mounted) return null;
    try {
      final r = await context.read<AppState>().api.post('owner/orders/${o['id']}/rider', {'rider_id': picked});
      if (context.mounted) toast(context, 'Delivery partner assigned – they got a notification');
      return Map<String, dynamic>.from(r['order'] as Map);
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
      return null;
    }
  }
}

/// Order card in the owner's live list
class OwnerOrderCard extends StatefulWidget {
  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> riders;
  final VoidCallback onChanged;
  final int index;
  const OwnerOrderCard({super.key, required this.order, required this.riders, required this.onChanged, this.index = 0});
  @override
  State<OwnerOrderCard> createState() => _OwnerOrderCardState();
}

class _OwnerOrderCardState extends State<OwnerOrderCard> {
  bool _busy = false;

  Future<void> _run(Future<Map<String, dynamic>?> Function() f) async {
    setState(() => _busy = true);
    final r = await f();
    if (mounted) setState(() => _busy = false);
    if (r != null) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isNew = o['status'] == 'received';
    final items = mapList(o['items']);
    final actions = nextActions(o);
    final type = o['order_type'].toString();
    final rider = o['rider'] is Map ? Map<String, dynamic>.from(o['rider'] as Map) : null;
    return FadeIn(
      index: widget.index,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isNew ? kRed : Colors.transparent, width: 2),
          boxShadow: [BoxShadow(color: fade(isNew ? kRed : Colors.black, isNew ? .18 : .06), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OwnerOrderScreen(orderId: toI(o['id']))));
            widget.onChanged();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (isNew) ...[const Pulse(color: kRed, size: 7), const SizedBox(width: 2)],
                Icon(typeIcon(type), size: 20),
                const SizedBox(width: 6),
                Text('#${o['order_no']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                if (o['table_no'] != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: kDark, borderRadius: BorderRadius.circular(6)),
                    child: Text('Table ${o['table_no']}', style: const TextStyle(color: Color(0xFFFFD29E), fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ],
                const Spacer(),
                Text(timeAgo(o['created_at']?.toString()), style: const TextStyle(color: Colors.black45, fontSize: 12)),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                StatusChip(o['status'].toString()),
                const SizedBox(width: 8),
                Expanded(child: Text('${o['customer_name']} · ${typeLabel(type)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54))),
              ]),
              const Divider(height: 18),
              for (final it in items.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(children: [
                    VegMark(it['veg'] == true, size: 11),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${it['qty']} × ${it['name']}${it['variant'] != null ? ' (${it['variant']})' : ''}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
              if (items.length > 4) Text('+ ${items.length - 4} more', style: const TextStyle(color: Colors.black45)),
              const SizedBox(height: 8),
              Row(children: [
                Text(money(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(width: 8),
                Text('${payLabel(o['payment_method'].toString())} · ${o['payment_status'] == 'paid' ? 'Paid' : 'Unpaid'}',
                    style: TextStyle(color: o['payment_status'] == 'paid' ? kGreen : Colors.black54, fontSize: 12.5)),
              ]),
              if (type == 'delivery' && !['delivered', 'cancelled'].contains(o['status'])) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: _busy ? null : () => _run(() => OwnerActions.assignRider(context, o, widget.riders)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: rider == null ? const Color(0xFFFFF4E0) : fade(kGreen, .1), borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Text('🛵'),
                      const SizedBox(width: 8),
                      Expanded(child: Text(rider == null ? 'No delivery partner – tap to assign' : '${rider['name']} · ${rider['mobile']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      Icon(rider == null ? Icons.add_circle_outline : Icons.swap_horiz, size: 20),
                    ]),
                  ),
                ),
              ],
              if (actions.isNotEmpty || isNew) ...[
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _busy
                      ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
                      : Row(children: [
                          if (isNew)
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(48), side: const BorderSide(color: kRed)),
                                onPressed: () => _run(() => OwnerActions.reject(context, toI(o['id']))),
                                child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w800)),
                              ),
                            ),
                          if (isNew) const SizedBox(width: 10),
                          for (final a in actions)
                            Expanded(
                              flex: isNew ? 2 : 1,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: isNew ? kGreen : null),
                                onPressed: () => _run(() => OwnerActions.setStatus(context, toI(o['id']), a.$1)),
                                icon: Icon(a.$3),
                                label: Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              ),
                            ),
                        ]),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Full order detail for owner/staff
class OwnerOrderScreen extends StatefulWidget {
  final int orderId;
  const OwnerOrderScreen({super.key, required this.orderId});
  @override
  State<OwnerOrderScreen> createState() => _OwnerOrderScreenState();
}

class _OwnerOrderScreenState extends State<OwnerOrderScreen> {
  Map<String, dynamic>? _o;
  List<Map<String, dynamic>> _riders = [];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AppState>().api;
    try {
      final r = await api.get('owner/orders/${widget.orderId}');
      final d = await api.get('owner/dashboard');
      if (!mounted) return;
      setState(() {
        _o = Map<String, dynamic>.from(r['order'] as Map);
        _riders = mapList(d['riders']);
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _do(Future<Map<String, dynamic>?> Function() f) async {
    setState(() => _busy = true);
    final r = await f();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) _o = r;
    });
  }

  Future<void> _payment() async {
    final o = _o!;
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (k, l) in [('paid', '✅ Paid'), ('pending', '⏳ Pending'), ('failed', '❌ Failed'), ('refunded', '↩️ Refunded')])
            ListTile(title: Text(l), trailing: o['payment_status'] == k ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(c, k)),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    await _do(() async {
      try {
        final r = await context.read<AppState>().api.post('owner/orders/${o['id']}/payment', {'status': v});
        return Map<String, dynamic>.from(r['order'] as Map);
      } on ApiException catch (e) {
        if (mounted) toast(context, e.message, error: true);
        return null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'Order' : 'Order #${o['order_no']}', style: const TextStyle(fontWeight: FontWeight.w900))),
      body: o == null
          ? (_error != null ? EmptyView(emoji: '📡', title: 'Could not load', subtitle: _error!, action: FilledButton(onPressed: _load, child: const Text('Retry'))) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(o)),
      bottomNavigationBar: o == null ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: _bottom(o))),
    );
  }

  Widget _bottom(Map<String, dynamic> o) {
    final actions = nextActions(o);
    if (actions.isEmpty) return BigButton(label: statusLabel(o['status'].toString()), color: statusColor(o['status'].toString()));
    final a = actions.first;
    return Row(children: [
      if (o['status'] == 'received') ...[
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(54), side: const BorderSide(color: kRed)),
            onPressed: _busy ? null : () => _do(() => OwnerActions.reject(context, toI(o['id']))),
            child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(flex: 2, child: BigButton(label: a.$2, icon: a.$3, loading: _busy, color: o['status'] == 'received' ? kGreen : null, onTap: () => _do(() => OwnerActions.setStatus(context, toI(o['id']), a.$1)))),
    ]);
  }

  Widget _body(Map<String, dynamic> o) {
    final items = mapList(o['items']);
    final rider = o['rider'] is Map ? Map<String, dynamic>.from(o['rider'] as Map) : null;
    final type = o['order_type'].toString();
    final active = !['delivered', 'cancelled'].contains(o['status']);
    Widget row(String a, String b, {bool bold = false, Color? c}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w500))), Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600, color: c))]),
        );
    return ListView(padding: const EdgeInsets.only(top: 10, bottom: 20), children: [
      InfoCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [StatusChip(o['status'].toString()), const Spacer(), Text(niceDate(o['created_at']?.toString()), style: const TextStyle(color: Colors.black45))]),
          const SizedBox(height: 10),
          Row(children: [
            Icon(typeIcon(type)),
            const SizedBox(width: 8),
            Text(typeLabel(type), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            if (o['table_no'] != null) Text('  ·  Table ${o['table_no']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            if (o['source'] == 'app') const Text('  ·  📱 App', style: TextStyle(color: Colors.black45)),
            if (o['source'] == 'qr') const Text('  ·  QR', style: TextStyle(color: Colors.black45)),
          ]),
          if (o['cancel_reason'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Reason: ${o['cancel_reason']}', style: const TextStyle(color: kRed))),
        ]),
      ),
      InfoCard(
        child: Row(children: [
          const CircleAvatar(radius: 22, backgroundColor: kCream, child: Icon(Icons.person)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o['customer_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(o['mobile'].toString(), style: const TextStyle(color: Colors.black54)),
              if (type == 'delivery') Text('${o['address'] ?? ''}${(o['landmark'] ?? '').toString().isNotEmpty ? ', ${o['landmark']}' : ''}, ${o['city'] ?? ''} - ${o['pincode'] ?? ''}', style: const TextStyle(color: Colors.black54)),
            ]),
          ),
          IconButton.filled(onPressed: () => callNumber(context, o['mobile']?.toString()), icon: const Icon(Icons.call)),
        ]),
      ),
      if (type == 'delivery')
        InfoCard(
          child: Row(children: [
            const Text('🛵', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(child: Text(rider == null ? 'No delivery partner yet' : '${rider['name']} · ${rider['mobile']}', style: const TextStyle(fontWeight: FontWeight.w700))),
            if (active) TextButton(onPressed: _busy ? null : () => _do(() => OwnerActions.assignRider(context, o, _riders)), child: Text(rider == null ? 'ASSIGN' : 'CHANGE')),
            if (rider != null) IconButton(onPressed: () => callNumber(context, rider['mobile']?.toString()), icon: const Icon(Icons.call)),
          ]),
        ),
      InfoCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 3), child: VegMark(it['veg'] == true, size: 12)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${it['qty']} × ${it['name']}${it['variant'] != null ? ' (${it['variant']})' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    if ((it['addons'] ?? '').toString().isNotEmpty) Text('+ ${it['addons']}', style: const TextStyle(color: Colors.black54)),
                    if ((it['note'] ?? '').toString().isNotEmpty) Text('📝 ${it['note']}', style: const TextStyle(color: Color(0xFF8A5A00))),
                  ]),
                ),
                Text(money(toD(it['total']))),
              ]),
            ),
          if ((o['instructions'] ?? '').toString().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(12)),
              child: Text('📝 ${o['instructions']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          const Divider(height: 22),
          row('Item total', money(toD(o['subtotal']))),
          if (toD(o['discount']) > 0) row('Discount (${o['coupon_code']})', '−${money(toD(o['discount']))}', c: kGreen),
          if (type == 'delivery') row('Delivery', money(toD(o['delivery_charge']))),
          if (toD(o['tax']) > 0) row('Tax', money(toD(o['tax']))),
          row('Total', money(toD(o['total'])), bold: true),
        ]),
      ),
      InfoCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(o['payment_status'] == 'paid' ? Icons.verified : Icons.hourglass_top, color: o['payment_status'] == 'paid' ? kGreen : const Color(0xFFB26A00)),
          title: Text(payLabel(o['payment_method'].toString()), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('Payment: ${o['payment_status']}${o['upi'] is Map && (o['upi'] as Map)['utr'] != null ? ' · UTR ${(o['upi'] as Map)['utr']}' : ''}'),
          trailing: const Text('CHANGE', style: TextStyle(fontWeight: FontWeight.w800)),
          onTap: _payment,
        ),
      ),
    ]);
  }
}
