import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../data/geo/city_repository.dart';
import '../../data/geo/current_location.dart';
import '../../data/geo/online_place_search.dart';
import '../../data/geo/timezone_service.dart';
import '../../data/models/birth_profile.dart';
import '../../data/models/city.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';

/// Full-screen place search. Results from the phone's offline list show at
/// once; when there is internet, OpenStreetMap places (villages, small towns)
/// are added automatically after a short pause. Also offers the phone's
/// current location. Pops with a [BirthPlace].
class PlaceSearchScreen extends ConsumerStatefulWidget {
  const PlaceSearchScreen({super.key});

  static Future<BirthPlace?> open(BuildContext context) =>
      Navigator.of(context).push<BirthPlace>(
        MaterialPageRoute(builder: (_) => const PlaceSearchScreen()),
      );

  @override
  ConsumerState<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

/// One row in the results: a place from the offline list or found online.
class _Hit {
  const _Hit.city(City this.city) : online = null;
  const _Hit.online(OnlinePlace this.online) : city = null;

  final City? city;
  final OnlinePlace? online;
}

class _PlaceSearchScreenState extends ConsumerState<PlaceSearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  Timer? _onlineTimer;
  String _query = '';

  /// Online answers already fetched in this screen, by query.
  final _cache = <String, List<OnlinePlace>>{};

  /// Online results and the query they belong to.
  String _onlineFor = '';
  List<OnlinePlace>? _online;
  bool _onlineBusy = false;

  /// The last online search failed because there is no internet.
  bool _offline = false;

  /// The last online search failed for another reason (service busy...).
  bool _onlineFailed = false;

  /// Only the newest online request may update the screen.
  int _requestId = 0;
  bool _locating = false;

  /// Online search waits for a pause in typing and needs this many letters,
  /// to be fair to the free service.
  static const onlinePause = Duration(milliseconds: 600);
  static const onlineMinLength = 3;

