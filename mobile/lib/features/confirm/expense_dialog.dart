import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/expense.dart';

/// Edits one expense (draft or saved). Returns the new value, or null.
class ExpenseDialog extends StatefulWidget {
  const ExpenseDialog({super.key, required this.expense});
  final Expense expense;
  @override
  State<ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<ExpenseDialog> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.expense.amount.toStringAsFixed(widget.expense.amount % 1 == 0 ? 0 : 2),
  );
  late final _note = TextEditingController(text: widget.expense.note);
  late String _currency = widget.expense.currency;
  late String _category = widget.expense.category;
  late String? _createdAt = widget.expense.createdAt;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = DateTime.tryParse(_createdAt?.substring(0, 10) ?? '') ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (day != null) setState(() => _createdAt = '${day.toIso8601String().substring(0, 10)}T12:00:00+05:00');
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      Expense(
        id: widget.expense.id,
        amount: parseAmount(_amount.text)!,
        currency: _currency,
        category: _category,
        note: _note.text.trim(),
        source: widget.expense.source,
        createdAt: _createdAt,
      ),
    );
  }

  Widget _dropdown(
    String label,
    String value,
    Iterable<String> items,
    String Function(String) name,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: context.t(label)),
    items: [for (final i in items) DropdownMenuItem(value: i, child: Text(name(i)))],
    onChanged: (v) => onChanged(v!),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('edit')),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.t('amount')),
            validator: (v) => parseAmount(v ?? '') == null ? context.t('badAmount') : null,
          ),
          const SizedBox(height: 12),
          _dropdown(
            'currency',
            _currency,
            const ['UZS', 'USD', 'EUR', 'RUB'],
            (c) => c,
            (v) => _currency = v,
          ),
          const SizedBox(height: 12),
          _dropdown(
            'category',
            _category,
            categoryColors.keys,
            (c) => context.t('cat.$c'),
            (v) => _category = v,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _note,
            maxLength: 200,
            decoration: InputDecoration(labelText: context.t('note')),
          ),
          TextButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today),
            label: Text(_createdAt?.substring(0, 10) ?? context.t('date')),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
      FilledButton(onPressed: _save, child: Text(context.t('save'))),
    ],
  );
}
