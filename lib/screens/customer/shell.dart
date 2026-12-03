import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state.dart';
import '../../util.dart';
import 'cart.dart';
import 'home.dart';
import 'menu.dart';
import 'orders.dart';
import 'profile.dart';

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final showCart = s.cartCount > 0 && s.tab != 2 && s.tab != 3;
    return Scaffold(
      body: Stack(children: [
        IndexedStack(index: s.tab, children: const [HomeTab(), MenuTab(), OrdersTab(), ProfileTab()]),
        Positioned(
          left: 12,
          right: 12,
          bottom: 10,
          child: AnimatedSlide(
            offset: showCart ? Offset.zero : const Offset(0, 2),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: showCart ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: Material(
                color: cs.primary,
                borderRadius: BorderRadius.circular(18),
                elevation: 8,
                shadowColor: fade(cs.primary, .5),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: showCart ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Row(children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.cartCount} item${s.cartCount == 1 ? '' : 's'} | ${money(s.cartTotal)}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                        const Text('Extra charges may apply', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      ]),
                      const Spacer(),
                      const Text('View Cart', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(width: 6),
                      const Icon(Icons.shopping_bag, color: Colors.white),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: s.tab,
        onDestinationSelected: (i) => s.goTab(i),
        backgroundColor: Colors.white,
        indicatorColor: fade(cs.primary, .15),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.restaurant_menu_outlined), selectedIcon: Icon(Icons.restaurant_menu), label: 'Menu'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
