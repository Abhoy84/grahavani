import 'constants.dart';

enum DashaLevel { maha, antar, pratyantar }

/// One Vimshottari period. Times are UTC.
class DashaPeriod {
  const DashaPeriod({
    required this.lord,
    required this.level,
    required this.start,
    required this.end,
  });

  final Graha lord;
  final DashaLevel level;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  double get years => end.difference(start).inMicroseconds / (365.25 * 86400e6);
}

/// The running Maha / Antar / Pratyantar dasha.
class RunningDasha {
  const RunningDasha(this.maha, this.antar, this.pratyantar);

  final DashaPeriod maha;
  final DashaPeriod antar;
  final DashaPeriod pratyantar;
}

/// Vimshottari dasha from the Moon's sidereal longitude.
///
/// The year is 365.25 days. The first mahadasha starts BEFORE birth (at the
/// moment the Moon entered its nakshatra) so that the balance at birth is the
/// unexpired part of it.
class VimshottariDasha {
  VimshottariDasha({required this.birthUtc, required this.moonLongitude})
      : balanceLord = Nakshatra.lord((moonLongitude / Nakshatra.span).floor() % 27) {
    final elapsedFraction = (moonLongitude % Nakshatra.span) / Nakshatra.span;
    final firstYears = VimshottariOrder.years[balanceLord]!;
    balanceYearsAtBirth = (1.0 - elapsedFraction) * firstYears;

    var start = birthUtc.subtract(_days(elapsedFraction * firstYears * _yearDays));
    final startIdx = VimshottariOrder.sequence.indexOf(balanceLord);
    final list = <DashaPeriod>[];
    for (var i = 0; i < 9; i++) {
      final lord = VimshottariOrder.sequence[(startIdx + i) % 9];
      final end = start.add(_days(VimshottariOrder.years[lord]! * _yearDays));
      list.add(DashaPeriod(lord: lord, level: DashaLevel.maha, start: start, end: end));
      start = end;
    }
    mahadashas = List.unmodifiable(list);
  }

  static const _yearDays = 365.25;

  final DateTime birthUtc;
  final double moonLongitude;

  /// Lord of the dasha running at birth.
  final Graha balanceLord;

  /// Years of [balanceLord]'s dasha remaining at birth.
  late final double balanceYearsAtBirth;

  /// Nine mahadashas covering 120 years from the (pre-birth) start.
  late final List<DashaPeriod> mahadashas;

  static Duration _days(double d) => Duration(microseconds: (d * 86400e6).round());

  /// The nine sub-periods of [parent], starting with its own lord.
  static List<DashaPeriod> subPeriods(DashaPeriod parent) {
    final level = switch (parent.level) {
      DashaLevel.maha => DashaLevel.antar,
      DashaLevel.antar => DashaLevel.pratyantar,
      DashaLevel.pratyantar => throw ArgumentError('Pratyantar has no sub-periods here'),
    };
    final total = parent.end.difference(parent.start).inMicroseconds;
    final startIdx = VimshottariOrder.sequence.indexOf(parent.lord);
    final out = <DashaPeriod>[];
    var cumulative = 0.0;
    var start = parent.start;
    for (var i = 0; i < 9; i++) {
      final lord = VimshottariOrder.sequence[(startIdx + i) % 9];
      cumulative += VimshottariOrder.years[lord]! / VimshottariOrder.totalYears;
      // Compute from the cumulative fraction so the last end equals parent.end.
      final end = i == 8
          ? parent.end
          : parent.start.add(Duration(microseconds: (total * cumulative).round()));
      out.add(DashaPeriod(lord: lord, level: level, start: start, end: end));
      start = end;
    }
    return out;
  }

  List<DashaPeriod> antardashas(DashaPeriod maha) => subPeriods(maha);

  List<DashaPeriod> pratyantars(DashaPeriod antar) => subPeriods(antar);

  /// The periods running at [t], or null if [t] is after the 120-year cycle
  /// or before the pre-birth start.
  RunningDasha? at(DateTime t) {
    for (final m in mahadashas) {
      if (!m.contains(t)) continue;
      final a = subPeriods(m).firstWhere((p) => p.contains(t));
      final p = subPeriods(a).firstWhere((p) => p.contains(t));
      return RunningDasha(m, a, p);
    }
    return null;
  }
}
