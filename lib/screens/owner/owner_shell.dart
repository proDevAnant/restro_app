import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../alarm.dart';
import '../../api.dart';
import '../../config.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import '../common/password.dart';
import 'owner_order.dart';

/// Restaurant owner / staff app: live orders with loud alarm, menu on/off, today's summary.
class OwnerShell extends StatefulWidget {
  const OwnerShell({super.key});
  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> with WidgetsBindingObserver {
  int _tab = 0;
  Map<String, dynamic> _dash = {};
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _riders = [];
  List<Map<String, dynamic>> _history = [];
  final Set<int> _seenNew = {};
  bool _first = true, _loading = true, _alarm = false;
  String? _error;
  String _filter = 'all';
  Timer? _timer;
  int _lastTick = 0;
  late final AppState _s;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s = context.read<AppState>();
    _lastTick = _s.pushTick;
    _s.addListener(_onState);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _s.removeListener(_onState);
    WidgetsBinding.instance.removeObserver(this);
    OrderAlarm.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _load();
  }

  void _onState() {
    if (_s.pushTick != _lastTick) {
      _lastTick = _s.pushTick;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final d = await _s.api.get('owner/dashboard');
      if (!mounted) return;
      final orders = mapList(d['orders']);
      final newIds = orders.where((o) => o['status'] == 'received').map((o) => toI(o['id'])).toSet();
      final fresh = newIds.difference(_seenNew);
      // Ring for every order that is still waiting and not yet alerted
      if (fresh.isNotEmpty) _startAlarm();
      if (newIds.isEmpty) {
        OrderAlarm.stop();
        _alarm = false;
      }
      _seenNew
        ..clear()
        ..addAll(newIds);
      setState(() {
        _dash = d;
        _orders = orders;
        _riders = mapList(d['riders']);
        _loading = false;
        _first = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadHistory() async {
    try {
      final r = await _s.api.get('owner/orders');
      if (mounted) setState(() => _history = mapList(r['orders']));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  void _startAlarm() {
    OrderAlarm.start();
    if (mounted) setState(() => _alarm = true);
  }

  void _stopAlarm() {
    OrderAlarm.stop();
    if (mounted) setState(() => _alarm = false);
  }

  Map<String, dynamic> get _stats => _dash['stats'] is Map ? Map<String, dynamic>.from(_dash['stats'] as Map) : {};

  @override
  Widget build(BuildContext context) {
    final pages = [_ordersTab(), const _OwnerMenuTab(), _todayTab()];
    final newCount = _orders.where((o) => o['status'] == 'received').length;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F3EF),
      body: SafeArea(bottom: false, child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]))),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 0) _load();
        },
        destinations: [
          NavigationDestination(icon: Badge(isLabelVisible: newCount > 0, label: Text('$newCount'), child: const Icon(Icons.receipt_long_outlined)), selectedIcon: const Icon(Icons.receipt_long), label: 'Orders'),
          const NavigationDestination(icon: Icon(Icons.restaurant_menu_outlined), selectedIcon: Icon(Icons.restaurant_menu), label: 'Menu'),
          const NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Today'),
        ],
      ),
    );
  }

  // ---------------- Orders tab ----------------
  Widget _ordersTab() {
    final open = _dash['open'] == true;
    final st = _stats;
    List<Map<String, dynamic>> list;
    switch (_filter) {
      case 'new':
        list = _orders.where((o) => o['status'] == 'received').toList();
        break;
      case 'running':
        list = _orders.where((o) => o['status'] != 'received').toList();
        break;
      case 'done':
        list = _history;
        break;
      default:
        list = _orders;
    }
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        if (_filter == 'done') await _loadHistory();
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF1B1B1B), Color(0xFF3A1F12)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text('Hi ${(_s.user?['name'] ?? '').toString().split(' ').first} 👋', style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
                _OpenPill(open: open, onTap: () => setState(() => _tab = 2)),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                _Stat('New', '${st['new'] ?? 0}', const Color(0xFFFF6B5B)),
                _Stat('Running', '${st['running'] ?? 0}', const Color(0xFFFFC24B)),
                _Stat('Done', '${st['done'] ?? 0}', const Color(0xFF5BD68C)),
                _Stat('Sales', money(toD(st['revenue'])), Colors.white),
              ]),
            ]),
          ),
        ),
        if (_alarm)
          SliverToBoxAdapter(
            child: _NewOrderBanner(count: _orders.where((o) => o['status'] == 'received').length, onStop: _stopAlarm),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 58,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 12, 14, 6), children: [
              for (final (k, l) in [('all', 'All active'), ('new', 'New'), ('running', 'Running'), ('done', 'Completed')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l, style: const TextStyle(fontWeight: FontWeight.w700)),
                    selected: _filter == k,
                    onSelected: (_) {
                      setState(() => _filter = k);
                      if (k == 'done') _loadHistory();
                    },
                  ),
                ),
            ]),
          ),
        ),
        if (_loading && _first)
          const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
        else if (_error != null && _orders.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: EmptyView(emoji: '📡', title: 'Could not load orders', subtitle: _error!, action: FilledButton(onPressed: _load, child: const Text('Retry'))))
        else if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyView(
              emoji: _filter == 'done' ? '📦' : '🍳',
              title: _filter == 'done' ? 'No completed orders yet' : 'No active orders',
              subtitle: _filter == 'done' ? '' : 'New orders will appear here with a loud alert.',
            ),
          )
        else
          SliverList.builder(
            itemCount: list.length,
            itemBuilder: (_, i) => OwnerOrderCard(
              key: ValueKey('o${list[i]['id']}${list[i]['status']}'),
              order: list[i],
              riders: _riders,
              index: i,
              onChanged: () {
                _load();
                if (_filter == 'done') _loadHistory();
              },
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ]),
    );
  }

  // ---------------- Today / profile tab ----------------
  Widget _todayTab() {
    final st = _stats;
    final mode = (_dash['open_mode'] ?? 'auto').toString();
    final can = _s.user?['can'] is Map ? Map<String, dynamic>.from(_s.user!['can'] as Map) : <String, dynamic>{};
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(top: 14, bottom: 24), children: [
        const Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 10), child: Text('Today', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
        InfoCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Pulse(color: _dash['open'] == true ? kGreen : kRed),
              const SizedBox(width: 10),
              Text(_dash['open'] == true ? 'Restaurant is OPEN' : 'Restaurant is CLOSED', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _dash['open'] == true ? kGreen : kRed)),
            ]),
            if ((_dash['timing'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4, left: 30), child: Text('Timing: ${_dash['timing']}', style: const TextStyle(color: Colors.black54))),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'auto', label: Text('Auto'), icon: Icon(Icons.schedule)),
                  ButtonSegment(value: 'open', label: Text('Open'), icon: Icon(Icons.lock_open)),
                  ButtonSegment(value: 'closed', label: Text('Closed'), icon: Icon(Icons.lock)),
                ],
                selected: {mode},
                onSelectionChanged: can['settings'] == true ? (v) => _setOpen(v.first) : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              can['settings'] == true ? 'Auto = follow opening hours. Closed = customers cannot order (e.g. rush, holiday).' : 'Only the owner can open or close the restaurant.',
              style: const TextStyle(color: Colors.black45, fontSize: 12.5),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.9,
            children: [
              _BigStat('🧾', 'Orders today', '${st['orders'] ?? 0}'),
              _BigStat('💰', 'Sales today', money(toD(st['revenue']))),
              _BigStat('✅', 'Completed', '${st['done'] ?? 0}'),
              _BigStat('❌', 'Cancelled', '${st['cancelled'] ?? 0}'),
              _BigStat('🛵', 'Riders online', '${_riders.where((r) => r['online'] == true).length} / ${_riders.length}'),
              _BigStat('📅', 'Pending bookings', '${st['pending_bookings'] ?? 0}'),
            ],
          ),
        ),
        InfoCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: const CircleAvatar(backgroundColor: kCream, child: Icon(Icons.person)),
              title: Text((_s.user?['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${_s.user?['staff_role'] ?? ''} · ${_s.user?['email'] ?? ''}'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.volume_up),
              title: const Text('Test order alarm'),
              subtitle: const Text('Make sure phone volume is up'),
              onTap: () {
                OrderAlarm.start();
                Future.delayed(const Duration(seconds: 3), OrderAlarm.stop);
              },
            ),
            ListTile(
              leading: const Icon(Icons.dashboard_customize_outlined),
              title: const Text('Open website admin'),
              subtitle: const Text('Reports, coupons, settings, QR codes'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openLink(context, '${AppConfig.baseUrl}/admin/'),
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Change password'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: kRed),
              title: const Text('Logout', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
              onTap: () async {
                OrderAlarm.stop();
                await _s.logout();
              },
            ),
          ]),
        ),
        if (!AppConfig.pushConfigured)
          const InfoCard(
            color: Color(0xFFFFF4E0),
            child: Text('ℹ️ Push notifications are not set up yet, so the alarm rings only while this app is open. Add Firebase keys in lib/config.dart to get alerts when the app is closed.', style: TextStyle(fontSize: 13)),
          ),
      ]),
    );
  }

  Future<void> _setOpen(String mode) async {
    try {
      final r = await _s.api.post('owner/open', {'mode': mode});
      if (!mounted) return;
      setState(() {
        _dash['open'] = r['open'];
        _dash['open_mode'] = r['open_mode'];
      });
      toast(context, r['open'] == true ? 'Restaurant is now open' : 'Restaurant is now closed');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }
}

