import 'package:flutter_test/flutter_test.dart';
import 'package:sarf_ai/core/format.dart';

void main() {
  test('money', () {
    expect(money(1234567, 'UZS'), '1 234 567 UZS');
    expect(money(12.5, 'USD'), '12.50 USD');
  });
  test('parseAmount', () {
    expect(parseAmount('45 000'), 45000);
    expect(parseAmount('45,000'), 45000);
    expect(parseAmount('12,5'), 12.5);
    expect(parseAmount('abc'), null);
    expect(parseAmount('0'), null);
  });
}
