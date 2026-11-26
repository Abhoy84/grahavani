import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../astro/avakhada.dart';
import '../astro/ephemeris/ephemeris.dart';
import '../astro/kundli.dart';
import '../astro/panchang.dart';
import 'geo/timezone_service.dart';
import 'models/birth_profile.dart';
import 'providers.dart';

/// Loads the bundled ephemeris (about 3 MB) once.
final ephemerisProvider = FutureProvider<Ephemeris>((ref) async {
  final data = await rootBundle.load('assets/data/ephemeris.bin');
  return Ephemeris.fromBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
});

/// Everything the Kundli screens show for one profile.
class KundliBundle {
  const KundliBundle({
    required this.kundli,
    required this.panchang,
    required this.avakhada,
    required this.utcOffset,
  });

  final Kundli kundli;
  final Panchang panchang;
  final Avakhada avakhada;

  /// Clock offset at the birth place at the moment of birth.
  final Duration utcOffset;
}

/// Calculates the kundli, birth Panchang and Avakhada of a saved profile.
///
/// Throws [EphemerisRangeException] for births outside 1850-2150.
KundliBundle buildKundliForProfile(BirthProfile p, Ephemeris eph) {
  final resolved = TimezoneService.resolveProfile(p);
  final kundli = KundliBuilder(eph).build(
    birthUtc: resolved.utc,
    latitude: p.place.latitude,
    longitudeEast: p.place.longitude,
    hasBirthTime: !p.timeUnknown,
  );
  final moon = kundli.moon;
  return KundliBundle(
    kundli: kundli,
    panchang: Panchang.forKundli(
      kundli: kundli,
      ephemeris: eph,
      latitude: p.place.latitude,
      longitudeEast: p.place.longitude,
      utcOffset: resolved.offset,
    ),
    avakhada: Avakhada.of(
      moonSign: moon.sign,
      moonDegreeInSign: moon.degreeInSign,
      nakshatra: moon.nakshatra,
    ),
    utcOffset: resolved.offset,
  );
}

/// The kundli bundle of the active profile (null when there is no profile).
final kundliProvider = FutureProvider<KundliBundle?>((ref) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return null;
  final eph = await ref.watch(ephemerisProvider.future);
  return buildKundliForProfile(profile, eph);
});

/// The sky right now at the active profile's birth place: current planet
/// positions (transits) and today's Panchang.
class TodaySky {
  const TodaySky({
    required this.kundli,
    required this.panchang,
    required this.utcOffset,
    required this.placeName,
  });

  final Kundli kundli;
  final Panchang panchang;
  final Duration utcOffset;
  final String placeName;
}

final todaySkyProvider = FutureProvider<TodaySky?>((ref) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return null;
  final eph = await ref.watch(ephemerisProvider.future);
  final now = DateTime.now().toUtc();
  final p = profile.place;
  final offset = profile.utcOffsetOverrideMinutes != null
      ? Duration(minutes: profile.utcOffsetOverrideMinutes!)
      : TimezoneService.offsetAt(p.timezoneId, now);
  final kundli = KundliBuilder(
    eph,
  ).build(birthUtc: now, latitude: p.latitude, longitudeEast: p.longitude);
  return TodaySky(
    kundli: kundli,
    panchang: Panchang.forKundli(
      kundli: kundli,
      ephemeris: eph,
      latitude: p.latitude,
      longitudeEast: p.longitude,
      utcOffset: offset,
    ),
    utcOffset: offset,
    placeName: p.name.split(',').first,
  );
});
