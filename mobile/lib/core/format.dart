/// 1234567.5 -> "1 234 567.50"
String money(num value, String currency) => '${amountText(value)} $currency';

/// The same without the currency.
String amountText(num value) {
  final parts = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ');
  return [whole, ...parts.skip(1)].join('.');
}

/// Accepts "45 000", "45,000", "12,5". Returns null if not a positive number.
double? parseAmount(String input) {
  var s = input.replaceAll(RegExp(r'\s'), '');
  if (RegExp(r'^[1-9]\d{0,2}([.,]\d{3})+$').hasMatch(s)) s = s.replaceAll(RegExp('[.,]'), '');
  final value = double.tryParse(s.replaceAll(',', '.'));
  return value != null && value >= 0.01 && value < 1e12 ? value : null;
}

/// Share of [total] with one decimal. Never shows a real amount as 0% or a partial one as 100%.
String percent(num part, num total) {
  if (total <= 0 || part <= 0) return '0%';
  final share = part / total * 100;
  if (share < 0.1) return '<0.1%';
  if (share > 99.9 && part < total) return '>99.9%';
  return '${share.toStringAsFixed(1)}%';
}