  @override
  void dispose() {
    _debounce?.cancel();
    _onlineTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _query = v);
    });
    _onlineTimer?.cancel();
    _onlineTimer = Timer(onlinePause, () => _searchOnline(v.trim()));
  }

  Future<void> _searchOnline(String q) async {
    if (!mounted) return;
    final id = ++_requestId;
    if (q.length < onlineMinLength) {
      setState(() {
        _online = null;
        _onlineFor = q;
        _onlineBusy = false;
      });
      return;
    }
    final cached = _cache[q];
    if (cached != null) {
      setState(() {
        _online = cached;
        _onlineFor = q;
        _onlineBusy = false;
      });
      return;
    }
    setState(() => _onlineBusy = true);
    try {
      final found = await ref.read(onlinePlaceSearchProvider).search(q);
      if (!mounted || id != _requestId) return; // a newer search is running
      _cache[q] = found;
      setState(() {
        _online = found;
        _onlineFor = q;
        _offline = false;
        _onlineFailed = false;
      });
    } on OnlineSearchException catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _online = null;
        _onlineFor = q;
        _offline = e.offline;
        _onlineFailed = !e.offline;
      });
    } finally {
      if (mounted && id == _requestId) setState(() => _onlineBusy = false);
    }
  }

  /// Online results first (they include villages and are ranked by
  /// relevance), then the rest of the offline list. A place in both lists is
  /// shown once, using the offline entry (its time zone is exact).
  List<_Hit> _merge(List<City> offline, List<OnlinePlace>? online) {
    if (online == null || online.isEmpty) return [for (final c in offline) _Hit.city(c)];
    final used = <City>{};
    final out = <_Hit>[];
    for (final p in online) {
      final key = normalizeForSearch(p.name);
      City? same;
      for (final c in offline) {
        if (!used.contains(c) &&
            c.searchKey == key &&
            CityRepository.distanceKm(c.latitude, c.longitude, p.latitude, p.longitude) < 15) {
          same = c;
          break;
        }
      }
      if (same != null) {
        used.add(same);
        out.add(_Hit.city(same));
      } else {
        out.add(_Hit.online(p));
      }
    }
    for (final c in offline) {
      if (!used.contains(c)) out.add(_Hit.city(c));
    }
    return out;
  }

  void _pick(City c) => Navigator.of(context).pop(
        BirthPlace(
          name: c.displayName,
          latitude: c.latitude,
          longitude: c.longitude,
          timezoneId: c.timezoneId,
        ),
      );

  /// The time zone of a point: that of the nearest known city in the same
  /// country (shown in the birth form, so the person can check it).
  static String _zoneFor(CityRepository repo, double lat, double lon, {String? country}) =>
      repo.nearest(lat, lon, country: country)?.timezoneId ?? 'UTC';

  void _pickOnline(CityRepository repo, OnlinePlace p) => Navigator.of(context).pop(
        BirthPlace(
          name: p.displayName,
          latitude: p.latitude,
          longitude: p.longitude,
          timezoneId: _zoneFor(repo, p.latitude, p.longitude, country: p.country),
        ),
      );

  Future<void> _useCurrentLocation(CityRepository repo) async {
    if (_locating) return;
    setState(() => _locating = true);
    final service = ref.read(currentLocationProvider);
    try {
      final pos = await service.locate();
      final near = repo.nearest(pos.latitude, pos.longitude);
      if (!mounted) return;
      Navigator.of(context).pop(
        BirthPlace(
          name: near == null ? 'Current location' : 'Near ${near.displayName}',
          latitude: pos.latitude,
          longitude: pos.longitude,
          timezoneId: near?.timezoneId ?? 'UTC',
        ),
      );
    } on LocationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(e.message),
          action: e.needsSettings
              ? SnackBarAction(label: 'Settings', onPressed: service.openSettings)
              : null,
        ));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _manual() async {
    final place = await Navigator.of(context).push<BirthPlace>(
      MaterialPageRoute(
        builder: (_) => ManualPlaceScreen(initialName: _ctrl.text.trim()),
      ),
    );
    if (place != null && mounted) Navigator.of(context).pop(place);
  }

  Widget _note(IconData icon, String text) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: muted, fontSize: 12.5))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(cityRepositoryProvider);
    return CosmicScaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search birth place (e.g. Kolkata)',
            border: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_ctrl.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _ctrl.clear();
                _onChanged('');
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: repo.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load city list: $e')),
        data: (r) {
          final q = _query.trim();
          // Online results are shown only for the text currently typed.
          final online = _onlineFor == q ? _online : null;
          final hits = _merge(r.search(_query), online);
          final searchingOnline = q.length >= onlineMinLength && (_onlineBusy || _onlineFor != q);
          final showsOnline = hits.any((h) => h.online != null);

          return ListView(
            children: [
              if (q.isEmpty) ...[
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Type the city, town or village of birth. '
                    'Add the state or country after a comma to narrow down, '
                    'e.g. "Durgapur, West Bengal".',
                  ),
                ),
                ListTile(
                  leading: _locating
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  title: const Text('Use my current location'),
                  subtitle: const Text(
                      'If you were born where you are now. Your location stays on this phone.'),
                  onTap: _locating ? null : () => _useCurrentLocation(r),
                ),
              ],
              if (searchingOnline) ...[
                const LinearProgressIndicator(minHeight: 2),
                _note(Icons.travel_explore, 'Looking for more places online...'),
              ] else if (q.length >= onlineMinLength && _onlineFor == q && _offline)
                _note(Icons.wifi_off, "You're offline: showing places saved on this phone.")
              else if (q.length >= onlineMinLength && _onlineFor == q && _onlineFailed)
                _note(Icons.cloud_off, 'Online search is unavailable right now: showing places saved on this phone.'),
              if (q.isNotEmpty && hits.isEmpty && !searchingOnline)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No place found. Check the spelling, try a nearby town, '
                      'or enter the coordinates manually.'),
                ),
              for (final h in hits)
                if (h.city != null)
                  ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(h.city!.name),
                    subtitle: Text(
                      '${[h.city!.state, h.city!.country].where((s) => s.isNotEmpty).join(', ')}\n'
                      '${Fmt.latitude(h.city!.latitude)}, ${Fmt.longitude(h.city!.longitude)} · ${h.city!.timezoneId}',
                    ),
                    isThreeLine: true,
                    onTap: () => _pick(h.city!),
                  )
                else
                  ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(h.online!.name),
                    subtitle: Text(
                      '${[h.online!.district, h.online!.state, h.online!.country].where((s) => s.isNotEmpty).join(', ')}\n'
                      '${Fmt.latitude(h.online!.latitude)}, ${Fmt.longitude(h.online!.longitude)}'
                      '${h.online!.kind.isEmpty ? '' : ' · ${h.online!.kind}'}',
                    ),
                    isThreeLine: true,
                    onTap: () => _pickOnline(r, h.online!),
                  ),
              if (showsOnline)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text('Some places: data (c) OpenStreetMap contributors.',
                      style: TextStyle(fontSize: 11.5)),
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.edit_location_alt_outlined),
                title: const Text('Enter place manually'),
                subtitle: const Text('Type latitude, longitude and time zone'),
                onTap: _manual,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Manual entry of a place that is not in the city list.
