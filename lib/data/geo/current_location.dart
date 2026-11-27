import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationProblem { serviceOff, denied, deniedForever, unavailable }

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;

  /// True when only the phone's Settings can fix it.
  bool get needsSettings => problem == LocationProblem.deniedForever;

  String get message => switch (problem) {
        LocationProblem.serviceOff => 'Location is turned off. Please turn it on and try again.',
        LocationProblem.denied => 'Location permission was not given.',
        LocationProblem.deniedForever =>
          'Location permission is blocked for Grahavani. You can allow it in Settings.',
        LocationProblem.unavailable => 'Could not find your location. Please try again or search instead.',
      };

  @override
  String toString() => message;
}

/// The phone's current position. Asks for permission only when called (when
/// the person taps "Use my current location").
abstract class CurrentLocationService {
  /// Throws [LocationException].
  Future<({double latitude, double longitude})> locate();

  /// Opens the app's system settings (for a blocked permission).
  Future<void> openSettings();
}

/// Uses the device GPS / network location. Approximate accuracy is enough:
/// a kilometre makes no difference to a chart.
class DeviceLocationService implements CurrentLocationService {
  const DeviceLocationService();

  @override
  Future<({double latitude, double longitude})> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationProblem.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(LocationProblem.deniedForever);
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.unableToDetermine) {
      throw const LocationException(LocationProblem.denied);
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return (latitude: p.latitude, longitude: p.longitude);
    } on TimeoutException {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return (latitude: last.latitude, longitude: last.longitude);
      throw const LocationException(LocationProblem.unavailable);
    } catch (_) {
      throw const LocationException(LocationProblem.unavailable);
    }
  }

  @override
  Future<void> openSettings() => Geolocator.openAppSettings();
}
