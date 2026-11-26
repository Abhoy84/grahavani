import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../astro/constants.dart';
import '../../astro/daily_panchang.dart';
import '../../astro/panchang.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/geo/timezone_service.dart';
import '../../data/kundli_providers.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../kundli/kundli_widgets.dart';
import '../profile_form/place_search_screen.dart';

/// Daily Panchang for any date and place: the five limbs with ending times,
/// lunar month, auspicious and inauspicious periods, and Choghadiya.
class PanchangScreen extends ConsumerStatefulWidget {
  const PanchangScreen({super.key, this.now});

  /// Fixed "now" for tests.
  final DateTime? now;

  static const defaultPlace = BirthPlace(
    name: 'New Delhi, Delhi, India',
    latitude: 28.6139,
    longitude: 77.2090,
    timezoneId: 'Asia/Kolkata',
  );

  @override
  ConsumerState<PanchangScreen> createState() => _PanchangScreenState();
}

class _PanchangScreenState extends ConsumerState<PanchangScreen> {
  BirthPlace? _place;
  late DateTime _date; // civil date at the place (UTC-coded y/m/d)
  bool _night = false;

  DateTime get _now => widget.now ?? DateTime.now().toUtc();

  BirthPlace get _activePlace =>
      _place ??
      ref.read(activeProfileProvider)?.place ??
      PanchangScreen.defaultPlace;

  Duration _offsetOn(BirthPlace p, DateTime date) => TimezoneService.offsetAt(
    p.timezoneId,
    DateTime.utc(date.year, date.month, date.day, 12),
  );

  DateTime _todayAt(BirthPlace p) {
    final local = _now.add(TimezoneService.offsetAt(p.timezoneId, _now));
    return DateTime.utc(local.year, local.month, local.day);
  }

  @override
  void initState() {
    super.initState();
    _date = _todayAt(_activePlace);
  }

