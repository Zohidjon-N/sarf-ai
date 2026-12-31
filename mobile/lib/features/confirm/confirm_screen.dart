import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../models/expense.dart';
import 'expense_dialog.dart';

/// Shows AI drafts. Nothing is stored until Save. Pops true when saved.
class ConfirmScreen extends StatefulWidget {
  const ConfirmScreen({super.key, required this.api, required this.drafts});
  final ApiClient api;
  final List<Expense> drafts;
  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  late final _items = [...widget.drafts];
  bool _saving = false;

  Future<void> _edit(int i) async {
    final result = await showDialog<Expense>(
      context: context,
      builder: (_) => ExpenseDialog(expense: _items[i]),
    );
    if (result != null && mounted) setState(() => _items[i] = result);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.api.create(_items);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(e.key))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('confirm'))),
    body: ListView(
      children: [
        for (final (i, e) in _items.indexed)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ListTile(
              title: Text(money(e.amount, e.currency)),
              subtitle: Text('${context.t('cat.${e.category}')} · ${e.note}'),
              onTap: _saving ? null : () => _edit(i),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: context.t('delete'),
                onPressed: _saving ? null : () => setState(() => _items.removeAt(i)),
              ),
            ),
          ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: _saving || _items.isEmpty ? null : _save,
          child: _saving ? const LinearProgressIndicator() : Text(context.t('save')),
        ),
      ),
    ),
  );
}
