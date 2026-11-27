import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../astro/forecast.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/chat_providers.dart';
import '../../data/kundli_providers.dart';
import '../../widgets/cosmic/cosmic.dart';

/// "Your Forecast" on Home: today, this week, this month and this year.
class ForecastSection extends ConsumerStatefulWidget {
  const ForecastSection({super.key, this.onAsk});

  /// Called after the question is handed to the chat. Defaults to opening
  /// the chat tab.
  final VoidCallback? onAsk;

  @override
  ConsumerState<ForecastSection> createState() => _ForecastSectionState();
}

class _ForecastSectionState extends ConsumerState<ForecastSection> {
  ForecastPeriod _period = ForecastPeriod.day;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final forecasts = ref.watch(forecastProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GoldCaption('Your Forecast'),
        SegmentedButton<ForecastPeriod>(
          showSelectedIcon: false,
          segments: [
            for (final p in ForecastPeriod.values) ButtonSegment(value: p, label: Text(p.label)),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
        const SizedBox(height: 12),
        forecasts.when(
          loading: () => Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(color: c.gold)),
          ),
          error: (e, _) => Text('Could not prepare the forecast: $e', style: TextStyle(color: c.muted)),
          data: (s) => s == null
              ? const SizedBox.shrink()
              : _ForecastCard(
                  f: s.of(_period),
                  offset: s.utcOffset,
                  onAsk: () {
                    ref.read(chatDraftProvider.notifier).set(_question(s.of(_period)));
                    if (widget.onAsk != null) {
                      widget.onAsk!();
                    } else {
                      context.go(Routes.chat);
                    }
                  },
                ),
        ),
      ],
    );
  }

  static String _question(PeriodForecast f) => switch (f.period) {
        ForecastPeriod.day =>
          'What does today (${DateFormat('EEE d MMM').format(f.firstDay)}) hold for me, based on my chart and today\'s transits?',
        ForecastPeriod.week =>
          'How does this week (${_range(f)}) look for me, based on my chart and the transits?',
        ForecastPeriod.month =>
          'How does ${DateFormat('MMMM y').format(f.firstDay)} look for me, based on my chart and the transits?',
        ForecastPeriod.year =>
          'What are the main themes of ${f.firstDay.year} for me, based on my chart, dasha and the big transits?',
      };

  static String _range(PeriodForecast f) => f.firstDay.month == f.lastDay.month
      ? '${f.firstDay.day} - ${DateFormat('d MMM').format(f.lastDay)}'
      : '${DateFormat('d MMM').format(f.firstDay)} - ${DateFormat('d MMM').format(f.lastDay)}';

  /// Heading of the card, e.g. "Saturday, 28 November".
  static String title(PeriodForecast f) => switch (f.period) {
        ForecastPeriod.day => DateFormat('EEEE, d MMMM').format(f.firstDay),
        ForecastPeriod.week => 'Week of ${_range(f)}',
        ForecastPeriod.month => DateFormat('MMMM y').format(f.firstDay),
        ForecastPeriod.year => '${f.firstDay.year}',
      };
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.f, required this.offset, required this.onAsk});

  final PeriodForecast f;
  final Duration offset;
  final VoidCallback onAsk;

  String _when(DateTime utc) {
    final t = utc.add(offset);
    return f.period == ForecastPeriod.day ? DateFormat('h:mm a').format(t) : DateFormat('d MMM').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final theme = Theme.of(context);
    final body = TextStyle(color: c.text, height: 1.5, fontSize: 14);

    return CelestialCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_ForecastSectionState.title(f), style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Row(
            children: [
              Semantics(
                label: 'Rating ${f.rating} of 5',
                child: ExcludeSemantics(
                  child: Text(
                    '${'★' * f.rating}${'☆' * (5 - f.rating)}',
                    style: TextStyle(color: c.gold, fontSize: 18, letterSpacing: 2),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(f.ratingLabel, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          if (f.period == ForecastPeriod.week) ...[
            _WeekStrip(days: f.days),
            const SizedBox(height: 12),
          ],
          Text(f.summary, style: body),
          if (f.favours.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Favours', style: _heading(c)),
            const SizedBox(height: 4),
            for (final t in f.favours.toSet()) _Line(t),
          ],
          if (f.takeCare.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Take care with', style: _heading(c)),
            const SizedBox(height: 4),
            for (final t in f.takeCare.toSet()) _Line(t),
          ],
          if (f.period != ForecastPeriod.day && f.influences.length > 1) ...[
            const SizedBox(height: 12),
            Text('The planets', style: _heading(c)),
            const SizedBox(height: 4),
            for (final i in f.influences) _Line(i.text),
          ],
          if (f.events.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(f.period == ForecastPeriod.day ? 'During the day' : 'Key dates', style: _heading(c)),
            const SizedBox(height: 4),
            for (final e in f.events.take(f.period == ForecastPeriod.year ? 12 : 8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 70,
                      child: Text(_when(e.at), style: TextStyle(color: c.gold, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    Expanded(child: Text(e.text, style: TextStyle(color: c.text, fontSize: 13.5, height: 1.35))),
                  ],
                ),
              ),
          ],
          if (f.dashaNote.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(f.dashaNote, style: TextStyle(color: c.muted, fontSize: 12.5)),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onAsk,
              icon: Icon(Icons.auto_awesome, size: 18, color: c.gold),
              label: Text('Ask Jyotish Guru about this', style: TextStyle(color: c.gold)),
            ),
          ),
          Text(
            'Based on Vedic transits (Gochar) counted from your Moon sign. Guidance, not certainty.',
            style: TextStyle(color: c.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

TextStyle _heading(Celestial c) =>
    TextStyle(color: c.gold, fontWeight: FontWeight.w700, letterSpacing: 0.6, fontSize: 13);

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final t = text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('✦', style: TextStyle(color: c.gold, fontSize: 10)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: TextStyle(color: c.text, fontSize: 13.5, height: 1.4))),
        ],
      ),
    );
  }
}

/// Seven days with their ratings; today is ringed.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.days});

  final List<DayRating> days;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    return Row(
      children: [
        for (final d in days)
          Expanded(
            child: Semantics(
              label: '${ForecastTexts.weekday(d.date)}: ${ForecastTexts.ratingLabels[d.rating - 1]}',
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Text(ForecastTexts.weekday(d.date), style: TextStyle(color: c.muted, fontSize: 11.5)),
                    const SizedBox(height: 4),
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.gold.withValues(alpha: 0.08 + 0.13 * (d.rating - 1)),
                        border: Border.all(
                          color: d.date == today ? c.gold : c.gold.withValues(alpha: 0.25),
                          width: d.date == today ? 2 : 1,
                        ),
                      ),
                      child: Text('${d.rating}',
                          style: TextStyle(color: c.text, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    const SizedBox(height: 2),
                    Text('${d.date.day}', style: TextStyle(color: c.muted, fontSize: 10.5)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

