/// A city from the bundled GeoNames dataset (assets/data/cities.tsv).
class City {
  const City({
    required this.name,
    required this.state,
    required this.country,
    required this.latitude,
    required this.longitude,
    required this.timezoneId,
    required this.population,
    required this.searchKey,
  });

  final String name;
  final String state;
  final String country;
  final double latitude;
  final double longitude;
  final String timezoneId;
  final int population;

  /// Lower-case ASCII key used for searching (e.g. "bankura" for "Bānkura").
  final String searchKey;

  String get displayName =>
      [name, state, country].where((s) => s.isNotEmpty).join(', ');

  /// Parses one TSV line:
  /// name, ascii_name, state, country, lat, lon, timezone, population.
  static City? fromTsv(String line) {
    final p = line.split('\t');
    if (p.length < 8) return null;
    final ascii = p[1].isEmpty ? p[0] : p[1];
    return City(
      name: p[0],
      state: p[2],
      country: p[3],
      latitude: double.parse(p[4]),
      longitude: double.parse(p[5]),
      timezoneId: p[6],
      population: int.tryParse(p[7]) ?? 0,
      searchKey: normalizeForSearch(ascii),
    );
  }
}

/// Lower-cases and strips everything except letters and digits.
String normalizeForSearch(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