/// Menu tab: one-tap availability switches
class _OwnerMenuTab extends StatefulWidget {
  const _OwnerMenuTab();
  @override
  State<_OwnerMenuTab> createState() => _OwnerMenuTabState();
}

class _OwnerMenuTabState extends State<_OwnerMenuTab> {
  final Map<int, bool> _over = {};
  final Set<int> _busy = {};
  String _q = '';
  bool _offOnly = false;

  bool _avail(FoodItem f) => _over[f.id] ?? f.available;

  Future<void> _toggle(FoodItem f) async {
    final s = context.read<AppState>();
    setState(() {
      _busy.add(f.id);
      _over[f.id] = !_avail(f);
    });
    try {
      final r = await s.api.post('owner/items/${f.id}/toggle', {});
      if (!mounted) return;
      setState(() => _over[f.id] = r['available'] == true);
      toast(context, r['available'] == true ? '${f.name} is now available' : '${f.name} marked sold out');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _over.remove(f.id));
      toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(f.id));
    }
  }

  Future<void> _refresh() async {
    await context.read<AppState>().loadMenu();
    if (mounted) setState(_over.clear);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final q = _q.toLowerCase();
    final off = s.items.where((f) => !_avail(f)).length;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Menu', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              Text('Tap the switch to turn a dish on or off. $off dish${off == 1 ? '' : 'es'} sold out.', style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: 'Search dishes',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 6),
              FilterChip(label: const Text('Sold out only'), selected: _offOnly, onSelected: (v) => setState(() => _offOnly = v)),
            ]),
          ),
        ),
        for (final c in s.categories) ..._section(c, s.items.where((f) => f.categoryId == c.id && (q.isEmpty || f.name.toLowerCase().contains(q)) && (!_offOnly || !_avail(f))).toList()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]),
    );
  }

  List<Widget> _section(MenuCategory c, List<FoodItem> list) {
    if (list.isEmpty) return [];
    return [
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 6), child: Text('${c.icon}  ${c.name}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)))),
      SliverList.builder(
        itemCount: list.length,
        itemBuilder: (_, i) {
          final f = list[i];
          final on = _avail(f);
          return AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: on ? 1 : .55,
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                FoodImage(url: f.image, width: 54, height: 54, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [VegMark(f.veg, size: 12), const SizedBox(width: 6), Expanded(child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)))]),
                    const SizedBox(height: 2),
                    Text(on ? money(f.price) : 'Sold out', style: TextStyle(color: on ? Colors.black54 : kRed, fontWeight: on ? FontWeight.w500 : FontWeight.w800)),
                  ]),
                ),
                _busy.contains(f.id)
                    ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)))
                    : Switch(value: on, activeTrackColor: kGreen, onChanged: (_) => _toggle(f)),
              ]),
            ),
          );
        },
      ),
    ];
  }
}

