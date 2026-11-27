import '../astro/constants.dart';
import '../astro/dasha.dart';
import '../astro/dignity.dart';
import '../astro/dosha.dart';
import '../core/utils/formatters.dart';
import '../data/kundli_providers.dart';
import '../data/models/birth_profile.dart';

/// Builds the plain-text chart summary the AI Astrologer answers from.
///
/// Everything here is calculated on the phone; the model is told to use only
/// these facts and never to invent placements.
abstract final class AstroContext {
  static String build({
    required BirthProfile profile,
    required KundliBundle bundle,
    TodaySky? today,
    DateTime? now,
  }) {
    final k = bundle.kundli;
    final off = bundle.utcOffset;
    final at = now ?? DateTime.now().toUtc();
    final b = StringBuffer();

    // PRIVACY: this text goes to Google. It carries the calculated chart and
    // gender (readings depend on it) but never the name, birth date, birth
    // time or birth place. test/services/astro_context_test.dart enforces it,
    // and the privacy wording in the chat setup screen and More > Privacy must
    // stay in step with it.
    b.writeln('NATIVE');
    b.writeln('Gender: ${profile.gender.label}');
    b.writeln(
      'System: Vedic, sidereal Lahiri ayanamsa, whole-sign houses, mean nodes',
    );
    if (!k.hasBirthTime) {
      b.writeln(
        'Birth time UNKNOWN: no Lagna or houses; Moon-based results are approximate.',
      );
    }

    b.writeln();
    b.writeln('CORE');
    final lagna = k.lagnaSign;
    if (lagna != null) {
      b.writeln(
        'Lagna: ${_sign(lagna)} ${Fmt.dms(k.lagnaDegreeInSign!)}, '
        'nakshatra ${Nakshatra.names[k.lagnaNakshatra!]}, lagna lord ${Rashi.lords[lagna].label}',
      );
    }
    final moon = k.moon;
    b.writeln(
      'Moon sign (Rashi): ${_sign(moon.sign)}; Janma nakshatra ${moon.nakshatraName} '
      'pada ${moon.pada} (lord ${moon.nakshatraLord.label})',
    );
    b.writeln('Sun sign: ${_sign(k.sun.sign)}');

    b.writeln();
    b.writeln('PLANETS (sign, degree, nakshatra, house, notes)');
    for (final p in k.planets) {
      final notes = [
        if (p.retrograde && !p.graha.isNode) 'retrograde',
        if (p.combust) 'combust',
        switch (p.dignity) {
          Dignity.exalted => 'exalted',
          Dignity.debilitated => 'debilitated',
          Dignity.own => 'own sign',
          _ => '',
        },
      ].where((s) => s.isNotEmpty).join(', ');
      b.writeln(
        '${p.graha.label} (${p.graha.vedicName}): ${_sign(p.sign)} '
        '${Fmt.dms(p.degreeInSign)}, ${p.nakshatraName} ${p.pada}'
        '${p.house != null ? ', house ${p.house}' : ''}'
        ', navamsa ${Rashi.names[p.navamsaSign]}'
        '${notes.isEmpty ? '' : ' [$notes]'}',
      );
    }

    b.writeln();
    b.writeln('DOSHAS (natal)');
    b.writeln('Manglik: ${ManglikAnalysis.of(k).summary}');
    b.writeln('Kaal Sarp: ${KaalSarpAnalysis.of(k).summary}');

    if (lagna != null) {
      b.writeln();
      b.writeln('HOUSES (sign / lord / occupants)');
      for (var h = 1; h <= 12; h++) {
        final s = k.signOfHouse(h)!;
        final occ = k.planetsInHouse(h).map((p) => p.graha.label).join(', ');
        b.writeln(
          'H$h: ${Rashi.names[s]} / ${Rashi.lords[s].label} / ${occ.isEmpty ? '-' : occ}',
        );
      }
    }

    b.writeln();
    b.writeln('VIMSHOTTARI DASHA (dates on the birth-place clock)');
    final running = k.dasha.at(at);
    if (running == null) {
      b.writeln('The 120-year cycle has ended.');
    } else {
      String r(DashaPeriod p) =>
          '${p.lord.label} (${Fmt.utcDate(p.start, off)} to ${Fmt.utcDate(p.end, off)})';
      b.writeln('Mahadasha: ${r(running.maha)}');
      b.writeln('Antardasha: ${r(running.antar)}');
      b.writeln('Pratyantar: ${r(running.pratyantar)}');
      final antars = k.dasha.antardashas(running.maha);
      final next = antars
          .where((a) => a.start.isAfter(running.antar.start))
          .take(3);
      if (next.isNotEmpty)
        b.writeln('Next antardashas: ${next.map(r).join('; ')}');
      final mahas = k.dasha.mahadashas;
      final i = mahas.indexWhere(
        (m) => m.lord == running.maha.lord && m.start == running.maha.start,
      );
      if (i >= 0 && i + 1 < mahas.length)
        b.writeln('Next mahadasha: ${r(mahas[i + 1])}');
    }

    final pc = bundle.panchang;
    final av = bundle.avakhada;
    b.writeln();
    b.writeln('BIRTH PANCHANG & AVAKHADA');
    b.writeln(
      'Tithi ${pc.tithiName} (${pc.paksha.name} paksha), ${pc.varaName}, yoga ${pc.yogaName}, '
      'karana ${pc.karanaName}',
    );
    b.writeln(
      'Varna ${av.varna}, Vashya ${av.vashya}, Yoni ${av.yoni}, Gana ${av.gana}, '
      'Nadi ${av.nadi}, Tatva ${av.tatva}',
    );

    if (today != null) {
      final t = today.kundli;
      b.writeln();
      b.writeln(
        'TODAY ${Fmt.utcDate(at, today.utcOffset)} (current transits, sidereal)',
      );
      for (final p in t.planets) {
        final fromMoon = (p.sign - moon.sign + 12) % 12 + 1;
        final fromLagna = lagna == null ? null : (p.sign - lagna + 12) % 12 + 1;
        b.writeln(
          '${p.graha.label}: ${Rashi.names[p.sign]}'
          '${p.retrograde && !p.graha.isNode ? ' (R)' : ''}, ${_ord(fromMoon)} from Moon'
          '${fromLagna == null ? '' : ', ${_ord(fromLagna)} from Lagna'}',
        );
      }
      final tp = today.panchang;
      b.writeln(
        'Today: tithi ${tp.tithiName} (${tp.paksha.name}), nakshatra ${tp.nakshatraName}, '
        'yoga ${tp.yogaName}, ${tp.varaName}',
      );
      final rel = (t.planet(Graha.saturn).sign - moon.sign + 12) % 12;
      final phase = SadeSati.phaseOf(rel);
      final dhaiya = SadeSati.dhaiyaOf(rel);
      b.writeln(
        'Sade Sati: ${phase == null ? 'not active' : 'active, ${phase.label.toLowerCase()}'}'
        '${dhaiya == DhaiyaKind.none ? '' : '; ${dhaiya.label}'}',
      );
    }
    return b.toString().trimRight();
  }

  static String _ord(int n) => switch (n) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${n}th',
  };

  static String _sign(int s) => '${Rashi.names[s]} (${Rashi.vedicNames[s]})';
}
