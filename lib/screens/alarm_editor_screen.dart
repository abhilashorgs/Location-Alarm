import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/location_alarm.dart';
import '../models/saved_place.dart';
import '../services/alarm_controller.dart';
import '../services/place_search_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_pin_picker.dart';

/// Full-screen editor for creating or modifying a [LocationAlarm].
class AlarmEditorScreen extends StatefulWidget {
  const AlarmEditorScreen({
    super.key,
    this.existingAlarm,
    this.initialPoint,
    this.initialLabel,
    this.initialAddress,
  });

  final LocationAlarm? existingAlarm;
  final LatLng? initialPoint;
  final String? initialLabel;
  final String? initialAddress;

  @override
  State<AlarmEditorScreen> createState() => _AlarmEditorScreenState();
}

class _AlarmEditorScreenState extends State<AlarmEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();
  late final TextEditingController _labelCtrl;
  late final TextEditingController _noteCtrl;
  final _searchCtrl = TextEditingController();

  late LatLng _selectedPoint;
  late String _address;
  late double _radiusMeters;
  late TriggerMode _triggerMode;
  late AlarmSound _sound;
  late bool _vibrate;
  late bool _isRepeating;
  late List<int> _activeDays;
  late bool _hasTimeWindow;
  late int _startMinutes;
  late int _endMinutes;

  List<PlaceSuggestion> _suggestions = [];
  bool _searching = false;
  bool _resolvingAddress = false;
  Timer? _debounce;

  bool get _isEditing => widget.existingAlarm != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAlarm;
    final controller = context.read<AlarmController>();
    final userPos = controller.currentPosition;

    _selectedPoint = existing != null
        ? LatLng(existing.latitude, existing.longitude)
        : widget.initialPoint ??
              (userPos != null
                  ? LatLng(userPos.latitude, userPos.longitude)
                  : const LatLng(12.9716, 77.5946)); // Bengaluru default center

    _address = existing?.address ?? widget.initialAddress ?? '';
    _labelCtrl = TextEditingController(
      text: existing?.label ?? widget.initialLabel ?? '',
    );
    _noteCtrl = TextEditingController(text: existing?.note ?? '');
    _radiusMeters =
        existing?.radiusMeters ?? controller.settings.defaultRadiusMeters;
    _triggerMode = existing?.triggerMode ?? TriggerMode.enter;
    _sound = existing?.sound ?? AlarmSound.urgentBell;
    _vibrate = existing?.vibrate ?? true;
    _isRepeating = existing?.schedule.isRepeating ?? true;
    _activeDays = List<int>.from(
      existing?.schedule.activeDays ?? const [1, 2, 3, 4, 5, 6, 7],
    );
    _hasTimeWindow = existing?.schedule.hasTimeWindow ?? false;
    _startMinutes = existing?.schedule.startMinutes ?? 8 * 60;
    _endMinutes = existing?.schedule.endMinutes ?? 20 * 60;

    if (_address.isEmpty && existing == null && widget.initialPoint != null) {
      _reverseLookup(_selectedPoint);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _labelCtrl.dispose();
    _noteCtrl.dispose();
    _searchCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _suggestions = [];
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _searching = true);
      try {
        final results = await context.read<AlarmController>().searchPlaces(
          value,
        );
        if (!mounted) return;
        setState(() {
          _suggestions = results;
          _searching = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _searching = false);
      }
    });
  }

  void _selectSuggestion(PlaceSuggestion s) {
    final point = LatLng(s.latitude, s.longitude);
    setState(() {
      _selectedPoint = point;
      _address = s.displayName;
      if (_labelCtrl.text.trim().isEmpty) {
        _labelCtrl.text = s.name;
      }
      _suggestions = [];
      _searchCtrl.clear();
    });
    _mapController.move(point, 15.5);
    FocusScope.of(context).unfocus();
  }

  void _selectFavorite(SavedPlace p) {
    final point = LatLng(p.latitude, p.longitude);
    setState(() {
      _selectedPoint = point;
      _address = p.address;
      if (_labelCtrl.text.trim().isEmpty) {
        _labelCtrl.text = p.name;
      }
    });
    _mapController.move(point, 15.5);
  }

  Future<void> _reverseLookup(LatLng point) async {
    setState(() => _resolvingAddress = true);
    try {
      final result = await context.read<AlarmController>().reverseGeocode(
        point.latitude,
        point.longitude,
      );
      if (!mounted) return;
      if (result != null && result.isNotEmpty) {
        setState(() => _address = result);
      }
    } catch (_) {
      // Keep coordinates fallback gracefully if offline.
    } finally {
      if (mounted) setState(() => _resolvingAddress = false);
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startMinutes : _endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    if (picked == null) return;
    setState(() {
      final total = picked.hour * 60 + picked.minute;
      if (isStart) {
        _startMinutes = total;
      } else {
        _endMinutes = total;
      }
    });
  }

  Future<void> _saveFavoriteFromPin() async {
    final controller = context.read<AlarmController>();
    final name = _labelCtrl.text.trim().isNotEmpty
        ? _labelCtrl.text.trim()
        : (_address.isNotEmpty
              ? _address.split(',').first.trim()
              : 'Pinned Place');
    await controller.addSavedPlace(
      name: name,
      address: _address.isNotEmpty
          ? _address
          : '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}',
      latitude: _selectedPoint.latitude,
      longitude: _selectedPoint.longitude,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Saved "$name" to Favorites')));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<AlarmController>();
    final schedule = AlarmSchedule(
      isRepeating: _isRepeating,
      activeDays: _activeDays.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : (List<int>.from(_activeDays)..sort()),
      hasTimeWindow: _hasTimeWindow,
      startMinutes: _startMinutes,
      endMinutes: _endMinutes,
    );

    if (_isEditing) {
      await controller.updateAlarm(
        widget.existingAlarm!.copyWith(
          label: _labelCtrl.text.trim(),
          note: _noteCtrl.text.trim(),
          address: _address.trim(),
          latitude: _selectedPoint.latitude,
          longitude: _selectedPoint.longitude,
          radiusMeters: _radiusMeters,
          triggerMode: _triggerMode,
          sound: _sound,
          vibrate: _vibrate,
          schedule: schedule,
        ),
      );
    } else {
      await controller.addAlarm(
        label: _labelCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
        address: _address.trim(),
        latitude: _selectedPoint.latitude,
        longitude: _selectedPoint.longitude,
        radiusMeters: _radiusMeters,
        triggerMode: _triggerMode,
        sound: _sound,
        vibrate: _vibrate,
        schedule: schedule,
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();
    final theme = Theme.of(context);
    final userPos = controller.currentPosition;
    final favorites = controller.places;
    final radiusLabel = _radiusMeters >= 1000
        ? '${(_radiusMeters / 1000).toStringAsFixed(1)} km'
        : '${_radiusMeters.round()} m';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Alarm' : 'New Location Alarm'),
        actions: [
          TextButton.icon(
            onPressed: _saveFavoriteFromPin,
            icon: const Icon(Icons.bookmark_add_outlined, size: 19),
            label: const Text('Save place'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            // Search places bar
            TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search address or place (OpenStreetMap)...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : (_searchCtrl.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _suggestions = []);
                              },
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null),
              ),
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Card(
                child: Column(
                  children: _suggestions
                      .map(
                        (s) => ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.place_outlined,
                            color: AppTheme.coralAccent,
                          ),
                          title: Text(
                            s.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            s.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _selectSuggestion(s),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            if (favorites.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: favorites
                      .map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: const Icon(Icons.star_rounded, size: 16),
                            label: Text(p.name),
                            onPressed: () => _selectFavorite(p),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            MapPinPicker(
              mapController: _mapController,
              selectedPoint: _selectedPoint,
              radiusMeters: _radiusMeters,
              userPoint: userPos != null
                  ? LatLng(userPos.latitude, userPos.longitude)
                  : null,
              onPointSelected: (point) {
                setState(() => _selectedPoint = point);
                _reverseLookup(point);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _resolvingAddress
                        ? 'Resolving address...'
                        : (_address.isNotEmpty
                              ? _address
                              : '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (userPos != null)
                  IconButton(
                    tooltip: 'Use current location',
                    onPressed: () {
                      final p = LatLng(userPos.latitude, userPos.longitude);
                      setState(() => _selectedPoint = p);
                      _mapController.move(p, 15.5);
                      _reverseLookup(p);
                    },
                    icon: const Icon(Icons.my_location_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _labelCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Alarm label',
                hintText: 'e.g. Wake up at Central Station',
                prefixIcon: Icon(Icons.label_outline_rounded),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please enter an alarm label'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reminder note (optional)',
                hintText: 'e.g. Grab keys and umbrella',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Geofence radius',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.coralAccent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            radiusLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppTheme.coralAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _radiusMeters.clamp(50, 5000),
                      min: 50,
                      max: 5000,
                      divisions: 99,
                      activeColor: AppTheme.coralAccent,
                      label: radiusLabel,
                      onChanged: (value) {
                        setState(
                          () => _radiusMeters = (value / 50).round() * 50,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Trigger when',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<TriggerMode>(
                      segments: TriggerMode.values
                          .map(
                            (mode) => ButtonSegment<TriggerMode>(
                              value: mode,
                              icon: Icon(mode.icon, size: 17),
                              label: Text(mode.shortLabel),
                            ),
                          )
                          .toList(),
                      selected: {_triggerMode},
                      onSelectionChanged: (selection) {
                        setState(() => _triggerMode = selection.first);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Schedule',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Repeating alarm'),
                      subtitle: Text(
                        _isRepeating
                            ? 'Stays active on selected days'
                            : 'Disables automatically after firing once',
                      ),
                      value: _isRepeating,
                      onChanged: (v) => setState(() => _isRepeating = v),
                    ),
                    if (_isRepeating) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: List.generate(7, (index) {
                          final day = index + 1;
                          const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                          final selected = _activeDays.contains(day);
                          return FilterChip(
                            label: Text(labels[index]),
                            selected: selected,
                            onSelected: (value) {
                              setState(() {
                                if (value) {
                                  if (!_activeDays.contains(day)) {
                                    _activeDays.add(day);
                                  }
                                } else if (_activeDays.length > 1) {
                                  _activeDays.remove(day);
                                }
                              });
                            },
                          );
                        }),
                      ),
                    ],
                    const Divider(height: 24),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active time window'),
                      subtitle: const Text(
                        'Only ring between specific hours of the day',
                      ),
                      value: _hasTimeWindow,
                      onChanged: (v) => setState(() => _hasTimeWindow = v),
                    ),
                    if (_hasTimeWindow) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickTime(isStart: true),
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(
                                'From ${AlarmSchedule.formatMinutes(_startMinutes)}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickTime(isStart: false),
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(
                                'To ${AlarmSchedule.formatMinutes(_endMinutes)}',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alert style',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<AlarmSound>(
                      initialValue: _sound,
                      decoration: const InputDecoration(
                        labelText: 'Alarm sound',
                        prefixIcon: Icon(Icons.music_note_rounded),
                      ),
                      items: AlarmSound.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.label),
                            ),
                          )
                          .toList(),
                      onChanged: (s) {
                        if (s != null) setState(() => _sound = s);
                      },
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Vibrate'),
                      value: _vibrate,
                      onChanged: (v) => setState(() => _vibrate = v),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(_isEditing ? 'Save Changes' : 'Create Location Alarm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.coralAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
