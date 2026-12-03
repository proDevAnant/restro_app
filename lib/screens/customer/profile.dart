import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';
import '../common/password.dart';
import 'address.dart';
import 'booking.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<void> _edit(BuildContext context) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: (s.user?['name'] ?? '').toString());
    final email = TextEditingController(text: (s.user?['email'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: field('Name', icon: Icons.person_outline)),
          const SizedBox(height: 10),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: field('Email (optional)', icon: Icons.email_outlined)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
      ),
    );
    if (ok != true) return;
    try {
      final r = await s.api.post('me', {'name': name.text.trim(), 'email': email.text.trim()});
      s.updateUser(Map<String, dynamic>.from(r['user'] as Map));
      if (context.mounted) toast(context, 'Profile updated');
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user ?? const {};
    final r = s.restaurant;
    final cs = Theme.of(context).colorScheme;
    final name = (u['name'] ?? '').toString();
    Widget tile(IconData i, String t, VoidCallback onTap, {String? sub}) => ListTile(
          leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: fade(cs.primary, .1), borderRadius: BorderRadius.circular(12)), child: Icon(i, color: cs.primary)),
          title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: sub == null ? null : Text(sub),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 24, 20, 26),
          decoration: const BoxDecoration(color: kDark, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
          child: Row(children: [
            CircleAvatar(radius: 32, backgroundColor: cs.primary, child: Text(name.isEmpty ? '🙂' : name[0].toUpperCase(), style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.w900))),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                Text('${u['mobile'] ?? ''}', style: const TextStyle(color: Colors.white70)),
                if (toIntSafe(u['loyalty_points']) > 0) Text('🎖️ ${u['loyalty_points']} loyalty points', style: const TextStyle(color: Color(0xFFFFD29E))),
              ]),
            ),
            IconButton(onPressed: () => _edit(context), icon: const Icon(Icons.edit, color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 16),
        InfoCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            tile(Icons.location_on_outlined, 'My addresses', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressBook()))),
            tile(Icons.event_seat_outlined, 'Book a table', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookingScreen())), sub: 'Reserve & see your bookings'),
            tile(Icons.receipt_long_outlined, 'My orders', () => s.goTab(2)),
            tile(Icons.lock_outline, 'Change password', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen()))),
            tile(Icons.translate, s.api.lang == 'hi' ? 'Language: हिंदी' : 'Language: English', () async {
              await s.setLang(s.api.lang == 'hi' ? 'en' : 'hi');
              if (context.mounted) toast(context, 'Menu language changed');
            }, sub: 'Dish names in Hindi / English'),
          ]),
        ),
        InfoCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            tile(Icons.call_outlined, 'Call restaurant', () => callNumber(context, r['phone']?.toString()), sub: r['phone']?.toString()),
            if ((r['whatsapp'] ?? '').toString().isNotEmpty)
              tile(Icons.chat_outlined, 'Chat on WhatsApp', () {
                final n = r['whatsapp'].toString().replaceAll(RegExp(r'\D'), '');
                openLink(context, 'https://wa.me/${n.length == 10 ? '91$n' : n}');
              }),
            tile(Icons.public, 'Visit website', () => openLink(context, (r['website'] ?? '').toString())),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(50)),
            onPressed: () => s.logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ),
        Center(child: Text('${r['name'] ?? ''} · ${r['address'] ?? ''}', style: const TextStyle(color: Colors.black38, fontSize: 12))),
        const SizedBox(height: 30),
      ]),
    );
  }
}

int toIntSafe(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;
