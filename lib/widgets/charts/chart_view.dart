import 'package:flutter/material.dart';

import '../../astro/chart_layout.dart';
import '../../data/providers.dart';
import 'chart_painters.dart';

/// A square North or South Indian chart for [contents].
class ChartView extends StatelessWidget {
  const ChartView({super.key, required this.contents, required this.style});

  final ChartContents contents;
  final ChartStyle style;

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    final signNames = contents.signs
        .asMap()
        .entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => 'sign ${e.key + 1}: ${e.value.map((i) => i.text).join(' ')}')
        .join(', ');
    return Semantics(
      label: '${contents.kind.label}, ${style.label} chart. $signNames',
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: style == ChartStyle.north
              ? NorthIndianChartPainter(contents: contents, colors: colors)
              : SouthIndianChartPainter(contents: contents, colors: colors),
        ),
      ),
    );
  }
}
