import 'dart:async';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/alarm_controller.dart';
import '../services/place_search_service.dart';
import '../theme/app_theme.dart';
import 'alarm_editor_screen.dart';

/// Search places via OpenStreetMap Nominatim and manage saved favorite spots.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<PlaceSuggestion> _results = [];
  bool _searching = false;
  String? _searchError;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().length < 2) {
      setState(() {
        _results = [];
        _searching = false;
        _searchError = null;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() {
        _searching = true;
        _searchError = null;
      });
      try {
        final found = await context.read<AlarmController>().searchPlaces(query);
        if (!mounted) return;
        setState(() {
          _results = found;
          _searching = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _searching = false;
          _searchError = 'Could not search places right now. Check connection.';
        });
      }
    });
  }

  void _createAlarmFor({
    required double lat,
    required double lon,
    required String label,
    required String address,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlarmEditorScreen(
          initialPoint: LatLng(lat, lon),
          initialLabel: label,
          initialAddress: address,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();
    final theme = Theme.of(context);
    final favorites = controller.places;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Saved Places',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search stations, offices, landmarks...',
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
                              setState(() {
                                _results = [];
                                _searchError = null;
                              });
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null),
            ),
          ),
          if (_searchError != null) ...[
            const SizedBox(height: 10),
            Text(
              _searchError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Search results',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: _results
                    .map(
                      (item) => ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.coralSoft,
                          child: Icon(
                            Icons.place_rounded,
                            color: AppTheme.coralAccent,
                          ),
                        ),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          item.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Save to favorites',
                              onPressed: () async {
                                await controller.addSavedPlace(
                                  name: item.name,
                                  address: item.displayName,
                                  latitude: item.latitude,
                                  longitude: item.longitude,
                                  category: item.category,
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Saved "${item.name}"'),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.star_outline_rounded),
                            ),
                            IconButton(
                              tooltip: 'Create alarm here',
                              onPressed: () => _createAlarmFor(
                                lat: item.latitude,
                                lon: item.longitude,
                                label: item.name,
                                address: item.displayName,
                              ),
                              icon: const Icon(
                                Icons.add_alarm_rounded,
                                color: AppTheme.coralAccent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Favorites',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (favorites.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 30,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.star_border_rounded,
                      size: 40,
                      color: theme.colorScheme.outline,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No favorite places yet',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Search above or tap "Save place" while creating an alarm to reuse spots quickly.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...favorites.map(
              (place) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.royalIndigo.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        color: AppTheme.coralAccent,
                      ),
                    ),
                    title: Text(
                      place.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      place.address.isNotEmpty
                          ? place.address
                          : '${place.latitude.toStringAsFixed(4)}, ${place.longitude.toStringAsFixed(4)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Create alarm',
                          onPressed: () => _createAlarmFor(
                            lat: place.latitude,
                            lon: place.longitude,
                            label: place.name,
                            address: place.address,
                          ),
                          icon: const Icon(
                            Icons.add_alarm_rounded,
                            color: AppTheme.coralAccent,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove favorite',
                          onPressed: () =>
                              controller.deleteSavedPlace(place.id),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
