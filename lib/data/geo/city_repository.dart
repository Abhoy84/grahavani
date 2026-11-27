import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/city.dart';

/// Offline city search over the bundled GeoNames dataset (about 70k cities
/// with population >= 5000). Data: GeoNames.org, CC BY 4.0.
class CityRepository {
  CityRepository(this._cities);

  final List<City> _cities; // sorted by population, largest first

  int get count => _cities.length;

  static const assetPath = 'assets/data/cities.tsv';

  static Future<CityRepository> load() async {
    final raw = await rootBundle.loadString(assetPath, cache: false);
    final cities = await compute(parseTsv, raw);
    return CityRepository(cities);
  }

  static List<City> parseTsv(String raw) {
    final out = <City>[];
    // LineSplitter handles both LF and CRLF line endings.
    for (final line in const LineSplitter().convert(raw)) {
      if (line.isEmpty) continue;
      final c = City.fromTsv(line);
      if (c != null) out.add(c);
    }
    return out;
  }

  /// Searches by city name. Text after a comma filters by state or country,
  /// e.g. "durgapur, west bengal" or "springfield, usa".
  List<City> search(String query, {int limit = 30}) {
    final parts = query.split(',');
    final key = normalizeForSearch(parts.first);
    if (key.isEmpty) return const [];
    final filters = parts
        .skip(1)
        .map(normalizeForSearch)
        .where((f) => f.isNotEmpty)
        .toList();

    final exact = <City>[], prefix = <City>[], contains = <City>[];
    for (final c in _cities) {
      final k = c.searchKey;
      final int bucket;
      if (k == key) {
        bucket = 0;
      } else if (k.startsWith(key)) {
        bucket = 1;
      } else if (key.length >= 3 && k.contains(key)) {
        bucket = 2;
      } else {
        continue;
      }
      if (filters.isNotEmpty && !_matchesFilters(c, filters)) continue;
      (bucket == 0 ? exact : bucket == 1 ? prefix : contains).add(c);
      if (exact.length >= limit) break;
    }
    // Lists are already in population order because _cities is.
    return [...exact, ...prefix, ...contains].take(limit).toList();
  }

  /// The city closest to a point, preferring cities in [country] (matched by
  /// name) so that a place near a border gets its own country's time zone.
  /// Used to find the time zone of a place found online or by GPS.
  City? nearest(double latitude, double longitude, {String? country}) {
    final wanted = country == null ? null : normalizeForSearch(country);
    City? best, bestAny;
    var bestD = double.infinity, bestAnyD = double.infinity;
    for (final c in _cities) {
      final d = distanceKm(latitude, longitude, c.latitude, c.longitude);
      if (d < bestAnyD) {
        bestAnyD = d;
        bestAny = c;
      }
      if (wanted != null && d < bestD && normalizeForSearch(c.country) == wanted) {
        bestD = d;
        best = c;
      }
    }
    return best ?? bestAny;
  }

  /// Great-circle distance in kilometres.
  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
  }

  static bool _matchesFilters(City c, List<String> filters) {
    final state = normalizeForSearch(c.state);
    final country = normalizeForSearch(c.country);
    return filters.every((f) =>
        state.startsWith(f) || country.startsWith(f) || _countryAlias(f, country));
  }

  static bool _countryAlias(String f, String country) => switch (f) {
        'usa' || 'us' => country == 'unitedstates',
        'uk' => country == 'unitedkingdom',
        'uae' => country == 'unitedarabemirates',
        _ => false,
      };
}
