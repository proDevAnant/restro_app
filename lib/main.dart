import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'models.dart';
import 'screens/auth/login.dart';
import 'screens/customer/order_track.dart';
import 'screens/customer/shell.dart';
import 'screens/owner/owner_order.dart';
import 'screens/owner/owner_shell.dart';
import 'screens/rider/rider_order.dart';
import 'screens/rider/rider_shell.dart';
import 'state.dart';
import 'util.dart';
import 'widgets/common.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  final state = AppState();
  state.showBanner = (title, body) {
    messengerKey.currentState?.hideCurrentSnackBar();
    messengerKey.currentState?.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kDark,
      duration: const Duration(seconds: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Row(children: [
        const Text('🔔', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
            if (body.isNotEmpty) Text(body, style: const TextStyle(color: Colors.white70)),
          ]),
        ),
      ]),
    ));
  };
  runApp(ChangeNotifierProvider.value(value: state..boot(), child: const RestroApp()));
}

class RestroApp extends StatelessWidget {
  const RestroApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final accent = hexColor(s.restaurant['accent_color']?.toString(), const Color(0xFFE87932));
    return MaterialApp(
      title: s.name.isEmpty ? AppConfig.appName : s.name,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: accent, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF8F5F1),
        visualDensity: VisualDensity.standard,
      ),
      home: const RootGate(),
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    Widget child;
    switch (s.phase) {
      case Phase.loading:
        child = const SplashView(key: ValueKey('splash'));
        break;
      case Phase.error:
        child = Scaffold(
          key: const ValueKey('err'),
          body: EmptyView(
            emoji: '📡',
            title: 'Could not connect',
            subtitle: s.error,
            action: FilledButton.icon(onPressed: s.boot, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ),
        );
        break;
      case Phase.loggedOut:
        child = const LoginScreen(key: ValueKey('login'));
        break;
      case Phase.ready:
        child = PushOpener(
          key: ValueKey('ready-${s.role}'),
          child: s.isOwner ? const OwnerShell() : (s.isRider ? const RiderShell() : const CustomerShell()),
        );
        break;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .97, end: 1.0).animate(a), child: c)),
      child: child,
    );
  }
}

/// Opens the right screen when the user taps a push notification
class PushOpener extends StatelessWidget {
  final Widget child;
  const PushOpener({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final data = s.pendingOpen;
    if (data != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (s.pendingOpen == null) return;
        s.pendingOpen = null;
        final nav = navigatorKey.currentState;
        if (nav == null || data['type'] != 'order') return;
        final no = (data['order_no'] ?? '').toString();
        final id = toI(data['order_id']);
        if (s.isOwner && id > 0) {
          nav.push(MaterialPageRoute(builder: (_) => OwnerOrderScreen(orderId: id)));
        } else if (s.isRider && id > 0) {
          nav.push(MaterialPageRoute(builder: (_) => RiderOrderScreen(orderId: id, myPosition: () => null)));
        } else if (!s.isOwner && !s.isRider && no.isNotEmpty) {
          nav.push(MaterialPageRoute(builder: (_) => OrderTrack(orderNo: no)));
        }
      });
    }
    return child;
  }
}

class SplashView extends StatelessWidget {
  const SplashView({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kDark,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, c) => Transform.scale(scale: v, child: c),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: const Color(0xFFE87932), borderRadius: BorderRadius.circular(28)),
              alignment: Alignment.center,
              child: const Text('🍲', style: TextStyle(fontSize: 48)),
            ),
          ),
          const SizedBox(height: 22),
          const Text(AppConfig.appName, style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFE87932))),
        ]),
      ),
    );
  }
}
