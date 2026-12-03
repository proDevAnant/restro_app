import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  DateTime _date = DateTime.now();
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  int _guests = 2;
  bool _busy = false;
  final _req = TextEditingController();
  List<Map<String, dynamic>> _list = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _req.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await context.read<AppState>().api.get('bookings');
      if (mounted) setState(() => _list = mapList(r['bookings']));
    } catch (_) {}
  }

  String get _dateStr => '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
  String get _timeStr => '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final r = await context.read<AppState>().api.post('bookings', {'date': _dateStr, 'time': _timeStr, 'guests': _guests, 'special_request': _req.text.trim()});
      if (!mounted) return;
      setState(() => _list = mapList(r['bookings']));
      _req.clear();
      toast(context, 'Booking request sent! The restaurant will confirm soon.');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget pickTile(IconData i, String label, String value, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kCream, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Icon(i, color: cs.primary),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12)), Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))]),
              ]),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Book a table', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
        FadeIn(
          child: InfoCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('🍽️ Reserve your table', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              Row(children: [
                pickTile(Icons.calendar_month, 'Date', niceDate('$_dateStr 00:00:00', time: false), () async {
                  final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateUtils.dateOnly(DateTime.now()), lastDate: DateTime.now().add(const Duration(days: 90)));
                  if (d != null) setState(() => _date = d);
                }),
                const SizedBox(width: 10),
                pickTile(Icons.schedule, 'Time', _time.format(context), () async {
                  final t = await showTimePicker(context: context, initialTime: _time);
                  if (t != null) setState(() => _time = t);
                }),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                const Expanded(child: Text('Guests', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                QtyStepper(qty: _guests, onAdd: () => setState(() => _guests = (_guests + 1).clamp(1, 50)), onRemove: () => setState(() => _guests = (_guests - 1).clamp(1, 50))),
              ]),
              const SizedBox(height: 16),
              TextField(controller: _req, maxLength: 500, decoration: field('Special request (birthday cake, window seat…)', icon: Icons.cake_outlined)),
              const SizedBox(height: 6),
              BigButton(label: 'Request booking', icon: Icons.event_available, loading: _busy, onTap: _submit),
            ]),
          ),
        ),
        if (_list.isNotEmpty) const SectionTitle('My bookings'),
        for (var i = 0; i < _list.length; i++)
          FadeIn(
            index: i,
            child: InfoCard(
              child: Row(children: [
                Container(
                  width: 54,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(color: kDark, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Text(_list[i]['date'].toString().substring(8, 10), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    Text(niceDate('${_list[i]['date']} 00:00:00', time: false).substring(3), style: TextStyle(color: cs.primary, fontSize: 11, fontWeight: FontWeight.w700)),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_list[i]['time']} · ${_list[i]['guests']} guests', style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (_list[i]['table_no'] != null) Text('Table ${_list[i]['table_no']}', style: const TextStyle(color: Colors.black54)),
                  ]),
                ),
                _statusBadge(_list[i]['status'].toString()),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _statusBadge(String st) {
    final c = {'accepted': kGreen, 'completed': kGreen, 'rejected': kRed, 'cancelled': kRed}[st] ?? const Color(0xFFB26A00);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fade(c, .12), borderRadius: BorderRadius.circular(20)),
      child: Text(st[0].toUpperCase() + st.substring(1), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}
