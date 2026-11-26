import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../data/geo/timezone_service.dart';
import '../../data/models/birth_profile.dart';
import '../../data/models/city.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';

/// Full-screen offline city search. Pops with a [BirthPlace].
class PlaceSearchScreen extends ConsumerStatefulWidget {
  const PlaceSearchScreen({super.key});

  static Future<BirthPlace?> open(BuildContext context) =>
      Navigator.of(context).push<BirthPlace>(
        MaterialPageRoute(builder: (_) => const PlaceSearchScreen()),
      );

  @override
  ConsumerState<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends ConsumerState<PlaceSearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _query = v);
    });
  }

  void _pick(City c) => Navigator.of(context).pop(
    BirthPlace(
      name: c.displayName,
      latitude: c.latitude,
      longitude: c.longitude,
      timezoneId: c.timezoneId,
    ),
  );

  Future<void> _manual() async {
    final place = await Navigator.of(context).push<BirthPlace>(
      MaterialPageRoute(
        builder: (_) => ManualPlaceScreen(initialName: _ctrl.text.trim()),
      ),
    );
    if (place != null && mounted) Navigator.of(context).pop(place);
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
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: repo.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load city list: $e')),
        data: (r) {
          final results = r.search(_query);
          return ListView(
            children: [
              if (_query.trim().isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Type the city, town or village of birth. '
                    'Add the state or country after a comma to narrow down, '
                    'e.g. "Durgapur, West Bengal".',
                  ),
                )
              else if (results.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No matching place found. Try a nearby bigger town, '
                    'or enter the coordinates manually.',
                  ),
                ),
              for (final c in results)
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(c.name),
                  subtitle: Text(
                    '${[c.state, c.country].where((s) => s.isNotEmpty).join(', ')}\n'
                    '${Fmt.latitude(c.latitude)}, ${Fmt.longitude(c.longitude)} · ${c.timezoneId}',
                  ),
                  isThreeLine: true,
                  onTap: () => _pick(c),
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
