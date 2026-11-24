import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../astro/ephemeris/ephemeris.dart';
import '../astro/kundli.dart';
import 'geo/timezone_service.dart';
import 'models/birth_profile.dart';
import 'providers.dart';

/// Loads the bundled ephemeris (about 3 MB) once.
final ephemerisProvider = FutureProvider<Ephemeris>((ref) async {
  final data = await rootBundle.load('assets/data/ephemeris.bin');
  return Ephemeris.fromBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
});

/// Calculates the kundli of a saved profile.
///
/// Throws [EphemerisRangeException] for births outside 1850-2150.
Kundli buildKundliForProfile(BirthProfile p, Ephemeris eph) {
  final resolved = TimezoneService.resolveProfile(p);
  return KundliBuilder(eph).build(
    birthUtc: resolved.utc,
    latitude: p.place.latitude,
    longitudeEast: p.place.longitude,
    hasBirthTime: !p.timeUnknown,
  );
}

/// The kundli of the active profile (null when there is no profile).
final kundliProvider = FutureProvider<Kundli?>((ref) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return null;
  final eph = await ref.watch(ephemerisProvider.future);
  return buildKundliForProfile(profile, eph);
});
