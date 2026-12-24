import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Interactive OpenStreetMap picker with a draggable/tappable target pin and
/// live geofence radius circle overlay.
class MapPinPicker extends StatelessWidget {
  const MapPinPicker({
    super.key,
    required this.mapController,
    required this.selectedPoint,
    required this.radiusMeters,
    required this.onPointSelected,
    this.userPoint,
    this.height = 260,
  });

  final MapController mapController;
  final LatLng selectedPoint;
  final double radiusMeters;
  final ValueChanged<LatLng> onPointSelected;
  final LatLng? userPoint;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: selectedPoint,
                initialZoom: _zoomForRadius(radiusMeters),
                minZoom: 3,
                maxZoom: 19,
                onTap: (_, point) => onPointSelected(point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.abhilashorgs.location_alarm',
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: selectedPoint,
                      radius: radiusMeters,
                      useRadiusInMeter: true,
                      color: AppTheme.coralAccent.withValues(alpha: 0.2),
                      borderColor: AppTheme.coralAccent,
                      borderStrokeWidth: 2.5,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    if (userPoint != null)
                      Marker(
                        point: userPoint!,
                        width: 24,
                        height: 24,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.blueAccent.withValues(alpha: 0.4),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    Marker(
                      point: selectedPoint,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppTheme.coralAccent,
                        size: 42,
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
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Tap anywhere on map to move pin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double _zoomForRadius(double radiusMeters) {
    if (radiusMeters <= 120) return 16.5;
    if (radiusMeters <= 300) return 15.2;
    if (radiusMeters <= 700) return 14.2;
    if (radiusMeters <= 1500) return 13.0;
    return 11.8;
  }
}
