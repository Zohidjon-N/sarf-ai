import 'package:flutter_test/flutter_test.dart';
import 'package:sarf_ai/core/budget.dart';
import 'package:sarf_ai/core/format.dart';

void main() {
  test('money', () {
    expect(money(1234567, 'UZS'), '1 234 567 UZS');
    expect(money(12.5, 'USD'), '12.50 USD');
  });
  test('percent', () {
    expect(percent(988, 1000), '98.8%');
    expect(percent(1, 100000), '<0.1%');
    expect(percent(99999, 100000), '>99.9%');
    expect(percent(5, 5), '100.0%');
  });
  test('budgetLevel', () {
    expect(budgetLevel(74.99, 100), BudgetLevel.ok);
    expect(budgetLevel(75, 100), BudgetLevel.warning);
    expect(budgetLevel(99.99, 100), BudgetLevel.warning);
    expect(budgetLevel(100, 100), BudgetLevel.over);
  });
  test('parseAmount', () {
    expect(parseAmount('45 000'), 45000);
    expect(parseAmount('45,000'), 45000);
    expect(parseAmount('12,5'), 12.5);
    expect(parseAmount('abc'), null);
    expect(parseAmount('0'), null);
  });
}
