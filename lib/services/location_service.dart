import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// User-facing summary of current location permission & GPS service readiness.
enum LocationAccessStatus {
  grantedAlways,
  grantedWhileInUse,
  denied,
  deniedForever,
  serviceDisabled,
}

extension LocationAccessStatusX on LocationAccessStatus {
  bool get canTrack =>
      this == LocationAccessStatus.grantedAlways ||
      this == LocationAccessStatus.grantedWhileInUse;

  String get label => switch (this) {
    LocationAccessStatus.grantedAlways => 'Always allowed',
    LocationAccessStatus.grantedWhileInUse => 'While using app',
    LocationAccessStatus.denied => 'Permission required',
    LocationAccessStatus.deniedForever => 'Blocked in Settings',
    LocationAccessStatus.serviceDisabled => 'Location services off',
  };
}

/// Wraps [Geolocator] for permission checks, single fixes, and background-ready
/// position streams on Android, iOS, and Web.
class LocationService {
  Future<LocationAccessStatus> checkStatus() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return LocationAccessStatus.serviceDisabled;
    final permission = await Geolocator.checkPermission();
    return _mapPermission(permission);
  }

  Future<LocationAccessStatus> requestPermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return LocationAccessStatus.serviceDisabled;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return _mapPermission(permission);
  }

  Future<Position?> getCurrentPosition({bool highAccuracy = true}) async {
    final status = await checkStatus();
    if (!status.canTrack) return null;
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: highAccuracy
              ? LocationAccuracy.high
              : LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 12),
        ),
      );
    } catch (_) {
      return Geolocator.getLastKnownPosition();
    }
  }

  Stream<Position> positionStream({required bool highAccuracy}) {
    final accuracy = highAccuracy
        ? LocationAccuracy.high
        : LocationAccuracy.medium;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: accuracy,
          distanceFilter: 15,
          intervalDuration: const Duration(seconds: 10),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Location Alarm is monitoring',
            notificationText:
                'Watching your active geofences in the background.',
            enableWakeLock: true,
          ),
        ),
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return Geolocator.getPositionStream(
        locationSettings: AppleSettings(
          accuracy: accuracy,
          activityType: ActivityType.otherNavigation,
          distanceFilter: 15,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
        ),
      );
    }

    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: 15,
      ),
    );
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  LocationAccessStatus _mapPermission(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always => LocationAccessStatus.grantedAlways,
        LocationPermission.whileInUse => LocationAccessStatus.grantedWhileInUse,
        LocationPermission.deniedForever => LocationAccessStatus.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccessStatus.denied,
      };
}
