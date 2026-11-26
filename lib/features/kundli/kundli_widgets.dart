import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';

/// Titled card used across the Kundli tabs.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.glyph = '✦',
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  /// Small ornament before the title.
  final String glyph;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return CelestialCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(glyph, style: TextStyle(color: c.gold, fontSize: 15)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontSize: 18.5),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          const GoldRule(fade: true),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Label / value rows separated by faint gold lines.
class InfoRows extends StatelessWidget {
  const InfoRows(this.rows, {super.key});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: i == rows.length - 1
                  ? null
                  : Border(
                      bottom: BorderSide(
                        color: c.cardBorder.withValues(alpha: 0.35),
                      ),
                    ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    rows[i].$1,
                    style: TextStyle(color: c.muted, fontSize: 13.5),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Text(
                    rows[i].$2,
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: c.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: c.text, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
