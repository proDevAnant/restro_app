import 'package:flutter/material.dart';

import '../util.dart';

const kCream = Color(0xFFFFF7ED);
const kDark = Color(0xFF171717);
const kGreen = Color(0xFF1F9D55);
const kRed = Color(0xFFD63C2F);

/// Network food photo with a soft gradient + emoji fallback.
class FoodImage extends StatelessWidget {
  final String? url;
  final double? width, height;
  final double radius;
  final String emoji;
  const FoodImage({super.key, this.url, this.width, this.height, this.radius = 16, this.emoji = '🍽️'});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFF7ED), Color(0xFFFDE3C7)])),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: (height ?? 80) * 0.38)),
    );
    final u = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: (u == null || u.isEmpty)
          ? fallback
          : Image.network(
              u,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
              loadingBuilder: (c, child, p) => p == null ? child : Stack(children: [fallback, const Positioned.fill(child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))))]),
            ),
    );
  }
}

class VegMark extends StatelessWidget {
  final bool veg;
  final double size;
  const VegMark(this.veg, {super.key, this.size = 15});
  @override
  Widget build(BuildContext context) {
    final c = veg ? kGreen : const Color(0xFFA5281B);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(border: Border.all(color: c, width: 1.6), borderRadius: BorderRadius.circular(3)),
      alignment: Alignment.center,
      child: veg
          ? Container(width: size * .45, height: size * .45, decoration: BoxDecoration(color: c, shape: BoxShape.circle))
          : Icon(Icons.change_history, size: size * .6, color: c),
    );
  }
}

/// Fade + slide-up entrance, staggered by [index].
class FadeIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeIn({super.key, required this.child, this.index = 0});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + (index.clamp(0, 10) * 60)),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: c)),
      child: child,
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback onAdd, onRemove;
  final bool compact;
  const QtyStepper({super.key, required this.qty, required this.onAdd, required this.onRemove, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = compact ? 34.0 : 40.0;
    return Container(
      height: h,
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: fade(cs.primary, .35), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _b(Icons.remove, onRemove, h),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: SizedBox(
              key: ValueKey(qty),
              width: 26,
              child: Text('$qty', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        ),
        _b(Icons.add, onAdd, h),
      ]),
    );
  }

  Widget _b(IconData i, VoidCallback f, double h) => InkWell(
      onTap: f, borderRadius: BorderRadius.circular(12), child: SizedBox(width: h * .85, height: h, child: Icon(i, color: Colors.white, size: 18)));
}

class AddButton extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  const AddButton({super.key, required this.onTap, this.label = 'ADD'});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 3,
      shadowColor: fade(Colors.black, .2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: fade(cs.primary, .5))),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800, letterSpacing: .6)),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: kDark))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyView extends StatelessWidget {
  final String emoji, title, subtitle;
  final Widget? action;
  const EmptyView({super.key, required this.emoji, required this.title, this.subtitle = '', this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .4, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, c) => Transform.scale(scale: v, child: c),
              child: Text(emoji, style: const TextStyle(fontSize: 64)),
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            if (subtitle.isNotEmpty) ...[const SizedBox(height: 6), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54))],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fade(c, .12), borderRadius: BorderRadius.circular(20)),
      child: Text(statusLabel(status), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// Big primary button with a spinner while [loading].
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final IconData? icon;
  final Color? color;
  const BigButton({super.key, required this.label, this.onTap, this.loading = false, this.icon, this.color});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: color ?? cs.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        onPressed: loading ? null : onTap,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: loading
              ? const SizedBox(key: ValueKey('l'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
              : Row(key: const ValueKey('t'), mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (icon != null) ...[Icon(icon), const SizedBox(width: 8)],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ]),
        ),
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  const InfoCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: fade(Colors.black, .06), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: child,
      );
}

/// Pulsing dot (used for "live" indicators and the rider marker)
class Pulse extends StatefulWidget {
  final Color color;
  final double size;
  const Pulse({super.key, this.color = kGreen, this.size = 10});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => SizedBox(
          width: widget.size * 2.6,
          height: widget.size * 2.6,
          child: Stack(alignment: Alignment.center, children: [
            Container(
              width: widget.size * (1 + 1.6 * _c.value),
              height: widget.size * (1 + 1.6 * _c.value),
              decoration: BoxDecoration(shape: BoxShape.circle, color: fade(widget.color, .45 * (1 - _c.value))),
            ),
            Container(width: widget.size, height: widget.size, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color)),
          ]),
        ),
      );
}
