import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';

/// Donut chart with a legend. Tapping a slice or a legend row selects that category.
class CategoryChart extends StatelessWidget {
  const CategoryChart({
    super.key,
    required this.categories,
    required this.currency,
    required this.selected,
    required this.onTap,
  });

  final List<dynamic> categories; // [{category, total, count}]
  final String currency;
  final String? selected;
  final ValueChanged<String> onTap;

  /// Tiny categories are drawn as at least this share, so they stay visible and tappable.
  static const _minShare = 0.03;

  @override
  Widget build(BuildContext context) {
    final names = [for (final c in categories) c['category'] as String];
    final values = [for (final c in categories) (c['total'] as num).toDouble()];
    final total = values.fold<double>(0, (a, b) => a + b);
    final index = selected == null ? -1 : names.indexOf(selected!);
    final theme = Theme.of(context).textTheme;

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  centerSpaceRadius: 68,
                  sectionsSpace: names.length > 1 ? 3 : 0,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (event is! FlTapUpEvent) return;
                      final i = response?.touchedSection?.touchedSectionIndex ?? -1;
                      if (i >= 0 && i < names.length) onTap(names[i]);
                    },
                  ),
                  sections: [
                    for (var i = 0; i < names.length; i++)
                      PieChartSectionData(
                        // Only the drawing is padded; amounts and percentages stay exact.
                        value: max(values[i], total * _minShare),
                        color: categoryColors[names[i]],
                        radius: i == index ? 38 : 30,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              IgnorePointer(
                child: SizedBox(
                  width: 120,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.t(index < 0 ? 'chartTotal' : 'cat.${names[index]}'),
                        style: theme.labelMedium,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(index < 0 ? total : values[index], currency),
                          style: theme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < names.length; i++)
          ListTile(
            dense: true,
            selected: i == index,
            selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(Icons.circle, size: 14, color: categoryColors[names[i]]),
            title: Text(context.t('cat.${names[i]}')),
            trailing: Text('${money(values[i], currency)} · ${percent(values[i], total)}'),
            onTap: () => onTap(names[i]),
          ),
      ],
    );
  }
}
