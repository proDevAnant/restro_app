import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api.dart';
import '../../state.dart';
import '../../util.dart';
import '../../widgets/common.dart';

/// One login for everyone: the server decides if this mobile is a customer or a delivery partner.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _register = false, _busy = false, _hide = true;
  final _name = TextEditingController(), _mobile = TextEditingController(), _pass = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = context.read<AppState>();
    final raw = _mobile.text.trim();
    final isEmail = !_register && raw.contains('@');
    final mobile = isEmail ? raw : raw.replaceAll(RegExp(r'\D'), '');
    if (!isEmail && mobile.length < 10) { toast(context, 'Enter your 10-digit mobile number', error: true); return; }
    if (_pass.text.length < 6) { toast(context, 'Password must be at least 6 characters', error: true); return; }
    if (_register && _name.text.trim().isEmpty) { toast(context, 'Enter your name', error: true); return; }
    setState(() => _busy = true);
    try {
      if (_register) {
        await s.register(_name.text.trim(), mobile, _pass.text);
      } else {
        await s.login(mobile, _pass.text);
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final cover = s.restaurant['cover']?.toString();
    return Scaffold(
      backgroundColor: kDark,
      body: Stack(children: [
        Positioned.fill(child: Opacity(opacity: .45, child: FoodImage(url: cover, radius: 0, height: 900, emoji: '🍛'))),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [fade(kDark, .2), fade(kDark, .85), kDark]),
            ),
          ),
        ),
        SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(22, 40, 22, 30), children: [
            FadeIn(
              child: Column(children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(26)),
                  clipBehavior: Clip.antiAlias,
                  child: (s.restaurant['logo'] != null)
                      ? FoodImage(url: s.restaurant['logo']?.toString(), radius: 0, emoji: '🍽️')
                      : const Center(child: Text('🍽️', style: TextStyle(fontSize: 40))),
                ),
                const SizedBox(height: 16),
                Text(s.name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(s.restaurant['tagline']?.toString() ?? '', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
              ]),
            ),
            const SizedBox(height: 34),
            FadeIn(
              index: 2,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_register ? 'Create account' : 'Login', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(_register ? 'Order in seconds & track live' : 'Customers, delivery partners & restaurant owner login here',
                        style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 18),
                    if (_register) ...[
                      TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: field('Your name', icon: Icons.person_outline)),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _mobile,
                      keyboardType: _register ? TextInputType.phone : TextInputType.emailAddress,
                      maxLength: _register ? 13 : 150,
                      decoration: field(_register ? 'Mobile number' : 'Mobile number (owner: mobile or email)', icon: Icons.phone_iphone).copyWith(counterText: ''),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: _hide,
                      onSubmitted: (_) => _submit(),
                      decoration: field('Password', icon: Icons.lock_outline).copyWith(
                        suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    BigButton(label: _register ? 'Create account' : 'Login', loading: _busy, onTap: _submit, icon: Icons.arrow_forward),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => setState(() => _register = !_register),
                      child: Text(_register ? 'Already have an account? Login' : 'New customer? Create account'),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (s.restaurant['phone'] != null)
              Center(
                child: TextButton.icon(
                  onPressed: () => callNumber(context, s.restaurant['phone']?.toString()),
                  icon: const Icon(Icons.call, color: Colors.white70),
                  label: Text('Need help? Call ${s.restaurant['phone']}', style: const TextStyle(color: Colors.white70)),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
