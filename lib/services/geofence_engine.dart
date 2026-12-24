import 'dart:math' as math;

import '../models/location_alarm.dart';

/// Represents a geofence crossing event emitted by [GeofenceEngine].
class GeofenceTransition {
  const GeofenceTransition({
    required this.alarm,
    required this.transition,
    required this.distanceMeters,
    required this.timestamp,
  });

  final LocationAlarm alarm;
  final TriggerMode transition;
  final double distanceMeters;
  final DateTime timestamp;
}

/// Pure-Dart geofence evaluation engine using Haversine distance with
/// enter/exit hysteresis and cooldown protection against GPS jitter.
class GeofenceEngine {
  GeofenceEngine({
    this.exitHysteresisMeters = 25,
    this.retriggerCooldown = const Duration(minutes: 2),
  });

  /// Extra buffer outside `radiusMeters` required before marking an alarm as
  /// exited again, reducing false chatter near the boundary.
  final double exitHysteresisMeters;

  /// Minimum interval between repeated triggers for the same alarm.
  final Duration retriggerCooldown;

  final Map<String, bool> _insideState = {};

  /// Computes great-circle distance in meters between two WGS-84 coordinates.
  static double distanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// Formats a distance using metric or imperial units.
  static String formatDistance(double meters, {bool metric = true}) {
    if (metric) {
      if (meters < 1000) return '${meters.round()} m';
      return '${(meters / 1000).toStringAsFixed(meters < 10000 ? 2 : 1)} km';
    }
    final feet = meters * 3.28084;
    if (feet < 1000) return '${feet.round()} ft';
    final miles = meters / 1609.344;
    return '${miles.toStringAsFixed(miles < 10 ? 2 : 1)} mi';
  }

  /// Evaluates all alarms against a new GPS fix and returns any triggered
  /// transitions.
  ///
  /// The first fix observed for an alarm seeds its inside/outside state without
  /// firing unexpectedly, preventing instant false alarms when opening the app
  /// while already standing at a saved place.
  List<GeofenceTransition> evaluate({
    required double latitude,
    required double longitude,
    required List<LocationAlarm> alarms,
    required DateTime now,
  }) {
    final activeIds = alarms.map((a) => a.id).toSet();
    _insideState.removeWhere((id, _) => !activeIds.contains(id));

    final triggered = <GeofenceTransition>[];

    for (final alarm in alarms) {
      if (!alarm.isEnabled) {
        _insideState.remove(alarm.id);
        continue;
      }

      final dist = distanceMeters(
        lat1: latitude,
        lon1: longitude,
        lat2: alarm.latitude,
        lon2: alarm.longitude,
      );

      final previousInside = _insideState[alarm.id];
      final isNowInside = previousInside == true
          ? dist <= (alarm.radiusMeters + exitHysteresisMeters)
          : dist <= alarm.radiusMeters;

      _insideState[alarm.id] = isNowInside;

      // Seed state on first fix for this alarm.
      if (previousInside == null) continue;
      if (previousInside == isNowInside) continue;

      final transition = isNowInside ? TriggerMode.enter : TriggerMode.exit;
      if (!_matchesMode(alarm.triggerMode, transition)) continue;
      if (!alarm.schedule.isActiveAt(now)) continue;
      if (alarm.isSnoozedAt(now)) continue;

      final last = alarm.lastTriggeredAt;
      if (last != null && now.difference(last) < retriggerCooldown) {
        continue;
      }

      triggered.add(
        GeofenceTransition(
          alarm: alarm,
          transition: transition,
          distanceMeters: dist,
          timestamp: now,
        ),
      );
    }

    return triggered;
  }

  /// Clears tracked state for an alarm (for example after editing its pin or
  /// radius, or deleting it).
  void resetAlarm(String alarmId) {
    _insideState.remove(alarmId);
  }

  /// Clears all tracked inside/outside state.
  void clear() {
    _insideState.clear();
  }

  bool? lastKnownInside(String alarmId) => _insideState[alarmId];

  static bool _matchesMode(TriggerMode configured, TriggerMode actual) {
    return switch (configured) {
      TriggerMode.both => true,
      TriggerMode.enter => actual == TriggerMode.enter,
      TriggerMode.exit => actual == TriggerMode.exit,
    };
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;
}
