import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../config.dart';
import '../../location.dart';
import '../../models.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

/// Saved addresses. With [pick] = true, tapping an address returns it.
class AddressBook extends StatefulWidget {
  final bool pick;
  const AddressBook({super.key, this.pick = false});
  @override
  State<AddressBook> createState() => _AddressBookState();
}

class _AddressBookState extends State<AddressBook> {
  List<Map<String, dynamic>> _list = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await context.read<AppState>().api.get('addresses');
      if (mounted) setState(() => _list = mapList(r['addresses']));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    try {
      await context.read<AppState>().api.post('addresses/delete', {'id': a['id']});
      _load();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _add() async {
    final saved = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => const AddressForm()));
    if (saved == null || !mounted) return;
    if (widget.pick) {
      Navigator.pop(context, saved);
    } else {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.pick ? 'Choose address' : 'My addresses', style: const TextStyle(fontWeight: FontWeight.w900))),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add_location_alt), label: const Text('Add new address')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _list.isEmpty
              ? EmptyView(emoji: '📍', title: 'No saved addresses', subtitle: 'Add your home or work address for faster delivery', action: FilledButton(onPressed: _add, child: const Text('Add address')))
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 12, bottom: 100),
                  itemCount: _list.length,
                  itemBuilder: (_, i) {
                    final a = _list[i];
                    final label = a['label'].toString();
                    return FadeIn(
                      index: i,
                      child: InfoCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          onTap: widget.pick ? () => Navigator.pop(context, a) : null,
                          leading: Icon(label == 'Work' ? Icons.work_outline : (label == 'Home' ? Icons.home_outlined : Icons.location_on_outlined)),
                          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('${a['address']}${(a['landmark'] ?? '').toString().isNotEmpty ? ', ${a['landmark']}' : ''}, ${a['city']} - ${a['pincode']}'),
                          trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(a)),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

/// New address with a map pin (OpenStreetMap). Tap the map or use GPS to set the exact spot.
class AddressForm extends StatefulWidget {
  const AddressForm({super.key});
  @override
  State<AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<AddressForm> {
  final _map = MapController();
  LatLng? _pin;
  String _label = 'Home';
  bool _busy = false, _locating = false;
  final _address = TextEditingController(), _landmark = TextEditingController(), _city = TextEditingController(), _pincode = TextEditingController();

  @override
  void initState() {
    super.initState();
    final r = context.read<AppState>().restaurant;
    _city.text = (r['city'] ?? '').toString();
    final lat = toDN(r['lat']), lng = toDN(r['lng']);
    if (lat != null && lng != null) _start = LatLng(lat, lng);
    WidgetsBinding.instance.addPostFrameCallback((_) => _useGps(silent: true));
  }

  @override
  void dispose() {
    _address.dispose();
    _landmark.dispose();
    _city.dispose();
    _pincode.dispose();
    super.dispose();
  }

  LatLng _start = const LatLng(26.8467, 80.9462);

  Future<void> _useGps({bool silent = false}) async {
    setState(() => _locating = true);
    try {
      final p = await LocationHelper.current();
      if (!mounted) return;
      setState(() => _pin = LatLng(p.latitude, p.longitude));
      try {
        _map.move(_pin!, 17);
      } catch (_) {}
    } on LocationError catch (e) {
      if (!silent && mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (!silent && mounted) toast(context, 'Could not get your location', error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (_address.text.trim().isEmpty || _city.text.trim().isEmpty || !RegExp(r'^\d{6}$').hasMatch(_pincode.text.trim())) {
      toast(context, 'Enter house/street, city and a 6-digit pincode', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await context.read<AppState>().api.post('addresses', {
        'label': _label,
        'address': _address.text.trim(),
        'landmark': _landmark.text.trim(),
        'city': _city.text.trim(),
        'pincode': _pincode.text.trim(),
        'lat': _pin?.latitude,
        'lng': _pin?.longitude,
      });
      final list = mapList(r['addresses']);
      if (mounted) Navigator.pop(context, list.isNotEmpty ? list.first : null);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Add address', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(children: [
        SizedBox(
          height: 280,
          child: Stack(children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _pin ?? _start,
                initialZoom: 15,
                onTap: (_, p) => setState(() => _pin = p),
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: AppConfig.packageId),
                if (_pin != null)
                  MarkerLayer(markers: [
                    Marker(point: _pin!, width: 50, height: 50, alignment: Alignment.topCenter, child: Icon(Icons.location_pin, size: 50, color: cs.primary)),
                  ]),
              ],
            ),
            Positioned(
              left: 12,
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: const Text('📍 Tap on the map to set your exact door location', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: FloatingActionButton.small(
                heroTag: 'gps',
                onPressed: _locating ? null : () => _useGps(),
                child: _locating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location),
              ),
            ),
            const Positioned(left: 6, bottom: 4, child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.black54))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, children: [
              for (final l in const ['Home', 'Work', 'Other'])
                ChoiceChip(label: Text(l), selected: _label == l, onSelected: (_) => setState(() => _label = l), selectedColor: fade(cs.primary, .18)),
            ]),
            const SizedBox(height: 14),
            TextField(controller: _address, maxLength: 255, decoration: field('House no., street, area *', icon: Icons.home_outlined)),
            const SizedBox(height: 6),
            TextField(controller: _landmark, decoration: field('Landmark (near temple, school…)', icon: Icons.flag_outlined)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _city, decoration: field('City / village *'))),
              const SizedBox(width: 10),
              SizedBox(width: 130, child: TextField(controller: _pincode, keyboardType: TextInputType.number, maxLength: 6, decoration: field('Pincode *').copyWith(counterText: ''))),
            ]),
            const SizedBox(height: 18),
            BigButton(label: 'Save address', icon: Icons.check, loading: _busy, onTap: _save),
          ]),
        ),
      ]),
    );
  }
}
