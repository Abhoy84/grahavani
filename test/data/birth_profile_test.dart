import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/models/birth_profile.dart';

void main() {
  test('CivilDateTime ISO round trip', () {
    const c = CivilDateTime(1879, 3, 14, 11, 30, 5);
    expect(c.toIso(), '1879-03-14T11:30:05');
    expect(CivilDateTime.parse(c.toIso()), c);
  });

  test('BirthProfile JSON round trip', () {
    final p = BirthProfile(
      id: 'abc',
      name: 'Test Person',
      gender: Gender.female,
      birth: const CivilDateTime(1990, 5, 12, 14, 30),
      timeUnknown: false,
      place: const BirthPlace(
          name: 'Kolkata, West Bengal, India',
          latitude: 22.5626,
          longitude: 88.363,
          timezoneId: 'Asia/Kolkata'),
      utcOffsetOverrideMinutes: 330,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    final back = BirthProfile.fromJson(p.toJson());
    expect(back.id, p.id);
    expect(back.name, p.name);
    expect(back.gender, Gender.female);
    expect(back.birth, p.birth);
    expect(back.place.latitude, p.place.latitude);
    expect(back.place.timezoneId, 'Asia/Kolkata');
    expect(back.utcOffsetOverrideMinutes, 330);
    expect(back.createdAt, p.createdAt);
  });

  test('copyWith can clear the offset override', () {
    final p = BirthProfile(
      id: 'x',
      name: 'A',
      gender: Gender.male,
      birth: const CivilDateTime(2000, 1, 1),
      timeUnknown: true,
      place: const BirthPlace(name: 'P', latitude: 0, longitude: 0, timezoneId: 'UTC'),
      utcOffsetOverrideMinutes: 60,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect(p.copyWith(utcOffsetOverrideMinutes: () => null).utcOffsetOverrideMinutes, isNull);
    expect(p.copyWith(name: 'B').utcOffsetOverrideMinutes, 60);
  });
}
