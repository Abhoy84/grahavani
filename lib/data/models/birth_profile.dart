/// Gender of the person the kundli belongs to.
enum Gender {
  male('Male'),
  female('Female'),
  other('Other');

  const Gender(this.label);
  final String label;

  static Gender fromName(String? name) =>
      Gender.values.firstWhere((g) => g.name == name, orElse: () => Gender.other);
}

/// A wall-clock date and time as written on a birth certificate.
///
/// Deliberately NOT a [DateTime]: a [DateTime] is tied to the device time zone
/// and can silently shift times that fall into the device's DST gaps. The real
/// UTC instant is computed from these fields plus the birth place time zone.
class CivilDateTime {
  const CivilDateTime(this.year, this.month, this.day,
      [this.hour = 0, this.minute = 0, this.second = 0]);

  final int year, month, day, hour, minute, second;

  CivilDateTime copyWith({int? year, int? month, int? day, int? hour, int? minute, int? second}) =>
      CivilDateTime(year ?? this.year, month ?? this.month, day ?? this.day,
          hour ?? this.hour, minute ?? this.minute, second ?? this.second);

  /// ISO-8601 like `1990-05-12T14:30:00` (no zone).
  String toIso() => '${_p(year, 4)}-${_p(month)}-${_p(day)}'
      'T${_p(hour)}:${_p(minute)}:${_p(second)}';

  static CivilDateTime parse(String s) {
    final m = RegExp(r'^(-?\d+)-(\d+)-(\d+)T(\d+):(\d+):(\d+)$').firstMatch(s);
    if (m == null) throw FormatException('Bad civil date time: $s');
    final v = List.generate(6, (i) => int.parse(m.group(i + 1)!));
    return CivilDateTime(v[0], v[1], v[2], v[3], v[4], v[5]);
  }

  static String _p(int v, [int w = 2]) => v.toString().padLeft(w, '0');

  @override
  bool operator ==(Object other) => other is CivilDateTime && other.toIso() == toIso();

  @override
  int get hashCode => toIso().hashCode;

  @override
  String toString() => toIso();
}

/// Birth place with everything needed for astronomical calculations.
class BirthPlace {
  const BirthPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.timezoneId,
  });

  /// Display name, e.g. "Kolkata, West Bengal, India".
  final String name;

  /// Degrees, north positive.
  final double latitude;

  /// Degrees, east positive.
  final double longitude;

  /// IANA time zone id, e.g. "Asia/Kolkata".
  final String timezoneId;

  Map<String, dynamic> toJson() => {
        'name': name,
        'lat': latitude,
        'lon': longitude,
        'tz': timezoneId,
      };

  factory BirthPlace.fromJson(Map<String, dynamic> j) => BirthPlace(
        name: j['name'] as String,
        latitude: (j['lat'] as num).toDouble(),
        longitude: (j['lon'] as num).toDouble(),
        timezoneId: j['tz'] as String,
      );
}

/// A saved person (self, family member, friend) whose kundli the app shows.
class BirthProfile {
  const BirthProfile({
    required this.id,
    required this.name,
    required this.gender,
    required this.birth,
    required this.timeUnknown,
    required this.place,
    this.utcOffsetOverrideMinutes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final Gender gender;

  /// Local civil birth date and time at the birth place.
  /// When [timeUnknown] is true the time is set to 12:00.
  final CivilDateTime birth;
  final bool timeUnknown;
  final BirthPlace place;

  /// Manual UTC offset (minutes) used instead of the time zone database, for
  /// cases where the user knows the exact clock offset used at birth.
  final int? utcOffsetOverrideMinutes;

  final DateTime createdAt;
  final DateTime updatedAt;

  BirthProfile copyWith({
    String? name,
    Gender? gender,
    CivilDateTime? birth,
    bool? timeUnknown,
    BirthPlace? place,
    int? Function()? utcOffsetOverrideMinutes,
    DateTime? updatedAt,
  }) =>
      BirthProfile(
        id: id,
        name: name ?? this.name,
        gender: gender ?? this.gender,
        birth: birth ?? this.birth,
        timeUnknown: timeUnknown ?? this.timeUnknown,
        place: place ?? this.place,
        utcOffsetOverrideMinutes: utcOffsetOverrideMinutes != null
            ? utcOffsetOverrideMinutes()
            : this.utcOffsetOverrideMinutes,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'name': name,
        'gender': gender.name,
        'birth': birth.toIso(),
        'timeUnknown': timeUnknown,
        'place': place.toJson(),
        if (utcOffsetOverrideMinutes != null) 'utcOffsetOverride': utcOffsetOverrideMinutes,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory BirthProfile.fromJson(Map<String, dynamic> j) => BirthProfile(
        id: j['id'] as String,
        name: j['name'] as String,
        gender: Gender.fromName(j['gender'] as String?),
        birth: CivilDateTime.parse(j['birth'] as String),
        timeUnknown: j['timeUnknown'] as bool? ?? false,
        place: BirthPlace.fromJson(Map<String, dynamic>.from(j['place'] as Map)),
        utcOffsetOverrideMinutes: j['utcOffsetOverride'] as int?,
        createdAt: DateTime.parse(j['createdAt'] as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
      );
}