  bool get _isToday => _date == _todayAt(_activePlace);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2140),
      helpText: 'Panchang date',
    );
    if (picked != null) {
      setState(
        () => _date = DateTime.utc(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _pickPlace() async {
    final p = await PlaceSearchScreen.open(context);
    if (p != null) setState(() => _place = p);
  }

  @override
  Widget build(BuildContext context) {
    final eph = ref.watch(ephemerisProvider);
    final c = Celestial.of(context);
    final place = _activePlace;

    return CosmicScaffold(
      appBar: AppBar(title: const Text('Panchang')),
      body: eph.when(
        loading: () => Center(child: CircularProgressIndicator(color: c.gold)),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: NoticeCard('Could not load the planet data: $e'),
        ),
        data: (eph) {
          final offset = _offsetOn(place, _date);
          DailyPanchang? p;
          String? error;
          try {
            p = DailyPanchang.compute(
              ephemeris: eph,
              year: _date.year,
              month: _date.month,
              day: _date.day,
              latitude: place.latitude,
              longitudeEast: place.longitude,
              utcOffset: offset,
            );
          } catch (e) {
            error = 'This date is outside the supported range (1850-2150).';
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              _DateBar(
                date: _date,
                isToday: _isToday,
                onPrev: () => setState(
                  () => _date = _date.subtract(const Duration(days: 1)),
                ),
                onNext: () =>
                    setState(() => _date = _date.add(const Duration(days: 1))),
                onPick: _pickDate,
                onToday: () => setState(() => _date = _todayAt(place)),
              ),
              const SizedBox(height: 10),
              _PlaceRow(place: place, onTap: _pickPlace),
              const SizedBox(height: 14),
              if (error != null)
                NoticeCard(error)
              else ...[
                _Hero(p: p!, now: _isToday ? _now : null),
                const SizedBox(height: 16),
                _LimbsCard(p: p, now: _isToday ? _now : null),
                const SizedBox(height: 16),
                _SunMoonCard(p: p),
                const SizedBox(height: 16),
                _MuhurtaCard(p: p, now: _isToday ? _now : null),
                const SizedBox(height: 16),
                _ChoghadiyaCard(
                  p: p,
                  now: _isToday ? _now : null,
                  night: _night,
                  onToggle: (v) => setState(() => _night = v),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------- helpers

const _varNames = [
  'Ravivar', 'Somvar', 'Mangalvar', 'Budhvar', 'Guruvar', 'Shukravar', 'Shanivar',
];

String _clock(DateTime utc, DailyPanchang p) {
  final s = Fmt.clock(utc, p.utcOffset);
  final local = utc.add(p.utcOffset);
  if (local.year == p.year && local.month == p.month && local.day == p.day)
    return s;
  return '$s, ${local.day} ${DateFormat.MMM().format(DateTime.utc(2000, local.month))}';
}

String _range(TimeRange r, DailyPanchang p) =>
    '${_clock(r.start, p)} - ${_clock(r.end, p)}';

String _duration(Duration d) =>
    '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';

class _NowChip extends StatelessWidget {
  const _NowChip();

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.gold),
      ),
      child: Text(
        'Now',
        style: TextStyle(
          color: c.gold,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- widgets

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.date,
    required this.isToday,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
    required this.onToday,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onPrev, onNext, onPick, onToday;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return CelestialCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            onPressed: onPrev,
            icon: Icon(Icons.chevron_left, color: c.gold),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onPick,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Text(
                      DateFormat('EEEE').format(date),
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      DateFormat('d MMMM y').format(date),
                      style: TextStyle(
                        color: c.text,
                        fontFamily: AppTheme.serif,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            TextButton(
              onPressed: onToday,
              child: Text(
                'Today',
                style: TextStyle(color: c.gold, fontWeight: FontWeight.w700),
              ),
            ),
          IconButton(
            tooltip: 'Next day',
            onPressed: onNext,
            icon: Icon(Icons.chevron_right, color: c.gold),
          ),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.onTap});

  final BirthPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.place_outlined, color: c.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                place.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.text),
              ),
            ),
            Text(
              'Change',
              style: TextStyle(color: c.gold, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.p, required this.now});

  final DailyPanchang p;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final tithi = now == null
        ? p.tithis.first
        : p.tithis.firstWhere(
            (t) => t.contains(now!),
            orElse: () => p.tithis.first,
          );
    final shukla = tithi.index < 15;
    final month = p.paksha == Paksha.krishna
        ? '${p.amantaMonthName} (Amanta) · ${p.purnimantaMonthName} (Purnimanta)'
        : '${p.amantaMonthName} month';

    return CelestialCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              _MoonPhase(tithi: tithi.index, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shukla ? 'SHUKLA PAKSHA' : 'KRISHNA PAKSHA',
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 10.5,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tithi.name.replaceFirst(
                        RegExp(r'^(Shukla|Krishna) '),
                        '',
                      ),
                      style: TextStyle(
                        color: c.gold,
                        fontFamily: AppTheme.serif,
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${p.varaName} · ${_varNames[p.varaIndex]}',
                      style: TextStyle(color: c.text, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const GoldRule(fade: true),
          const SizedBox(height: 10),
          Text(
            '$month${p.adhikMasa ? ' · Adhik masa' : ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 12.5),
          ),
          if (p.sunrise != null && p.sunset != null) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _SunTime(
                  icon: Icons.wb_sunny_outlined,
                  label: 'Sunrise',
                  value: _clock(p.sunrise!, p),
                ),
                _SunTime(
                  icon: Icons.wb_twilight,
                  label: 'Sunset',
                  value: _clock(p.sunset!, p),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SunTime extends StatelessWidget {
  const _SunTime({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Row(
      children: [
        Icon(icon, color: c.gold, size: 20),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: c.muted,
                fontSize: 9.5,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              value,
              style: TextStyle(color: c.text, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  }
}

/// Moon disc lit according to the tithi (0 new .. 14 full .. 29).
class _MoonPhase extends StatelessWidget {
  const _MoonPhase({required this.tithi, this.size = 56});

  final int tithi;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MoonPainter(
          phase: (tithi + 0.5) / 30,
          lit: c.isDark ? const Color(0xFFF7E8C0) : const Color(0xFFE9C46A),
          dark: c.isDark ? const Color(0xFF1E1A45) : const Color(0xFF8D7B9C),
          ring: c.gold,
        ),
      ),
    );
  }
}

class _MoonPainter extends CustomPainter {
  _MoonPainter({
    required this.phase,
    required this.lit,
    required this.dark,
    required this.ring,
  });

  /// 0 new, 0.5 full, 1 new again.
  final double phase;
  final Color lit, dark, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final o = Offset(r, r);
    canvas.drawCircle(o, r, Paint()..color = dark);
    // Lit region between the limb and the terminator, sampled top to bottom.
    // Waxing: lit from the terminator to the right limb; waning: from the
    // left limb to the terminator.
    final waxing = phase < 0.5;
    final cosP = math.cos(2 * math.pi * phase);
    const n = 48;
    final limb = <Offset>[];
    final term = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final y = -r + 2 * r * i / n;
      final edge = math.sqrt(math.max(0, r * r - y * y));
      if (waxing) {
        limb.add(o + Offset(edge, y));
        term.add(o + Offset(cosP * edge, y));
      } else {
        limb.add(o + Offset(-edge, y));
        term.add(o + Offset(-cosP * edge, y));
      }
    }
    final path = Path()..addPolygon([...limb, ...term.reversed], true);
    canvas.drawPath(path, Paint()..color = lit);
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = ring.withValues(alpha: 0.6)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.phase != phase || old.lit != lit;
}

class _LimbsCard extends StatelessWidget {
  const _LimbsCard({required this.p, required this.now});

  final DailyPanchang p;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);

    Widget limb(
      String label,
      List<ElementSpan> spans, {
      String Function(ElementSpan)? extra,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: Text(
                label,
                style: TextStyle(color: c.muted, fontSize: 13.5),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in spans)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text:
                                        s.name +
                                        (extra == null ? '' : extra(s)),
                                    style: TextStyle(
                                      color: c.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '  upto ${_clock(s.end, p)}',
                                    style: TextStyle(
                                      color: c.muted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (now != null && s.contains(now!)) const _NowChip(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SectionCard(
      title: 'Panchang',
      glyph: '☾',
      child: Column(
        children: [
          limb('Tithi', p.tithis),
          limb(
            'Nakshatra',
            p.nakshatras,
            extra: (s) => ' (${Nakshatra.lord(s.index).abbr})',
          ),
          limb('Yoga', p.yogas),
          limb('Karana', p.karanas),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    'Vara',
                    style: TextStyle(color: c.muted, fontSize: 13.5),
                  ),
                ),
                Text(
                  '${p.varaName} (${p.varaLord.vedicName})',
                  style: TextStyle(color: c.text, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SunMoonCard extends StatelessWidget {
  const _SunMoonCard({required this.p});

  final DailyPanchang p;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Sun & Moon',
      glyph: '☉',
      child: InfoRows([
        if (p.sunrise != null && p.sunset != null)
          ('Day length', _duration(p.sunset!.difference(p.sunrise!))),
        if (p.sunset != null && p.nextSunrise != null)
          ('Night length', _duration(p.nextSunrise!.difference(p.sunset!))),
        (
          'Sun sign',
          '${Rashi.names[p.sunSign]} (${Rashi.vedicNames[p.sunSign]})',
        ),
        (
          'Moon sign',
          '${Rashi.names[p.moonSign]} (${Rashi.vedicNames[p.moonSign]})',
        ),
        (
          'Month (Amanta)',
          '${p.adhikMasa ? 'Adhik ' : ''}${p.amantaMonthName}',
        ),
        (
          'Month (Purnimanta)',
          '${p.adhikMasa ? 'Adhik ' : ''}${p.purnimantaMonthName}',
        ),
        (
          'Paksha',
          p.paksha == Paksha.shukla ? 'Shukla (waxing)' : 'Krishna (waning)',
        ),
      ]),
    );
  }
}

class _MuhurtaCard extends StatelessWidget {
  const _MuhurtaCard({required this.p, required this.now});

  final DailyPanchang p;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final good = c.isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
    final bad = c.isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);

    Widget row(String name, String hint, TimeRange? r, Color color) {
      if (r == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 34,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: TextStyle(
                            color: c.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (now != null && r.contains(now!)) const _NowChip(),
                    ],
                  ),
                  Text(hint, style: TextStyle(color: c.muted, fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _range(r, p),
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SectionCard(
      title: 'Muhurta',
      glyph: '⧗',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AUSPICIOUS',
            style: TextStyle(
              color: good,
              fontSize: 11,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w800,
            ),
          ),
          row(
            'Brahma Muhurta',
            'Best for meditation and study',
            p.brahmaMuhurta,
            good,
          ),
          row(
            'Abhijit Muhurta',
            p.varaIndex == 3
                ? 'Avoided on Wednesdays'
                : 'Good for new beginnings',
            p.abhijit,
            good,
          ),
          const SizedBox(height: 8),
          Text(
            'AVOID',
            style: TextStyle(
              color: bad,
              fontSize: 11,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w800,
            ),
          ),
          row('Rahu Kaal', 'Avoid starting new work', p.rahuKaal, bad),
          row('Yamaganda', 'Inauspicious period', p.yamaganda, bad),
          row('Gulika Kaal', 'Inauspicious period', p.gulika, bad),
          if (p.rahuKaal == null)
            Text(
              'Sunrise or sunset does not occur at this place on this date.',
              style: TextStyle(color: c.muted),
            ),
        ],
      ),
    );
  }
}

class _ChoghadiyaCard extends StatelessWidget {
  const _ChoghadiyaCard({
    required this.p,
    required this.now,
    required this.night,
    required this.onToggle,
  });

  final DailyPanchang p;
  final DateTime? now;
  final bool night;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final good = c.isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
    final bad = c.isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
    final list = night ? p.nightChoghadiya : p.dayChoghadiya;

    return SectionCard(
      title: 'Choghadiya',
      glyph: '☀',
      child: Column(
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Day'),
                icon: Icon(Icons.wb_sunny_outlined),
              ),
              ButtonSegment(
                value: true,
                label: Text('Night'),
                icon: Icon(Icons.nights_stay_outlined),
              ),
            ],
            selected: {night},
            onSelectionChanged: (s) => onToggle(s.first),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Text(
              'Not available at this place on this date.',
              style: TextStyle(color: c.muted),
            ),
          for (final ch in list)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: (ch.kind.good ? good : bad).withValues(alpha: 0.09),
                border: Border.all(
                  color: now != null && ch.contains(now!)
                      ? c.gold
                      : (ch.kind.good ? good : bad).withValues(alpha: 0.3),
                  width: now != null && ch.contains(now!) ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    ch.kind.good ? Icons.check_circle_outline : Icons.block,
                    size: 18,
                    color: ch.kind.good ? good : bad,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    ch.kind.label,
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (now != null && ch.contains(now!)) const _NowChip(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _range(ch, p),
                      textAlign: TextAlign.end,
                      style: TextStyle(color: c.muted, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