class ManualPlaceScreen extends StatefulWidget {
  const ManualPlaceScreen({super.key, this.initialName = ''});

  final String initialName;

  @override
  State<ManualPlaceScreen> createState() => _ManualPlaceScreenState();
}

class _ManualPlaceScreenState extends State<ManualPlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String? _tz = 'Asia/Kolkata';
  late final List<String> _zones = TimezoneService.allZoneIds();

  @override
  void dispose() {
    _name.dispose();
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  String? _validateCoord(String? v, double max) {
    final d = double.tryParse(v?.trim() ?? '');
    if (d == null) return 'Enter a number, e.g. 22.5726';
    if (d.abs() > max) return 'Must be between -$max and $max';
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate() || _tz == null) return;
    Navigator.of(context).pop(
      BirthPlace(
        name: _name.text.trim(),
        latitude: double.parse(_lat.text.trim()),
        longitude: double.parse(_lon.text.trim()),
        timezoneId: _tz!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CosmicScaffold(
      appBar: AppBar(title: const Text('Enter place manually')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Place name'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Enter a name' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _lat,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Latitude',
                helperText: 'Decimal degrees. North positive, South negative',
              ),
              validator: (v) => _validateCoord(v, 90),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _lon,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Longitude',
                helperText: 'Decimal degrees. East positive, West negative',
              ),
              validator: (v) => _validateCoord(v, 180),
            ),
            const SizedBox(height: 16),
            Autocomplete<String>(
              initialValue: TextEditingValue(text: _tz ?? ''),
              optionsBuilder: (v) {
                final q = v.text.toLowerCase();
                return _zones
                    .where((z) => z.toLowerCase().contains(q))
                    .take(50);
              },
              onSelected: (z) => setState(() => _tz = z),
              fieldViewBuilder: (context, ctrl, focus, onSubmit) =>
                  TextFormField(
                    controller: ctrl,
                    focusNode: focus,
                    decoration: const InputDecoration(
                      labelText: 'Time zone',
                      helperText: 'e.g. Asia/Kolkata, Europe/London',
                    ),
                    onChanged: (v) =>
                        _tz = TimezoneService.isValidZone(v) ? v : null,
                    validator: (v) => TimezoneService.isValidZone(v ?? '')
                        ? null
                        : 'Pick a time zone from the list',
                  ),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Use this place')),
          ],
        ),
      ),
    );
  }
}
