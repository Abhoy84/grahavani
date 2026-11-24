import 'package:flutter/material.dart';

import '../../astro/dasha.dart';
import '../../astro/kundli.dart';
import '../../core/utils/formatters.dart';
import 'kundli_widgets.dart';

class DashaTab extends StatelessWidget {
  const DashaTab({super.key, required this.kundli, required this.offset, DateTime? now})
      : _now = now;

  final Kundli kundli;
  final Duration offset;
  final DateTime? _now;

  @override
  Widget build(BuildContext context) {
    final dasha = kundli.dasha;
    final now = _now ?? DateTime.now().toUtc();
    final running = dasha.at(now);
    final muted = Theme.of(context)
        .textTheme
        .bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    String range(DashaPeriod p) =>
        '${Fmt.utcDate(p.start, offset)} - ${Fmt.utcDate(p.end, offset)}';

    Widget runningRow(String label, DashaPeriod p) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 92, child: Text(label, style: muted)),
              SizedBox(
                  width: 72,
                  child: Text(p.lord.label, style: const TextStyle(fontWeight: FontWeight.w600))),
              Expanded(child: Text(range(p))),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!kundli.hasBirthTime) ...[
          const NoticeCard('Birth time unknown: the dasha is approximate (based on the Moon at noon).'),
          const SizedBox(height: 12),
        ],
        SectionCard(
          title: 'Running now',
          child: running == null
              ? const Text('The 120-year cycle has ended.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    runningRow('Mahadasha', running.maha),
                    runningRow('Antardasha', running.antar),
                    runningRow('Pratyantar', running.pratyantar),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Vimshottari Dasha',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'At birth: ${kundli.dasha.balanceLord.label} dasha, '
                '${_years(dasha.balanceYearsAtBirth)} remaining. Tap a period to see its sub-periods.',
                style: muted,
              ),
              const SizedBox(height: 8),
              for (final m in dasha.mahadashas)
                _PeriodTile(
                  period: m,
                  offset: offset,
                  now: now,
                  birth: kundli.birthUtc,
                  childrenOf: (p) => dasha.antardashas(p),
                  grandChildrenOf: (p) => dasha.pratyantars(p),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 4.62 -> "4 years 7 months"
  static String _years(double y) {
    final months = (y * 12).round();
    final yy = months ~/ 12, mm = months % 12;
    return [
      if (yy > 0) '$yy year${yy == 1 ? '' : 's'}',
      if (mm > 0 || yy == 0) '$mm month${mm == 1 ? '' : 's'}',
    ].join(' ');
  }
}

/// A mahadasha or antardasha row that builds its children only when opened.
class _PeriodTile extends StatefulWidget {
  const _PeriodTile({
    required this.period,
    required this.offset,
    required this.now,
    required this.birth,
    required this.childrenOf,
    this.grandChildrenOf,
  });

  final DashaPeriod period;
  final Duration offset;
  final DateTime now;
  final DateTime birth;
  final List<DashaPeriod> Function(DashaPeriod) childrenOf;
  final List<DashaPeriod> Function(DashaPeriod)? grandChildrenOf;

  @override
  State<_PeriodTile> createState() => _PeriodTileState();
}

class _PeriodTileState extends State<_PeriodTile> {
  late bool _open = widget.period.contains(widget.now) && widget.period.level != DashaLevel.pratyantar;

  @override
  Widget build(BuildContext context) {
    final p = widget.period;
    final isRunning = p.contains(widget.now);
    final scheme = Theme.of(context).colorScheme;
    final level = p.level;

    final start = p.start.isBefore(widget.birth) ? 'Birth' : Fmt.utcDate(p.start, widget.offset);
    final title = Text(
      p.lord.label,
      style: TextStyle(
        fontWeight: isRunning ? FontWeight.bold : FontWeight.w500,
        color: isRunning ? scheme.primary : null,
      ),
    );
    final subtitle = Text('$start - ${Fmt.utcDate(p.end, widget.offset)}');
    final badge = isRunning
        ? Chip(
            label: const Text('Now'),
            visualDensity: VisualDensity.compact,
            backgroundColor: scheme.secondaryContainer,
            side: BorderSide.none,
          )
        : null;

    final canExpand = level != DashaLevel.pratyantar;
    if (!canExpand) {
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 8, right: 8),
        title: title,
        subtitle: subtitle,
        trailing: badge,
      );
    }

    return ExpansionTile(
      key: PageStorageKey('${level.name}-${p.lord.name}-${p.start.microsecondsSinceEpoch}'),
      initiallyExpanded: _open,
      onExpansionChanged: (v) => setState(() => _open = v),
      tilePadding: EdgeInsets.only(left: level == DashaLevel.maha ? 0 : 12, right: 4),
      childrenPadding: const EdgeInsets.only(left: 12),
      shape: const Border(),
      collapsedShape: const Border(),
      title: title,
      subtitle: subtitle,
      trailing: badge ?? Icon(_open ? Icons.expand_less : Icons.expand_more),
      children: !_open
          ? const []
          : [
              for (final c in widget.childrenOf(p))
                _PeriodTile(
                  period: c,
                  offset: widget.offset,
                  now: widget.now,
                  birth: widget.birth,
                  childrenOf: widget.grandChildrenOf ?? (_) => const [],
                ),
            ],
    );
  }
}
