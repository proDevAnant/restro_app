import 'package:flutter_test/flutter_test.dart';
import 'package:restro_app/util.dart';

void main() {
  test('money formats rupees', () {
    expect(money(250), '₹250');
    expect(money(99.5), '₹99.50');
  });
  test('date formatting', () {
    expect(niceDate('2026-12-03 08:26:01'), '03 Dec, 08:26 AM');
  });
}
