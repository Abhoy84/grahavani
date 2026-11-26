import 'package:flutter/material.dart';

import '../../astro/dasha.dart';
import '../../astro/kundli.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/cosmic/cosmic.dart';
import 'kundli_widgets.dart';

class DashaTab extends StatelessWidget {
  const DashaTab({
    super.key,
    required this.kundli,
    required this.offset,
    DateTime? now,
  }) : _now = now;

  final Kundli kundli;
  final Duration offset;
  final DateTime? _now;

  @override
  Widget build(BuildContext context) {
    final dasha = kundli.dasha;
    final now = _now ?? DateTime.now().toUtc();
    final running = dasha.at(now);
    final c = Celestial.of(context);

    String range(DashaPeriod p) =>
        '${Fmt.utcDate(p.start, offset)} - ${Fmt.utcDate(p.end, offset)}';

    Widget runningRow(String level, DashaPeriod p, double badge) {
      final color = AstroVisuals.planetColorOf(context, p.lord);
      final total = p.end.difference(p.start).inSeconds;
      final frac = total <= 0
          ? 0.0
          : (now.difference(p.start).inSeconds / total).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            PlanetBadge(p.lord, size: badge),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        p.lord.label,
                        style: TextStyle(
                          color: color,
                          fontFamily: AppTheme.serif,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        level,
                        style: TextStyle(color: c.muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: frac,
                      minHeight: 4,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.15),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    range(p),
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (!kundli.hasBirthTime) ...[
          const NoticeCard(
            'Birth time unknown: the dasha is approximate (based on the Moon at noon).',
          ),
          const SizedBox(height: 12),
        ],
        SectionCard(
          title: 'Running now',
          glyph: '⧗',
          child: running == null
              ? const Text('The 120-year cycle has ended.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    runningRow('Mahadasha', running.maha, 48),
                    runningRow('Antardasha', running.antar, 40),
                    runningRow('Pratyantar', running.pratyantar, 34),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Vimshottari Dasha',
          glyph: '☸',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LifeTimeline(dasha: dasha, now: now, birth: kundli.birthUtc),
              const SizedBox(height: 12),
              Text(
                'At birth: ${kundli.dasha.balanceLord.label} dasha, '
                '${_years(dasha.balanceYearsAtBirth)} remaining. Tap a period to see its sub-periods.',
                style: TextStyle(color: c.muted, fontSize: 13, height: 1.4),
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

/// The nine mahadashas as one coloured 120-year bar, with birth and today marked.
class _LifeTimeline extends StatelessWidget {
  const _LifeTimeline({
    required this.dasha,
    required this.now,
    required this.birth,
  });

  final VimshottariDasha dasha;
  final DateTime now;
  final DateTime birth;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final list = dasha.mahadashas;
    final start = list.first.start;
    final total = list.last.end.difference(start).inSeconds.toDouble();
    double pos(DateTime t) =>
        (t.difference(start).inSeconds / total).clamp(0.0, 1.0);

    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return SizedBox(
            height: 46,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  height: 18,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Row(
                      children: [
                        for (final m in list)
                          Expanded(
                            flex: (m.years * 100).round(),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    AstroVisuals.planetColorOf(
                                      context,
                                      m.lord,
                                    ).withValues(
                                      alpha: m.contains(now) ? 0.95 : 0.45,
                                    ),
                                border: Border(
                                  right: BorderSide(
                                    color: c.cardBottom.withValues(alpha: 1),
                                  ),
                                ),
                              ),
                              child: Text(
                                m.lord.abbr,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF14102A),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _marker(context, w * pos(birth), 'Birth', c.muted),
                if (dasha.at(now) != null)
                  _marker(context, w * pos(now), 'Today', c.gold),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _marker(BuildContext context, double x, String label, Color color) =>
      Positioned(
        left: x - 20,
        top: 0,
        width: 40,
        height: 46,
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
            Expanded(child: Container(width: 2, color: color)),
          ],
        ),
      );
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
  late bool _open =
      widget.period.contains(widget.now) &&
      widget.period.level != DashaLevel.pratyantar;

  @override
  Widget build(BuildContext context) {
    final p = widget.period;
    final isRunning = p.contains(widget.now);
    final c = Celestial.of(context);
    final level = p.level;
    final color = AstroVisuals.planetColorOf(context, p.lord);

    final start = p.start.isBefore(widget.birth)
        ? 'Birth'
        : Fmt.utcDate(p.start, widget.offset);
    final title = Text(
      p.lord.label,
      style: TextStyle(
        fontWeight: isRunning ? FontWeight.w800 : FontWeight.w600,
        fontFamily: level == DashaLevel.maha ? AppTheme.serif : null,
        fontSize: level == DashaLevel.maha ? 16 : 14.5,
        color: isRunning ? color : c.text,
      ),
    );
    final subtitle = Text(
      '$start - ${Fmt.utcDate(p.end, widget.offset)}',
      style: TextStyle(color: c.muted, fontSize: 12.5),
    );
    final badge = isRunning
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: c.gold.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.gold),
            ),
            child: Text(
              'Now',
              style: TextStyle(
                color: c.gold,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          )
        : null;
    final leading = PlanetBadge(
      p.lord,
      size: switch (level) {
        DashaLevel.maha => 34,
        DashaLevel.antar => 28,
        DashaLevel.pratyantar => 24,
      },
    );

    final canExpand = level != DashaLevel.pratyantar;
    if (!canExpand) {
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 8, right: 8),
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailing: badge,
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isRunning ? color.withValues(alpha: 0.07) : null,
        border: isRunning
            ? Border.all(color: color.withValues(alpha: 0.35))
            : null,
      ),
      child: ExpansionTile(
        key: PageStorageKey(
          '${level.name}-${p.lord.name}-${p.start.microsecondsSinceEpoch}',
        ),
        initiallyExpanded: _open,
        onExpansionChanged: (v) => setState(() => _open = v),
        tilePadding: EdgeInsets.only(
          left: level == DashaLevel.maha ? 6 : 12,
          right: 6,
        ),
        childrenPadding: const EdgeInsets.only(left: 12),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: c.gold,
        collapsedIconColor: c.muted,
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailing:
            badge ??
            Icon(_open ? Icons.expand_less : Icons.expand_more, color: c.muted),
        children: !_open
            ? const []
            : [
                for (final ch in widget.childrenOf(p))
                  _PeriodTile(
                    period: ch,
                    offset: widget.offset,
                    now: widget.now,
                    birth: widget.birth,
                    childrenOf: widget.grandChildrenOf ?? (_) => const [],
                  ),
              ],
      ),
    );
  }
}