class _NewOrderBanner extends StatefulWidget {
  final int count;
  final VoidCallback onStop;
  const _NewOrderBanner({required this.count, required this.onStop});
  @override
  State<_NewOrderBanner> createState() => _NewOrderBannerState();
}

class _NewOrderBannerState extends State<_NewOrderBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Container(
        margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        decoration: BoxDecoration(
          color: Color.lerp(kRed, const Color(0xFFFF7A3D), _c.value),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: fade(kRed, .25 + .25 * _c.value), blurRadius: 10 + 14 * _c.value)],
        ),
        child: child,
      ),
      child: Row(children: [
        const Text('🔔', style: TextStyle(fontSize: 26)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('NEW ORDER!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: .5)),
            Text('${widget.count} order${widget.count == 1 ? '' : 's'} waiting – accept or reject', style: const TextStyle(color: Colors.white)),
          ]),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: fade(Colors.black, .2)),
          onPressed: widget.onStop,
          icon: const Icon(Icons.volume_off),
          label: const Text('Stop', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

class _OpenPill extends StatelessWidget {
  final bool open;
  final VoidCallback onTap;
  const _OpenPill({required this.open, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: fade(open ? kGreen : kRed, .25), borderRadius: BorderRadius.circular(30), border: Border.all(color: open ? kGreen : kRed)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Pulse(color: open ? const Color(0xFF5BD68C) : const Color(0xFFFF6B5B), size: 7),
            const SizedBox(width: 4),
            Text(open ? 'OPEN' : 'CLOSED', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12.5)),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _Stat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(child: Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w900))),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ]),
      );
}

class _BigStat extends StatelessWidget {
  final String emoji, label, value;
  const _BigStat(this.emoji, this.label, this.value);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.all(5),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ]),
          ),
        ]),
      );
}
