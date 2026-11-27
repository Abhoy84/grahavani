import 'package:intl/intl.dart';

import '../../data/models/birth_profile.dart';

abstract final class Fmt {
  static String latitude(double v) =>
      '${_dms(v.abs())} ${v >= 0 ? 'N' : 'S'}';

  static String longitude(double v) =>
      '${_dms(v.abs())} ${v >= 0 ? 'E' : 'W'}';

  /// 22.5626 -> 22°33'45"
  static String _dms(double v) {
    var totalSec = (v * 3600).round();
    final d = totalSec ~/ 3600;
    totalSec %= 3600;
    final m = totalSec ~/ 60, s = totalSec % 60;
    return '$d°${m.toString().padLeft(2, '0')}\'${s.toString().padLeft(2, '0')}"';
  }

  /// Degrees within a sign as 12°34'56".
  static String dms(double degrees) {
    var total = (degrees * 3600).round();
    final d = total ~/ 3600;
    total %= 3600;
    return '$d°${(total ~/ 60).toString().padLeft(2, '0')}\''
        '${(total % 60).toString().padLeft(2, '0')}"';
  }

  /// 1 -> "1st", 2 -> "2nd", 3 -> "3rd", 4 -> "4th", 12 -> "12th".
  static String ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };

  /// Date of a UTC instant as seen on the birth-place clock, e.g. "3 Jul 2031".
  static String utcDate(DateTime utc, Duration offset) {
    final t = utc.add(offset);
    return '${t.day} ${DateFormat.MMM().format(DateTime.utc(2000, t.month, 1))} ${t.year}';
  }

  /// Clock time of a UTC instant on the birth-place clock, e.g. "04:58 AM".
  static String clock(DateTime utc, Duration offset) {
    final t = utc.add(offset);
    final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${h12.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} '
        '${t.hour < 12 ? 'AM' : 'PM'}';
  }

  /// "12 May 1990"
  static String date(CivilDateTime c) {
    // Only used for month name lookup; components come from c directly.
    final month = DateFormat.MMM().format(DateTime.utc(2000, c.month, 1));
    return '${c.day} $month ${c.year}';
  }

  /// "02:30 PM"
  static String time(CivilDateTime c, {bool withSeconds = false}) {
    final h12 = c.hour % 12 == 0 ? 12 : c.hour % 12;
    final ampm = c.hour < 12 ? 'AM' : 'PM';
    String p(int v) => v.toString().padLeft(2, '0');
    return '${p(h12)}:${p(c.minute)}${withSeconds ? ':${p(c.second)}' : ''} $ampm';
  }

  static String birthLine(BirthProfile p) =>
      '${date(p.birth)}, ${p.timeUnknown ? 'time unknown' : time(p.birth)}';
}
