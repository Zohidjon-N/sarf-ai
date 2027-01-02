import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/budget.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../services/budget_store.dart';

/// Loads, edits and saves the limits. Used from Home and Settings.
Future<void> editBudget(BuildContext context, BudgetStore store, [String currency = 'UZS']) async {
  void snack(String key) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  Budgets budgets;
  try {
    budgets = await store.load();
  } on ApiException catch (e) {
    snack(e.key); // editing stale limits could overwrite newer ones
    return;
  }
  if (!context.mounted) return;
  final result = await showDialog<(String, Map<String, double>)>(
    context: context,
    builder: (_) => _BudgetDialog(budgets: budgets, currency: currency),
  );
  if (result == null) return;
  try {
    await store.save(result.$1, result.$2);
  } on ApiException catch (e) {
    snack(e.key);
  }
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.budgets, required this.currency});
  final Budgets budgets;
  final String currency;
  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _form = GlobalKey<FormState>();
  final _fields = {for (final p in budgetPeriods) p: TextEditingController()};
  late String _currency = widget.currency;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    for (final p in budgetPeriods) {
      final v = widget.budgets[_currency]?[p];
      _fields[p]!.text = v == null ? '' : v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (
      _currency,
      {
        for (final p in budgetPeriods)
          if (parseAmount(_fields[p]!.text) case final double v) p: v,
      },
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('setLimit')),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _currency,
            decoration: InputDecoration(labelText: context.t('currency')),
            items: [for (final c in currencies) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (c) => setState(() {
              _currency = c!;
              _fill();
            }),
          ),
          for (final p in budgetPeriods) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _fields[p],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: context.t('period.$p')),
              validator: (v) =>
                  (v ?? '').trim().isEmpty || parseAmount(v!) != null ? null : context.t('badAmount'),
            ),
          ],
          const SizedBox(height: 8),
          Text(context.t('limitHint'), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
    actions: [
      if (widget.budgets.containsKey(_currency))
        TextButton(
          onPressed: () => Navigator.pop(context, (_currency, <String, double>{})),
          child: Text(context.t('clear')),
        ),
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
      FilledButton(onPressed: _save, child: Text(context.t('save'))),
    ],
  );
}
