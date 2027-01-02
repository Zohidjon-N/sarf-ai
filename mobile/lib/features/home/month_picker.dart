import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/i18n.dart';

/// Returns the first day of the chosen month, or null.
Future<DateTime?> showMonthPicker(BuildContext context, DateTime selected) {
  final now = DateTime.now();
  final first = min(2020, selected.year);
  final last = max(now.year + 1, selected.year);
  var year = selected.year;

  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: year > first ? () => setState(() => year--) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$year', style: Theme.of(context).textTheme.titleLarge),
                  IconButton(
                    onPressed: year < last ? () => setState(() => year++) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var m = 1; m <= 12; m++)
                    _monthButton(context, DateTime(year, m), year == selected.year && m == selected.month),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.pop(context, DateTime(now.year, now.month)),
                icon: const Icon(Icons.today),
                label: Text(context.t('thisMonth')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _monthButton(BuildContext context, DateTime month, bool selected) {
  void pick() => Navigator.pop(context, month);
  final style = ButtonStyle(padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 4)));
  final label = FittedBox(child: Text(context.t('month.${month.month}')));
  return selected
      ? FilledButton(onPressed: pick, style: style, child: label)
      : OutlinedButton(onPressed: pick, style: style, child: label);
}
