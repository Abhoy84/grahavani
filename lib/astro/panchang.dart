import 'astro_math.dart';
import 'constants.dart';
import 'ephemeris/ephemeris.dart';
import 'kundli.dart';
import 'sun_times.dart';

enum Paksha { shukla, krishna }

/// The five limbs of the Panchang at a moment (Tithi, Vara, Nakshatra, Yoga,
/// Karana) plus sunrise and sunset.
class Panchang {
  const Panchang({
    required this.tithiNumber,
    required this.karanaIndex,
    required this.yogaIndex,
    required this.varaIndex,
    required this.nakshatra,
    required this.pada,
    required this.sunTimes,
  });

  /// 1..30 (1-15 Shukla, 16-30 Krishna; 15 = Purnima, 30 = Amavasya).
  final int tithiNumber;

  /// 0..59 half-tithi index.
  final int karanaIndex;

  /// 0..26.
  final int yogaIndex;

  /// 0 = Sunday .. 6 = Saturday, with the day starting at sunrise.
  final int varaIndex;

  /// Moon's nakshatra 0..26 and pada 1..4.
  final int nakshatra;
  final int pada;

  final SunTimes sunTimes;

  Paksha get paksha => tithiNumber <= 15 ? Paksha.shukla : Paksha.krishna;

  /// 15 is Purnima; 30 is Amavasya; Krishna paksha repeats Pratipada..Chaturdashi.
  String get tithiName =>
      tithiNumber == 30 ? tithiNames[15] : tithiNames[(tithiNumber - 1) % 15];

  String get yogaName => yogaNames[yogaIndex];
  String get karanaName => karanaNameAt(karanaIndex);
  String get varaName => varaNames[varaIndex];
  Graha get varaLord => varaLords[varaIndex];
  String get nakshatraName => Nakshatra.names[nakshatra];

  /// Tithi names; index 15 is Amavasya (the 30th tithi).
  static const tithiNames = [
    'Pratipada', 'Dwitiya', 'Tritiya', 'Chaturthi', 'Panchami', 'Shashthi',
    'Saptami', 'Ashtami', 'Navami', 'Dashami', 'Ekadashi', 'Dwadashi',
    'Trayodashi', 'Chaturdashi', 'Purnima', 'Amavasya',
  ];

  static const yogaNames = [
    'Vishkambha', 'Priti', 'Ayushman', 'Saubhagya', 'Shobhana', 'Atiganda',
    'Sukarma', 'Dhriti', 'Shoola', 'Ganda', 'Vriddhi', 'Dhruva', 'Vyaghata',
    'Harshana', 'Vajra', 'Siddhi', 'Vyatipata', 'Variyana', 'Parigha', 'Shiva',
    'Siddha', 'Sadhya', 'Shubha', 'Shukla', 'Brahma', 'Indra', 'Vaidhriti',
  ];

  static const varaNames = [
    'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
  ];

  static const varaLords = [
    Graha.sun, Graha.moon, Graha.mars, Graha.mercury, Graha.jupiter, Graha.venus, Graha.saturn,
  ];

  static const _movableKaranas = [
    'Bava', 'Balava', 'Kaulava', 'Taitila', 'Gara', 'Vanija', 'Vishti',
  ];

  /// 60 half-tithis: Kimstughna first, seven movable karanas repeating eight
  /// times, then Shakuni, Chatushpada and Naga.
  static String karanaNameAt(int index) {
    if (index == 0) return 'Kimstughna';
    if (index >= 57) return const ['Shakuni', 'Chatushpada', 'Naga'][index - 57];
    return _movableKaranas[(index - 1) % 7];
  }

  /// Panchang of [kundli]'s birth moment. [utcOffset] is the clock offset at
  /// the birth place, used to find the local civil day for Sunrise/Vara.
  static Panchang forKundli({
    required Kundli kundli,
    required Ephemeris ephemeris,
    required double latitude,
    required double longitudeEast,
    required Duration utcOffset,
  }) {
    final moon = kundli.moon.longitude;
    final sun = kundli.sun.longitude;
    final diff = AstroMath.norm360(moon - sun);

    final local = kundli.birthUtc.add(utcOffset);
    final localMidnightUtc = DateTime.utc(local.year, local.month, local.day).subtract(utcOffset);
    final times = SunRiseSet.forDay(
      ephemeris: ephemeris,
      localMidnightUtc: localMidnightUtc,
      latitude: latitude,
      longitudeEast: longitudeEast,
    );

    // The Vedic day runs sunrise to sunrise: before sunrise it is still the
    // previous civil day's weekday.
    var civil = DateTime.utc(local.year, local.month, local.day);
    final rise = times.sunrise;
    if (rise != null && kundli.birthUtc.isBefore(rise)) {
      civil = civil.subtract(const Duration(days: 1));
    }

    return Panchang(
      tithiNumber: (diff / 12.0).floor() + 1,
      karanaIndex: (diff / 6.0).floor(),
      yogaIndex: (AstroMath.norm360(sun + moon) / Nakshatra.span).floor() % 27,
      varaIndex: civil.weekday % 7, // DateTime: Mon=1..Sun=7 -> Sun=0
      nakshatra: kundli.moon.nakshatra,
      pada: kundli.moon.pada,
      sunTimes: times,
    );
  }
}
