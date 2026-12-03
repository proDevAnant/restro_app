import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _cur = TextEditingController(), _new = TextEditingController(), _conf = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _cur.dispose();
    _new.dispose();
    _conf.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_new.text.length < 6) {
      toast(context, 'New password must be at least 6 characters', error: true);
      return;
    }
    if (_new.text != _conf.text) {
      toast(context, 'Passwords do not match', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AppState>().api.post('me/password', {'current': _cur.text, 'new': _new.text});
      if (!mounted) return;
      toast(context, 'Password changed');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Change password', style: TextStyle(fontWeight: FontWeight.w900))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: _cur, obscureText: true, decoration: field('Current password', icon: Icons.lock_outline)),
          const SizedBox(height: 12),
          TextField(controller: _new, obscureText: true, decoration: field('New password', icon: Icons.lock_reset)),
          const SizedBox(height: 12),
          TextField(controller: _conf, obscureText: true, decoration: field('Confirm new password', icon: Icons.lock_reset)),
          const SizedBox(height: 20),
          BigButton(label: 'Change password', loading: _busy, onTap: _save, icon: Icons.check),
        ]),
      );
}
