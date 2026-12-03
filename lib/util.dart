import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

String money(num v) {
  final d = v.toDouble();
  final s = d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
  return '₹$s';
}

Color hexColor(String? hex, Color fallback) {
  if (hex == null) return fallback;
  final h = hex.replaceAll('#', '');
  if (h.length != 6) return fallback;
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

Color fade(Color c, double opacity) => c.withAlpha((opacity.clamp(0, 1) * 255).round());

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-12-03 08:26:01" -> "03 Dec, 08:26 AM"
String niceDate(String? s, {bool time = true}) {
  if (s == null || s.length < 10) return '';
  final d = DateTime.tryParse(s.replaceFirst(' ', 'T'));
  if (d == null) return s;
  final day = d.day.toString().padLeft(2, '0');
  var out = '$day ${_months[d.month - 1]}';
  if (time) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    out += ', ${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
  return out;
}

String statusLabel(String s) => const {
      'received': 'Order Received',
      'accepted': 'Order Accepted',
      'preparing': 'Preparing Food',
      'ready': 'Ready for Pickup',
      'out_for_delivery': 'Out for Delivery',
      'delivered': 'Delivered',
      'cancelled': 'Cancelled',
    }[s] ??
    s;

Color statusColor(String s) => const {
      'received': Color(0xFFB26A00),
      'accepted': Color(0xFF1D4ED8),
      'preparing': Color(0xFFC2570C),
      'ready': Color(0xFF6D28D9),
      'out_for_delivery': Color(0xFF0F766E),
      'delivered': Color(0xFF17643A),
      'cancelled': Color(0xFFA3241A),
    }[s] ??
    Colors.grey;

String payLabel(String m) => const {
      'cod': 'Cash on Delivery',
      'cash_restaurant': 'Cash at Restaurant',
      'upi': 'UPI Payment',
      'online': 'Online Payment',
    }[m] ??
    m;

String typeLabel(String t) => const {'delivery': 'Home Delivery', 'pickup': 'Takeaway / Pickup', 'dinein': 'Dine-in'}[t] ?? t;

IconData typeIcon(String t) => const {
      'delivery': Icons.delivery_dining,
      'pickup': Icons.shopping_bag_outlined,
      'dinein': Icons.restaurant,
    }[t] ??
    Icons.receipt_long;

Future<void> openLink(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) toast(context, 'Could not open the app for this link.', error: true);
}

Future<void> callNumber(BuildContext context, String? number) async {
  if (number == null || number.isEmpty) return;
  await openLink(context, 'tel:$number');
}

void toast(BuildContext context, String msg, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Row(children: [
      Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(child: Text(msg)),
    ]),
    backgroundColor: error ? const Color(0xFFD63C2F) : const Color(0xFF171717),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    duration: Duration(milliseconds: error ? 3500 : 1800),
  ));
}

InputDecoration field(String label, {IconData? icon, String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon),
      filled: true,
      fillColor: const Color(0xFFFFF7ED),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
