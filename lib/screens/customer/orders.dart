import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import 'order_track.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;
  int _lastTab = -1;

  Future<void> _load() async {
    try {
      final r = await context.read<AppState>().api.get('orders');
      if (mounted) setState(() { _orders = mapList(r['orders']); _error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (s.tab == 2 && _lastTab != 2) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _lastTab = s.tab;
    return Scaffold(
      appBar: AppBar(title: const Text('My orders', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _orders.isEmpty
            ? ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())])
            : _error != null && _orders.isEmpty
                ? ListView(children: [EmptyView(emoji: '📡', title: 'Could not load orders', subtitle: _error!, action: FilledButton(onPressed: _load, child: const Text('Retry')))])
                : _orders.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 40),
                        EmptyView(emoji: '🧾', title: 'No orders yet', subtitle: 'Your first delicious order is just a tap away', action: FilledButton(onPressed: () => s.goTab(1), child: const Text('Order now'))),
                      ])
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 12, bottom: 30),
                        itemCount: _orders.length,
                        itemBuilder: (_, i) {
                          final o = _orders[i];
                          final active = !['delivered', 'cancelled'].contains(o['status']);
                          return FadeIn(
                            index: i,
                            child: InfoCard(
                              padding: EdgeInsets.zero,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () async {
                                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderTrack(orderNo: o['order_no'].toString())));
                                  _load();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Icon(typeIcon(o['order_type'].toString()), size: 20),
                                      const SizedBox(width: 8),
                                      Text('#${o['order_no']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      if (active) const Pulse(size: 6),
                                      StatusChip(o['status'].toString()),
                                    ]),
                                    const SizedBox(height: 8),
                                    Text((o['summary'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black87)),
                                    const SizedBox(height: 8),
                                    Row(children: [
                                      Text(niceDate(o['created_at']?.toString()), style: const TextStyle(color: Colors.black45, fontSize: 12.5)),
                                      const Spacer(),
                                      Text(money(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                                    ]),
                                  ]),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
