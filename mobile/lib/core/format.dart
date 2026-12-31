/// 1234567.5 -> "1 234 567.50"
String money(num value, String currency) {
  final parts = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ');
  return '${[whole, ...parts.skip(1)].join('.')} $currency';
}

/// Accepts "45 000", "45,000", "12,5". Returns null if not a positive number.
double? parseAmount(String input) {
  var s = input.replaceAll(RegExp(r'\s'), '');
  if (RegExp(r'^[1-9]\d{0,2}([.,]\d{3})+$').hasMatch(s)) s = s.replaceAll(RegExp('[.,]'), '');
  final value = double.tryParse(s.replaceAll(',', '.'));
  return value != null && value >= 0.01 && value < 1e12 ? value : null;
}
