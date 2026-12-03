import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../location.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import '../common/password.dart';
import 'rider_order.dart';

/// Delivery partner app: online switch, live GPS sharing, available + active orders, earnings.
class RiderShell extends StatefulWidget {
  const RiderShell({super.key});
  @override
  State<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends State<RiderShell> with WidgetsBindingObserver {
  int _tab = 0;
  Map<String, dynamic>? _dash;
  List<Map<String, dynamic>> _history = [];
  bool _online = false, _switching = false;
  String? _error, _gpsError;
  Timer? _poll, _sendTimer;
  StreamSubscription<Position>? _gpsSub;
  Position? _lastPos;
  Set<int> _seenAvailable = {};

  Api get api => context.read<AppState>().api;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _stopGps();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final r = await api.get('rider/dashboard');
      if (!mounted) return;
      final rider = Map<String, dynamic>.from(r['rider'] as Map);
      final online = rider['online'] == true;
      final avail = mapList(r['available']);
      final ids = avail.map((o) => toI(o['id'])).toSet();
      if (silent && ids.difference(_seenAvailable).isNotEmpty) {
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
        toast(context, '🔔 New delivery order available!');
      }
      _seenAvailable = ids;
      setState(() { _dash = r; _online = online; _error = null; });
      if (online && _gpsSub == null) _startGps();
      if (!online && _gpsSub != null) _stopGps();
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.message);
    }
  }

  Future<void> _loadHistory() async {
    try {
      final r = await api.get('rider/history');
      if (mounted) setState(() => _history = mapList(r['orders']));
    } catch (_) {}
  }

  Future<void> _toggleOnline(bool v) async {
    setState(() => _switching = true);
    try {
      if (v) await LocationHelper.ensurePermission();
      await api.post('rider/online', {'online': v});
      if (!mounted) return;
      setState(() => _online = v);
      if (v) {
        _startGps();
        toast(context, 'You are online. New orders will appear here.');
      } else {
        _stopGps();
      }
      _load(silent: false);
    } on LocationError catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
        if (e.message.contains('blocked')) LocationHelper.openSettings();
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  void _startGps() {
    _gpsSub?.cancel();
    _gpsSub = LocationHelper.stream().listen((p) {
      final first = _lastPos == null;
      _lastPos = p;
      if (first) _sendLocation();
      if (_gpsError != null && mounted) setState(() => _gpsError = null);
    }, onError: (e) {
      if (mounted) setState(() => _gpsError = 'GPS not available – turn on location');
    });
    _sendTimer?.cancel();
    _sendTimer = Timer.periodic(const Duration(seconds: 15), (_) => _sendLocation());
  }

  void _stopGps() {
    _gpsSub?.cancel();
    _gpsSub = null;
    _sendTimer?.cancel();
    _sendTimer = null;
  }

  Future<void> _sendLocation() async {
    final p = _lastPos;
    if (p == null) return;
    try {
      await api.post('rider/location', {'lat': p.latitude, 'lng': p.longitude});
    } catch (_) {}
  }

  Future<void> _accept(Map<String, dynamic> o) async {
    try {
      await api.post('rider/orders/${o['id']}/accept');
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      toast(context, 'Order #${o['order_no']} accepted. Go to the restaurant for pickup.');
      await _load();
      if (mounted) _open(toI(o['id']));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
      _load(silent: true);
    }
  }

  Future<void> _open(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RiderOrderScreen(orderId: id, myPosition: () => _lastPos)));
    _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: [_home(), _historyView(), _profile()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Colors.white,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 1) _loadHistory();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.delivery_dining_outlined), selectedIcon: Icon(Icons.delivery_dining), label: 'Deliveries'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  // ---------------- tabs ----------------
  Widget _home() {
    final d = _dash;
    final cs = Theme.of(context).colorScheme;
    final name = (context.watch<AppState>().user?['name'] ?? '').toString();
    final stats = d == null ? <String, dynamic>{} : Map<String, dynamic>.from(d['stats'] as Map);
    final active = d == null ? <Map<String, dynamic>>[] : mapList(d['active']);
    final avail = d == null ? <Map<String, dynamic>>[] : mapList(d['available']);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.zero, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: _online ? [const Color(0xFF0F5132), const Color(0xFF1F9D55)] : [kDark, const Color(0xFF3A3A3A)]),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hi $name 👋', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(context.watch<AppState>().name, style: const TextStyle(color: Colors.white70)),
                ]),
              ),
              _switching
                  ? const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Transform.scale(scale: 1.25, child: Switch(value: _online, onChanged: _toggleOnline, activeColor: Colors.white, activeTrackColor: const Color(0xFF7BE0A5))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              if (_online) const Pulse(color: Colors.white, size: 7) else const Icon(Icons.circle, size: 10, color: Colors.white38),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_online ? 'You are ONLINE · sharing live location' : 'You are OFFLINE · go online to get orders',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ]),
            if (_gpsError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('⚠️ $_gpsError', style: const TextStyle(color: Color(0xFFFFD29E)))),
          ]),
        ),
        if (_error != null) InfoCard(color: const Color(0xFFFDECEA), child: Text(_error!, style: const TextStyle(color: kRed))),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
          child: Row(children: [
            _stat('Today', '${stats['today_deliveries'] ?? 0}', 'deliveries', Icons.check_circle_outline),
            _stat('Earnings', money(toD(stats['today_earnings'])), 'today', Icons.currency_rupee),
            _stat('Cash', money(toD(stats['today_cash'])), 'collected', Icons.payments_outlined),
          ]),
        ),
        if (d == null && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        if (active.isNotEmpty) ...[
          const SectionTitle('🛵 My active orders'),
          for (var i = 0; i < active.length; i++) FadeIn(index: i, child: _orderCard(active[i], mine: true)),
        ],
        if (_online && d != null && d['pool_enabled'] == true) ...[
          SectionTitle('📦 New orders near you', trailing: Text('${avail.length}', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w900, fontSize: 18))),
          if (avail.isEmpty)
            const InfoCard(child: Row(children: [Text('⏳', style: TextStyle(fontSize: 26)), SizedBox(width: 12), Expanded(child: Text('Waiting for new orders… this screen refreshes automatically.'))])),
          for (var i = 0; i < avail.length; i++) FadeIn(index: i, child: _orderCard(avail[i], mine: false)),
        ],
        if (!_online && active.isEmpty && d != null)
          const EmptyView(emoji: '😴', title: 'You are offline', subtitle: 'Turn the switch ON at the top to start receiving delivery orders.'),
        const SizedBox(height: 30),
      ]),
    );
  }

  Widget _stat(String label, String value, String sub, IconData icon) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: fade(Colors.black, .05), blurRadius: 12)]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
            Text('$label $sub', style: const TextStyle(color: Colors.black54, fontSize: 11.5)),
          ]),
        ),
      );

  Widget _orderCard(Map<String, dynamic> o, {required bool mine}) {
    final cash = toD(o['collect_cash']);
    final cs = Theme.of(context).colorScheme;
    return InfoCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: mine ? () => _open(toI(o['id'])) : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('#${o['order_no']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(width: 8),
              StatusChip(o['status'].toString()),
              const Spacer(),
              Text(money(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ]),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.storefront, size: 18, color: Colors.black54),
              const SizedBox(width: 6),
              Expanded(child: Text('Pickup: ${(o['store'] as Map?)?['address'] ?? ''}', style: const TextStyle(color: Colors.black87))),
            ]),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.location_on, size: 18, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(child: Text('Drop: ${o['address'] ?? ''}${(o['landmark'] ?? '').toString().isNotEmpty ? ', ${o['landmark']}' : ''}, ${o['city'] ?? ''} ${o['pincode'] ?? ''}')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              if (cash > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(10)),
                  child: Text('💵 Collect ${money(cash)}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF8A5A00))),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: fade(kGreen, .12), borderRadius: BorderRadius.circular(10)),
                  child: const Text('✅ Prepaid', style: TextStyle(fontWeight: FontWeight.w800, color: kGreen)),
                ),
              const Spacer(),
              if (mine)
                FilledButton.icon(onPressed: () => _open(toI(o['id'])), icon: const Icon(Icons.arrow_forward), label: const Text('Open'))
              else
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kGreen),
                  onPressed: () => _accept(o),
                  icon: const Icon(Icons.check),
                  label: const Text('Accept'),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _historyView() => Scaffold(
        appBar: AppBar(title: const Text('Delivery history', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.white, surfaceTintColor: Colors.white),
        body: RefreshIndicator(
          onRefresh: _loadHistory,
          child: _history.isEmpty
              ? ListView(children: const [SizedBox(height: 60), EmptyView(emoji: '📭', title: 'No deliveries yet')])
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 12),
                  itemCount: _history.length,
                  itemBuilder: (_, i) {
                    final o = _history[i];
                    return FadeIn(
                      index: i,
                      child: InfoCard(
                        child: Row(children: [
                          Text(o['status'] == 'delivered' ? '✅' : '❌', style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('#${o['order_no']} · ${o['city'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text(niceDate((o['delivered_at'] ?? o['created_at'])?.toString()), style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
                            ]),
                          ),
                          Text(money(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      );

  Widget _profile() {
    final s = context.watch<AppState>();
    final u = s.user ?? const {};
    final stats = _dash == null ? <String, dynamic>{} : Map<String, dynamic>.from(_dash!['stats'] as Map);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: ListView(padding: const EdgeInsets.only(top: 12), children: [
        InfoCard(
          child: Row(children: [
            const CircleAvatar(radius: 30, backgroundColor: kCream, child: Text('🛵', style: TextStyle(fontSize: 30))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${u['name'] ?? ''}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                Text('${u['mobile'] ?? ''}', style: const TextStyle(color: Colors.black54)),
                if ((u['vehicle'] ?? '').toString().isNotEmpty) Text('${u['vehicle']}', style: const TextStyle(color: Colors.black54)),
              ]),
            ),
          ]),
        ),
        InfoCard(
          child: Column(children: [
            _kv('Deliveries this week', '${stats['week_deliveries'] ?? 0}'),
            _kv('Earnings this week', money(toD(stats['week_earnings']))),
            _kv('Payout per delivery', money(toD(stats['fee_per_delivery']))),
          ]),
        ),
        InfoCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Change password'), trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen()))),
            ListTile(leading: const Icon(Icons.call_outlined), title: const Text('Call restaurant'), trailing: const Icon(Icons.chevron_right),
                onTap: () => callNumber(context, s.restaurant['phone']?.toString())),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(50)),
            onPressed: () async {
              _stopGps();
              await s.logout();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ),
      ]),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [Expanded(child: Text(k, style: const TextStyle(color: Colors.black54))), Text(v, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))]),
      );
}
