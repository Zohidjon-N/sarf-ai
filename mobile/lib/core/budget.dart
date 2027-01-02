/// Currency -> period ("daily", "monthly", "yearly") -> limit.
typedef Budgets = Map<String, Map<String, double>>;

const budgetPeriods = ['daily', 'monthly', 'yearly'];
const currencies = ['UZS', 'USD', 'EUR', 'RUB'];

enum BudgetLevel { ok, warning, over }

/// Below 75% is ok, 75% up to the limit is a warning, 100% or more is over.
/// Compared in cents so that float sums cannot flip the result.
BudgetLevel budgetLevel(double spent, double limit) {
  final s = (spent * 100).round(), l = (limit * 100).round();
  if (s >= l) return BudgetLevel.over;
  return s * 4 >= l * 3 ? BudgetLevel.warning : BudgetLevel.ok;
}

Budgets budgetsFromJson(Map<String, dynamic> json) => {
  for (final c in json.entries)
    c.key: {
      for (final p in (c.value as Map<String, dynamic>).entries)
        if (p.value != null) p.key: (p.value as num).toDouble(),
    },
};
