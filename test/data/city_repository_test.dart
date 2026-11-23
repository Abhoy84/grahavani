import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/geo/city_repository.dart';
import 'package:grahavani/data/geo/timezone_service.dart';

void main() {
  late CityRepository repo;

  setUpAll(() {
    final raw = File(CityRepository.assetPath).readAsStringSync();
    repo = CityRepository(CityRepository.parseTsv(raw));
  });

  test('loads the full dataset', () {
    expect(repo.count, greaterThan(60000));
  });

  test('exact match ranks first', () {
    final r = repo.search('kolkata');
    expect(r.first.name, 'Kolkata');
    expect(r.first.state, 'West Bengal');
    expect(r.first.timezoneId, 'Asia/Kolkata');
    expect(r.first.latitude, closeTo(22.56, 0.05));
  });

  test('state filter after a comma', () {
    final r = repo.search('durgapur, west');
    expect(r, isNotEmpty);
    expect(r.every((c) => c.state == 'West Bengal'), isTrue);
  });

  test('ascii search finds names with diacritics', () {
    final r = repo.search('bankura');
    expect(r.any((c) => c.country == 'India'), isTrue);
  });

  test('country alias', () {
    final r = repo.search('springfield, usa');
    expect(r, isNotEmpty);
    expect(r.every((c) => c.country == 'United States'), isTrue);
  });

  test('empty query returns nothing', () {
    expect(repo.search('   '), isEmpty);
  });

  test('every city has a time zone known to the tz database', () {
    TimezoneService.ensureInitialized();
    final raw = File(CityRepository.assetPath).readAsStringSync();
    final zones = CityRepository.parseTsv(raw).map((c) => c.timezoneId).toSet();
    final unknown = zones.where((z) => !TimezoneService.isValidZone(z)).toList();
    expect(unknown, isEmpty, reason: 'Unknown zones: $unknown');
  });
}
