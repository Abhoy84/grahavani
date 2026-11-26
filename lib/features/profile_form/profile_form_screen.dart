import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/router/app_router.dart';
import '../../core/utils/formatters.dart';
import '../../data/geo/timezone_service.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';
import 'place_search_screen.dart';

/// Create or edit a birth profile.
class ProfileFormScreen extends ConsumerStatefulWidget {
  const ProfileFormScreen({
    super.key,
    this.profileId,
    this.isFirstProfile = false,
  });

  final String? profileId;
  final bool isFirstProfile;

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _offset = TextEditingController();

  BirthProfile? _existing;
  Gender _gender = Gender.male;
  CivilDateTime? _date; // only y/m/d used
  TimeOfDay? _time;
  bool _timeUnknown = false;
  BirthPlace? _place;
  bool _useOverride = false;
  bool _submitted = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final id = widget.profileId;
    if (id != null) {
      final p = ref.read(profilesProvider.notifier).byId(id);
      if (p != null) {
        _existing = p;
        _name.text = p.name;
        _gender = p.gender;
        _date = p.birth;
        _time = p.timeUnknown
            ? null
            : TimeOfDay(hour: p.birth.hour, minute: p.birth.minute);
        _timeUnknown = p.timeUnknown;
        _place = p.place;
        if (p.utcOffsetOverrideMinutes != null) {
          _useOverride = true;
          _offset.text = TimezoneService.formatOffset(
            Duration(minutes: p.utcOffsetOverrideMinutes!),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _offset.dispose();
    super.dispose();
  }

  CivilDateTime? get _civil {
    final d = _date;
    if (d == null) return null;
    if (_timeUnknown) return CivilDateTime(d.year, d.month, d.day, 12, 0, 0);
    final t = _time;
    if (t == null) return null;
    // Keep seconds from an existing profile if the time was not changed.
    final keepSec =
        _existing != null &&
            _existing!.birth.hour == t.hour &&
            _existing!.birth.minute == t.minute
        ? _existing!.birth.second
        : 0;
    return CivilDateTime(d.year, d.month, d.day, t.hour, t.minute, keepSec);
  }

  int? get _overrideMinutes =>
      _useOverride ? TimezoneService.parseOffset(_offset.text) : null;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: d == null
          ? DateTime(1995, 1, 1)
          : DateTime(d.year, d.month, d.day),
      firstDate: DateTime(1850),
      lastDate: now,
      helpText: 'Date of birth',
      initialEntryMode: DatePickerEntryMode.calendar,
    );
    if (picked != null) {
      setState(
        () => _date = CivilDateTime(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 6, minute: 0),
      helpText: 'Time of birth',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _pickPlace() async {
    final place = await PlaceSearchScreen.open(context);
    if (place != null) setState(() => _place = place);
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    final formOk = _formKey.currentState!.validate();
    final civil = _civil;
    final place = _place;
    if (!formOk || civil == null || place == null) return;

    setState(() => _saving = true);
    final now = DateTime.now();
    final profile = BirthProfile(
      id: _existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      gender: _gender,
      birth: civil,
      timeUnknown: _timeUnknown,
      place: place,
      utcOffsetOverrideMinutes: _overrideMinutes,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    await ref.read(profilesProvider.notifier).upsert(profile);
    await ref.read(activeProfileIdProvider.notifier).select(profile.id);
    if (!mounted) return;
    if (widget.isFirstProfile || !context.canPop()) {
      context.go(Routes.home);
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final errorStyle = TextStyle(color: scheme.error, fontSize: 12);

    return CosmicScaffold(
      appBar: AppBar(
        title: Text(_existing != null ? 'Edit birth details' : 'Birth details'),
      ),
      body: Form(
        key: _formKey,
        // A plain scroll view so every field (and the save button) stays built.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SizedBox(width: 120, child: ZodiacWheel())),
              const SizedBox(height: 14),
              Text(
                widget.isFirstProfile
                    ? 'Enter the birth details exactly as on the birth certificate for an accurate Kundli.'
                    : 'The exact moment and place of birth fix the Lagna and every house of the chart.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Celestial.of(context).muted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Please enter a name' : null,
              ),
              const SizedBox(height: 16),
              Text(
                'Gender',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Celestial.of(context).gold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<Gender>(
                segments: [
                  for (final g in Gender.values)
                    ButtonSegment(value: g, label: Text(g.label)),
                ],
                selected: {_gender},
                onSelectionChanged: (s) => setState(() => _gender = s.first),
              ),
              const SizedBox(height: 16),
              _PickerTile(
                key: const Key('dateTile'),
                icon: Icons.calendar_today_outlined,
                label: 'Date of birth',
                value: _date == null ? null : Fmt.date(_date!),
                onTap: _pickDate,
              ),
              if (_submitted && _date == null)
                Text('  Please choose the date of birth', style: errorStyle),
              const SizedBox(height: 12),
              _PickerTile(
                key: const Key('timeTile'),
                icon: Icons.access_time,
                label: 'Time of birth',
                value: _timeUnknown
                    ? 'Unknown (12:00 PM used)'
                    : _time == null
                    ? null
                    : Fmt.time(
                        CivilDateTime(2000, 1, 1, _time!.hour, _time!.minute),
                      ),
                onTap: _timeUnknown ? null : _pickTime,
              ),
              if (_submitted && !_timeUnknown && _time == null)
                Text('  Please choose the time of birth', style: errorStyle),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("I don't know my birth time"),
                subtitle: const Text(
                  'Lagna and house results will not be shown',
                ),
                value: _timeUnknown,
                onChanged: (v) => setState(() => _timeUnknown = v),
              ),
              const SizedBox(height: 4),
              _PickerTile(
                key: const Key('placeTile'),
                icon: Icons.place_outlined,
                label: 'Place of birth',
                value: _place?.name,
                onTap: _pickPlace,
              ),
              if (_submitted && _place == null)
                Text('  Please choose the place of birth', style: errorStyle),
              if (_place != null && _date != null) ...[
                const SizedBox(height: 12),
                _ResolvedInfo(
                  place: _place!,
                  local:
                      _civil ??
                      CivilDateTime(_date!.year, _date!.month, _date!.day, 12),
                  overrideMinutes: _overrideMinutes,
                ),
              ],
              const SizedBox(height: 8),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  initiallyExpanded: _useOverride,
                  title: const Text('Advanced'),
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Use a custom UTC offset'),
                      subtitle: const Text(
                        'Only if you know the exact clock offset used at birth (e.g. +05:30). '
                        'Otherwise the historical time zone is used automatically.',
                      ),
                      value: _useOverride,
                      onChanged: (v) => setState(() => _useOverride = v),
                    ),
                    if (_useOverride)
                      TextFormField(
                        controller: _offset,
                        decoration: const InputDecoration(
                          labelText: 'UTC offset',
                          hintText: '+05:30',
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) =>
                            _useOverride &&
                                TimezoneService.parseOffset(v ?? '') == null
                            ? 'Use the format +05:30 or -04:00'
                            : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _existing != null ? 'Save changes' : 'Create Kundli',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          enabled: onTap != null,
        ),
        isEmpty: value == null,
        child: Text(value ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Shows coordinates and the UTC offset in force at the birth moment so the
/// user can confirm them.
class _ResolvedInfo extends StatelessWidget {
  const _ResolvedInfo({
    required this.place,
    required this.local,
    this.overrideMinutes,
  });

  final BirthPlace place;
  final CivilDateTime local;
  final int? overrideMinutes;

  @override
  Widget build(BuildContext context) {
    final r = TimezoneService.resolve(
      local: local,
      timezoneId: place.timezoneId,
      overrideOffsetMinutes: overrideMinutes,
    );
    final scheme = Theme.of(context).colorScheme;
    final abbr =
        r.abbreviation.isNotEmpty && !r.abbreviation.startsWith(RegExp('[+-]'))
        ? ' (${r.abbreviation})'
        : '';
    final c = Celestial.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${Fmt.latitude(place.latitude)}, ${Fmt.longitude(place.longitude)}',
          ),
          const SizedBox(height: 4),
          Text(
            r.isOverride
                ? 'Manual offset: UTC${TimezoneService.formatOffset(r.offset)}'
                : '${place.timezoneId} · UTC${TimezoneService.formatOffset(r.offset)}$abbr on this date',
          ),
          if (r.isNonExistentLocalTime)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'This clock time was skipped by a daylight-saving change at this place. '
                'Please double-check the birth time.',
                style: TextStyle(color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
