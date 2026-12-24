import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/location_alarm.dart';
import '../services/alarm_controller.dart';
import '../theme/app_theme.dart';
import 'alarm_editor_screen.dart';

/// Interactive OpenStreetMap overview displaying all configured geofences and
/// allowing one-tap alarm creation anywhere on the map.
class MapOverviewScreen extends StatefulWidget {
  const MapOverviewScreen({super.key});

  @override
  State<MapOverviewScreen> createState() => _MapOverviewScreenState();
}

class _MapOverviewScreenState extends State<MapOverviewScreen> {
  final _mapController = MapController();

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _openCreateAt(LatLng point) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AlarmEditorScreen(initialPoint: point)),
    );
  }

  void _openEdit(LocationAlarm alarm) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlarmEditorScreen(existingAlarm: alarm),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();
    final alarms = controller.alarms;
    final userPos = controller.currentPosition;
    final initialCenter = userPos != null
        ? LatLng(userPos.latitude, userPos.longitude)
        : (alarms.isNotEmpty
              ? LatLng(alarms.first.latitude, alarms.first.longitude)
              : const LatLng(12.9716, 77.5946));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Alarm Map',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (userPos != null)
            IconButton(
              tooltip: 'Center on me',
              onPressed: () => _mapController.move(
                LatLng(userPos.latitude, userPos.longitude),
                14.5,
              ),
              icon: const Icon(Icons.my_location_rounded),
            ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 13.5,
              minZoom: 3,
              maxZoom: 19,
              onLongPress: (_, point) => _openCreateAt(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.abhilashorgs.location_alarm',
              ),
              CircleLayer(
                circles: alarms.map((alarm) {
                  final color = alarm.isEnabled
                      ? AppTheme.coralAccent
                      : Colors.grey;
                  return CircleMarker(
                    point: LatLng(alarm.latitude, alarm.longitude),
                    radius: alarm.radiusMeters,
                    useRadiusInMeter: true,
                    color: color.withValues(alpha: alarm.isEnabled ? 0.2 : 0.1),
                    borderColor: color,
                    borderStrokeWidth: 2,
                  );
                }).toList(),
              ),
              MarkerLayer(
                markers: [
                  if (userPos != null)
                    Marker(
                      point: LatLng(userPos.latitude, userPos.longitude),
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blueAccent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  ...alarms.map(
                    (alarm) => Marker(
                      point: LatLng(alarm.latitude, alarm.longitude),
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () => _openEdit(alarm),
                        child: Icon(
                          Icons.location_on_rounded,
                          size: 40,
                          color: alarm.isEnabled
                              ? AppTheme.coralAccent
                              : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ExpandableAttributionLayer(
                initialExpansionDuration: Duration.zero,
                expandedBuilder: (context) =>
                    const Text('© OpenStreetMap contributors'),
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    alarms.isEmpty
                        ? 'Long-press anywhere to add an alarm'
                        : 'Tap a pin to edit · Long-press to add new',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'map_add_alarm_fab',
        onPressed: () => _openCreateAt(initialCenter),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('Add Here'),
      ),
    );
  }
}
