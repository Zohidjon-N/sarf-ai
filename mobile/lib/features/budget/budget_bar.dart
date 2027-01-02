import 'package:flutter/material.dart';

import '../../core/budget.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';

/// Progress of one currency against its limits, with chips when several periods are set.
class BudgetBar extends StatefulWidget {
  const BudgetBar({
    super.key,
    required this.currency,
    required this.limits,
    required this.spent,
    required this.captions,
    required this.onTap,
  });

  final String currency;
  final Map<String, double> limits;
  final Map<String, double?> spent; // null while unknown
  final Map<String, String> captions; // what each period covers, e.g. "2027"
  final VoidCallback onTap;

  @override
  State<BudgetBar> createState() => _BudgetBarState();
}

class _BudgetBarState extends State<BudgetBar> {
  String _period = 'monthly';

  @override
  Widget build(BuildContext context) {
    final periods = budgetPeriods.where(widget.limits.containsKey).toList();
    if (periods.isEmpty) return const SizedBox.shrink();
    final period = periods.contains(_period)
        ? _period
        : (periods.contains('monthly') ? 'monthly' : periods.first);
    final limit = widget.limits[period]!;
    final spent = widget.spent[period];

    var text = '— / ${money(limit, widget.currency)}';
    var color = Theme.of(context).colorScheme.outline;
    if (spent != null) {
      final level = budgetLevel(spent, limit);
      color = switch (level) {
        BudgetLevel.ok => const Color(0xFF10B981),
        BudgetLevel.warning => const Color(0xFFF59E0B),
        BudgetLevel.over => const Color(0xFFDC2626),
      };
      final over = (spent * 100).round() > (limit * 100).round();
      final rest = context
          .t(over ? 'budgetOver' : 'budgetLeft')
          .replaceFirst('{n}', amountText((limit - spent).abs()));
      text = '${amountText(spent)} / ${money(limit, widget.currency)} • $rest';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          if (periods.length > 1)
            Wrap(
              spacing: 8,
              children: [
                for (final p in periods)
                  ChoiceChip(
                    label: Text(context.t('period.$p')),
                    selected: p == period,
                    onSelected: (_) => setState(() => _period = p),
                  ),
              ],
            ),
          InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Text(
                    '${context.t('period.$period')} · ${widget.captions[period]}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: spent == null ? 0 : (spent / limit).clamp(0.0, 1.0),
                    color: color,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 6),
                  Text(text, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
