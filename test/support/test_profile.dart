import 'package:grahavani/data/models/birth_profile.dart';

/// 12 May 1990, 14:30 IST, Kolkata - the reference chart used across tests.
BirthProfile testProfile({String id = 'p1', bool timeUnknown = false}) => BirthProfile(
      id: id,
      name: 'Asha Roy',
      gender: Gender.female,
      birth: timeUnknown
          ? const CivilDateTime(1990, 5, 12, 12)
          : const CivilDateTime(1990, 5, 12, 14, 30),
      timeUnknown: timeUnknown,
      place: const BirthPlace(
          name: 'Kolkata, West Bengal, India',
          latitude: 22.5726,
          longitude: 88.3639,
          timezoneId: 'Asia/Kolkata'),
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
