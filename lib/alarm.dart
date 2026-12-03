import 'package:flutter/services.dart';

/// Loud looping new-order alarm (native Android MediaPlayer, see MainActivity.kt)
class OrderAlarm {
  static const _ch = MethodChannel('restro/alarm');
  static bool _on = false;
  static bool get isOn => _on;

  static Future<void> start() async {
    if (_on) return;
    _on = true;
    try {
      await _ch.invokeMethod('start');
    } catch (_) {}
    HapticFeedback.heavyImpact();
  }

  static Future<void> stop() async {
    if (!_on) return;
    _on = false;
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }
}
