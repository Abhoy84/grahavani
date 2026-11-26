import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../astro/constants.dart';
import '../../astro/milan.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/kundli_providers.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/profile_summary_card.dart';
import '../kundli/kundli_widgets.dart';

/// Kundli Milan: Ashtakoota (36 guna) matching of two saved profiles.
class MilanScreen extends ConsumerStatefulWidget {
  const MilanScreen({super.key});

  @override
  ConsumerState<MilanScreen> createState() => _MilanScreenState();
}

class _MilanScreenState extends ConsumerState<MilanScreen> {
  String? _boyId;
  String? _girlId;

  BirthProfile? _find(List<BirthProfile> list, String? id) {
    for (final p in list) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Picks sensible defaults: the active profile on its gender's side and
  /// the first profile of the other gender opposite.
  void _defaults(List<BirthProfile> profiles) {
    final active = ref.read(activeProfileProvider);
    bool isBoy(BirthProfile p) => p.gender == Gender.male;
    bool isGirl(BirthProfile p) => p.gender == Gender.female;
    if (_find(profiles, _boyId) == null) {
      _boyId =
          (active != null && isBoy(active)
                  ? active
                  : profiles.where(isBoy).firstOrNull)
              ?.id;
    }
    if (_find(profiles, _girlId) == null) {
      _girlId =
          (active != null && isGirl(active)
                  ? active
                  : profiles.where(isGirl).firstOrNull)
              ?.id;
    }
  }

  Future<void> _choose(bool boy, List<BirthProfile> profiles) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Celestial.of(context).isDark
          ? const Color(0xFF17133A)
          : AppColors.parchment,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              boy ? 'Choose the boy' : 'Choose the girl',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final p in profiles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ProfileAvatar(name: p.name, size: 40),
                title: Text(p.name),
                subtitle: Text(Fmt.birthLine(p)),
                onTap: () => Navigator.pop(ctx, p.id),
              ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_add_alt_1_outlined),
              title: const Text('Add new birth details'),
              onTap: () => Navigator.pop(ctx, '+'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || picked == null) return;
    if (picked == '+') {
      await context.push(Routes.newProfile);
      return;
    }
    setState(() => boy ? _boyId = picked : _girlId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(profilesProvider);
    _defaults(profiles);
    final boy = _find(profiles, _boyId);
    final girl = _find(profiles, _girlId);
    final eph = ref.watch(ephemerisProvider);
    final c = Celestial.of(context);

    MilanResult? result;
    String? error;
    if (boy != null && girl != null && boy.id != girl.id && eph.value != null) {
      try {
        result = MilanResult.of(
          boy: buildKundliForProfile(boy, eph.value!).kundli,
          girl: buildKundliForProfile(girl, eph.value!).kundli,
        );
      } catch (_) {
        error = 'A birth date is outside the supported range (1850-2150).';
      }
    }

    return CosmicScaffold(
      appBar: AppBar(title: const Text('Kundli Milan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(
            'Ashtakoota guna matching of the Moon charts, out of 36 points.',
            style: TextStyle(color: c.muted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _PersonCard(
                  label: 'Boy',
                  profile: boy,
                  onTap: () => _choose(true, profiles),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('♥', style: TextStyle(color: c.gold, fontSize: 22)),
              ),
              Expanded(
                child: _PersonCard(
                  label: 'Girl',
                  profile: girl,
                  onTap: () => _choose(false, profiles),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (profiles.length < 2)
            NoticeCard(
              'Save the birth details of both people to match their kundlis. '
              'Tap a card above to add them.',
            )
          else if (boy == null || girl == null)
            const NoticeCard(
              'Choose both the boy and the girl to see the match.',
            )
          else if (boy.id == girl.id)
            const NoticeCard('Choose two different people.')
          else if (error != null)
            NoticeCard(error)
          else if (result == null)
            Center(child: CircularProgressIndicator(color: c.gold))
          else
            _Result(result: result, boy: boy, girl: girl),
        ],
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.label,
    required this.profile,
    required this.onTap,
  });

  final String label;
  final BirthProfile? profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final p = profile;
    return CelestialCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: c.muted,
              fontSize: 10.5,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (p == null) ...[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.gold.withValues(alpha: 0.6)),
              ),
              child: Icon(Icons.add, color: c.gold),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose',
              style: TextStyle(color: c.gold, fontWeight: FontWeight.w700),
            ),
          ] else ...[
            ProfileAvatar(name: p.name, size: 48),
            const SizedBox(height: 8),
            Text(
              p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.text,
                fontFamily: AppTheme.serif,
                fontWeight: FontWeight.w600,
                fontSize: 15.5,
              ),
            ),
            Text('Change', style: TextStyle(color: c.gold, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.result, required this.boy, required this.girl});

  final MilanResult result;
  final BirthProfile boy;
  final BirthProfile girl;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final good = c.isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
    final mid = c.isDark ? const Color(0xFFFFD54F) : const Color(0xFFB98900);
    final bad = c.isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
    final v = result.verdict;
    final verdictColor = switch (v) {
      MilanVerdict.notRecommended => bad,
      MilanVerdict.average => mid,
      _ => good,
    };
    String score(double s) =>
        s == s.roundToDouble() ? s.toInt().toString() : s.toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CelestialCard(
          glow: true,
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
          child: Column(
            children: [
              SizedBox(
                width: 170,
                height: 170,
                child: CustomPaint(
                  painter: _ScoreDial(
                    fraction: result.total / MilanResult.maxTotal,
                    color: verdictColor,
                    track: c.gold.withValues(alpha: 0.15),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          score(result.total),
                          style: TextStyle(
                            color: c.text,
                            fontFamily: AppTheme.serif,
                            fontSize: 44,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                        Text(
                          'out of 36 gunas',
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                v.label,
                style: TextStyle(
                  color: verdictColor,
                  fontFamily: AppTheme.serif,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                v.description,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Ashtakoota',
          glyph: '✦',
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: SizedBox()),
                  SizedBox(
                    width: 74,
                    child: Text(
                      boy.name.split(' ').first,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.muted, fontSize: 11.5),
                    ),
                  ),
                  SizedBox(
                    width: 74,
                    child: Text(
                      girl.name.split(' ').first,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.muted, fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              for (final k in result.kootas)
                _KootaRow(k: k, good: good, mid: mid, bad: bad),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Manglik dosha',
          glyph: '♂',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ManglikRow(name: boy.name, m: result.boyManglik),
              _ManglikRow(name: girl.name, m: result.girlManglik),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (result.manglikMatched ? good : bad).withValues(
                    alpha: 0.1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (result.manglikMatched ? good : bad).withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
                child: Text(
                  result.manglikMatched
                      ? (result.boyManglik.isManglik
                            ? 'Both are Manglik, so the dosha balances out.'
                            : 'Neither is Manglik: no Mars dosha in this match.')
                      : 'Only one partner is Manglik. Traditionally this needs a closer look '
                            'and remedies before marriage.',
                  style: TextStyle(color: c.text, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Doshas',
          glyph: '⚠',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DoshaLine(
                name: 'Nadi dosha',
                present: result.nadiDosha,
                cancelled: result.nadiCancelled,
              ),
              _DoshaLine(
                name: 'Bhakoot dosha',
                present: result.bhakootDosha,
                cancelled: result.bhakootCancelled,
              ),
              _DoshaLine(
                name: 'Gana dosha',
                present: result.kootas[5].score == 0,
                cancelled: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Guna Milan looks only at the Moon. A full match also weighs the 7th house, '
          'dashas and the whole chart; consult an experienced astrologer before deciding.',
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.45),
        ),
      ],
    );
  }
}

class _KootaRow extends StatelessWidget {
  const _KootaRow({
    required this.k,
    required this.good,
    required this.mid,
    required this.bad,
  });

  final Koota k;
  final Color good, mid, bad;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final frac = k.score / k.max;
    final color = frac >= 0.75
        ? good
        : frac > 0.25
        ? mid
        : bad;
    String s(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: c.cardBorder.withValues(alpha: 0.35)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: k.name,
                        style: TextStyle(
                          color: c.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      TextSpan(
                        text: '  ${k.area}',
                        style: TextStyle(color: c.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 74,
                child: Text(
                  k.boy,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.text, fontSize: 12),
                ),
              ),
              SizedBox(
                width: 74,
                child: Text(
                  k.girl,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.text, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 5,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${s(k.score)} / ${s(k.max)}',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            k.note,
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _ManglikRow extends StatelessWidget {
  const _ManglikRow({required this.name, required this.m});

  final String name;
  final ManglikStatus m;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final detail = [
      if (m.marsHouseLagna != null)
        'Mars in house ${m.marsHouseLagna} from Lagna',
      'house ${m.marsHouseMoon} from Moon',
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const PlanetBadge(Graha.mars, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name: ${m.isManglik ? (m.mild ? 'Mildly Manglik' : 'Manglik') : 'Not Manglik'}',
                  style: TextStyle(color: c.text, fontWeight: FontWeight.w700),
                ),
                Text(detail, style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DoshaLine extends StatelessWidget {
  const _DoshaLine({
    required this.name,
    required this.present,
    required this.cancelled,
  });

  final String name;
  final bool present;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final good = c.isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
    final mid = c.isDark ? const Color(0xFFFFD54F) : const Color(0xFFB98900);
    final bad = c.isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
    final (text, color, icon) = !present
        ? ('Not present', good, Icons.check_circle_outline)
        : cancelled
        ? ('Present, but cancelled by an exception', mid, Icons.info_outline)
        : ('Present', bad, Icons.error_outline);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Text(
            name,
            style: TextStyle(color: c.text, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreDial extends CustomPainter {
  _ScoreDial({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - 8,
    );
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, base..color = track);
    canvas.drawArc(
      rect,
      start,
      sweep * fraction.clamp(0, 1),
      false,
      base..color = color,
    );
  }

  @override
  bool shouldRepaint(_ScoreDial old) =>
      old.fraction != fraction || old.color != color;
}
