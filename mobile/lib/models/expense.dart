class Expense {
  Expense({
    this.id,
    required this.amount,
    this.currency = 'UZS',
    this.category = 'Boshqa',
    this.note = '',
    this.source = 'manual',
    this.createdAt,
  });

  final int? id;
  final double amount;
  final String currency, category, note, source;
  final String? createdAt; // ISO 8601 with offset; null means "now"

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
    id: j['id'] as int?,
    amount: (j['amount'] as num).toDouble(),
    currency: j['currency'] as String,
    category: j['category'] as String,
    note: j['note'] as String? ?? '',
    source: j['source'] as String? ?? 'manual',
    createdAt: j['created_at'] as String?,
  );

  Map<String, dynamic> toJson({bool patch = false}) => {
    'amount': amount,
    'currency': currency,
    'category': category,
    'note': note,
    if (!patch) 'source': source,
    if (createdAt != null) 'created_at': createdAt,
  };
}
