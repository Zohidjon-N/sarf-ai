import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';

class CategoryChart extends StatelessWidget {
  const CategoryChart({super.key, required this.categories, required this.currency});
  final List<dynamic> categories; // [{category, total, count}]
  final String currency;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 180,
        child: PieChart(
          PieChartData(
            centerSpaceRadius: 50,
            sections: [
              for (final c in categories)
                PieChartSectionData(
                  value: (c['total'] as num).toDouble(),
                  color: categoryColors[c['category']],
                  radius: 34,
                  showTitle: false,
                ),
            ],
          ),
        ),
      ),
      for (final c in categories)
        ListTile(
          dense: true,
          leading: Icon(Icons.circle, size: 14, color: categoryColors[c['category']]),
          title: Text(context.t('cat.${c['category']}')),
          trailing: Text(money(c['total'] as num, currency)),
        ),
    ],
  );
}
