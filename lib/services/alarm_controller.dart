import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/location_alarm.dart';
import '../models/saved_place.dart';
import 'geofence_engine.dart';
import 'location_service.dart';
import 'notification_service.dart';
import 'place_search_service.dart';
import 'storage_service.dart';

/// Currently ringing alarm state shown in the full-screen modal / banner.
class ActiveRingingAlarm {
  const ActiveRingingAlarm({
    required this.alarm,
    required this.transition,
    required this.distanceMeters,
    required this.triggeredAt,
    this.isSimulated = false,
  });

  final LocationAlarm alarm;
  final TriggerMode transition;
  final double distanceMeters;
  final DateTime triggeredAt;
  final bool isSimulated;
}

/// Central state controller for Location Alarm.
class AlarmController extends ChangeNotifier {
  AlarmController({
    StorageService? storage,
    GeofenceEngine? engine,
    LocationService? locationService,
    NotificationService? notificationService,
    PlaceSearchService? searchService,
    this._autoStartPlatformServices = true,
  }) : _storage = storage ?? StorageService(),
       _engine = engine ?? GeofenceEngine(),
       _locationService = locationService ?? LocationService(),
       _notificationService = notificationService ?? NotificationService(),
       _searchService = searchService ?? PlaceSearchService();

  final StorageService _storage;
  final GeofenceEngine _engine;
  final LocationService _locationService;
  final NotificationService _notificationService;
  final PlaceSearchService _searchService;
  final bool _autoStartPlatformServices;
  final _uuid = const Uuid();

  List<LocationAlarm> _alarms = [];
  List<SavedPlace> _places = [];
  List<AlarmTriggerEvent> _history = [];
  AppSettings _settings = const AppSettings();

  bool _initialized = false;
  bool _isMonitoring = false;
  bool _notificationsGranted = false;
  LocationAccessStatus _locationStatus = LocationAccessStatus.denied;
  Position? _currentPosition;
  ActiveRingingAlarm? _ringingAlarm;
  String? _statusError;

  StreamSubscription<Position>? _positionSub;
  final Map<String, Timer> _snoozeTimers = {};
  Timer? _vibrationPulseTimer;

  // Public getters
  List<LocationAlarm> get alarms => List.unmodifiable(_alarms);
  List<SavedPlace> get places => List.unmodifiable(_places);
  List<AlarmTriggerEvent> get history => List.unmodifiable(_history);
  AppSettings get settings => _settings;
  bool get initialized => _initialized;
  bool get isMonitoring => _isMonitoring;
  bool get notificationsGranted => _notificationsGranted;
  LocationAccessStatus get locationStatus => _locationStatus;
  Position? get currentPosition => _currentPosition;
  ActiveRingingAlarm? get ringingAlarm => _ringingAlarm;
  String? get statusError => _statusError;

  int get activeAlarmCount => _alarms.where((a) => a.isEnabled).length;

  /// Distance in meters from the latest GPS fix to [alarm], if known.
  double? distanceTo(LocationAlarm alarm) {
    final pos = _currentPosition;
    if (pos == null) return null;
    return GeofenceEngine.distanceMeters(
      lat1: pos.latitude,
      lon1: pos.longitude,
      lat2: alarm.latitude,
      lon2: alarm.longitude,
    );
  }

  String? formattedDistanceTo(LocationAlarm alarm) {
    final dist = distanceTo(alarm);
    if (dist == null) return null;
    return GeofenceEngine.formatDistance(
      dist,
      metric: _settings.useMetricUnits,
    );
  }

  Future<void> initialize() async {
    if (_initialized) return;

    _alarms = await _storage.loadAlarms();
    _places = await _storage.loadPlaces();
    _history = await _storage.loadHistory();
    _settings = await _storage.loadSettings();

    if (_autoStartPlatformServices) {
      await _notificationService.initialize(onResponse: _handleNotificationTap);
      _locationStatus = await _locationService.checkStatus();
      if (_locationStatus.canTrack) {
        _currentPosition = await _locationService.getCurrentPosition(
          highAccuracy: _settings.highAccuracy,
        );
        if (_currentPosition != null) {
          _engine.evaluate(
            latitude: _currentPosition!.latitude,
            longitude: _currentPosition!.longitude,
            alarms: _alarms,
            now: DateTime.now(),
          );
        }
        if (_settings.monitoringEnabled && activeAlarmCount > 0) {
          await _startMonitoringStream();
        }
      }
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> requestLocationPermission() async {
    _statusError = null;
    _locationStatus = await _locationService.requestPermission();
    if (_locationStatus.canTrack) {
      _currentPosition = await _locationService.getCurrentPosition(
        highAccuracy: _settings.highAccuracy,
      );
      if (_settings.monitoringEnabled) {
        await _startMonitoringStream();
      }
    }
    notifyListeners();
  }

  Future<void> requestNotificationPermission() async {
    _notificationsGranted = await _notificationService.requestPermissions();
    notifyListeners();
  }

  Future<void> refreshLocation() async {
    _statusError = null;
    _locationStatus = await _locationService.checkStatus();
    if (!_locationStatus.canTrack) {
      notifyListeners();
      return;
    }
    final pos = await _locationService.getCurrentPosition(
      highAccuracy: _settings.highAccuracy,
    );
    if (pos != null) {
      _onNewPosition(pos);
    }
    notifyListeners();
  }

  Future<void> openAppSettings() => _locationService.openAppSettings();
  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<void> addAlarm({
    required String label,
    required double latitude,
    required double longitude,
    required double radiusMeters,
    String address = '',
    String note = '',
    TriggerMode triggerMode = TriggerMode.enter,
    AlarmSound sound = AlarmSound.urgentBell,
    bool vibrate = true,
    AlarmSchedule schedule = const AlarmSchedule(),
  }) async {
    final alarm = LocationAlarm(
      id: _uuid.v4(),
      label: label.trim().isEmpty ? 'Location Alarm' : label.trim(),
      address: address.trim(),
      note: note.trim(),
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      triggerMode: triggerMode,
      isEnabled: true,
      sound: sound,
      vibrate: vibrate,
      schedule: schedule,
      createdAt: DateTime.now(),
    );
    _alarms = [alarm, ..._alarms];
    await _storage.saveAlarms(_alarms);
    _seedSingleAlarm(alarm);
    await _syncMonitoringState();
    notifyListeners();
  }

  Future<void> updateAlarm(LocationAlarm updated) async {
    _alarms = _alarms.map((a) => a.id == updated.id ? updated : a).toList();
    _engine.resetAlarm(updated.id);
    _snoozeTimers.remove(updated.id)?.cancel();
    await _storage.saveAlarms(_alarms);
    _seedSingleAlarm(updated);
    await _syncMonitoringState();
    notifyListeners();
  }

  Future<void> toggleAlarm(String alarmId, bool enabled) async {
    _alarms = _alarms.map((a) {
      if (a.id != alarmId) return a;
      return a.copyWith(isEnabled: enabled, clearSnooze: !enabled);
    }).toList();
    if (!enabled) {
      _engine.resetAlarm(alarmId);
      _snoozeTimers.remove(alarmId)?.cancel();
      await _notificationService.cancelAlarmNotification(alarmId);
    } else {
      final match = _findAlarm(alarmId);
      if (match != null) _seedSingleAlarm(match);
    }
    await _storage.saveAlarms(_alarms);
    await _syncMonitoringState();
    notifyListeners();
  }

  Future<void> deleteAlarm(String alarmId) async {
    _alarms = _alarms.where((a) => a.id != alarmId).toList();
    _engine.resetAlarm(alarmId);
    _snoozeTimers.remove(alarmId)?.cancel();
    if (_ringingAlarm?.alarm.id == alarmId) {
      _stopVibrationLoop();
      _ringingAlarm = null;
    }
    await _notificationService.cancelAlarmNotification(alarmId);
    await _storage.saveAlarms(_alarms);
    await _syncMonitoringState();
    notifyListeners();
  }

  /// Triggers an alarm immediately so users can verify the ringing screen,
  /// snooze, and dismiss flow without leaving their desk.
  Future<void> simulateTrigger(LocationAlarm alarm) async {
    final transition = alarm.triggerMode == TriggerMode.exit
        ? TriggerMode.exit
        : TriggerMode.enter;
    final dist = distanceTo(alarm) ?? 0;
    await _fireAlarm(
      alarm: alarm,
      transition: transition,
      distanceMeters: dist,
      timestamp: DateTime.now(),
      isSimulated: true,
    );
  }

  /// Snoozes the currently ringing alarm for [minutes] (defaults to settings).
  Future<void> snoozeRingingAlarm({int? minutes}) async {
    final active = _ringingAlarm;
    if (active == null) return;
    final duration = Duration(minutes: minutes ?? _settings.snoozeMinutes);
    await snoozeAlarm(active.alarm.id, duration);
  }

  Future<void> snoozeAlarm(String alarmId, Duration duration) async {
    final alarm = _findAlarm(alarmId);
    if (alarm == null) return;
    final until = DateTime.now().add(duration);
    _alarms = _alarms
        .map((a) => a.id == alarmId ? a.copyWith(snoozedUntil: until) : a)
        .toList();
    await _storage.saveAlarms(_alarms);
    await _notificationService.cancelAlarmNotification(alarmId);

    if (_ringingAlarm?.alarm.id == alarmId) {
      _stopVibrationLoop();
      _ringingAlarm = null;
    }

    _snoozeTimers.remove(alarmId)?.cancel();
    _snoozeTimers[alarmId] = Timer(duration, () {
      final latest = _findAlarm(alarmId);
      if (latest == null || !latest.isEnabled) return;
      _fireAlarm(
        alarm: latest.copyWith(clearSnooze: true),
        transition: latest.triggerMode == TriggerMode.exit
            ? TriggerMode.exit
            : TriggerMode.enter,
        distanceMeters: distanceTo(latest) ?? 0,
        timestamp: DateTime.now(),
      );
    });

    notifyListeners();
  }

  Future<void> dismissRingingAlarm() async {
    final active = _ringingAlarm;
    if (active == null) return;
    await _notificationService.cancelAlarmNotification(active.alarm.id);
    _stopVibrationLoop();
    _ringingAlarm = null;
    notifyListeners();
  }

  Future<void> addSavedPlace({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    String category = 'pin',
  }) async {
    final place = SavedPlace(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'Saved Place' : name.trim(),
      address: address.trim(),
      latitude: latitude,
      longitude: longitude,
      category: category,
      createdAt: DateTime.now(),
    );
    _places = [place, ..._places];
    await _storage.savePlaces(_places);
    notifyListeners();
  }

  Future<void> deleteSavedPlace(String placeId) async {
    _places = _places.where((p) => p.id != placeId).toList();
    await _storage.savePlaces(_places);
    notifyListeners();
  }

  Future<List<PlaceSuggestion>> searchPlaces(String query) {
    return _searchService.search(query);
  }

  Future<String?> reverseGeocode(double latitude, double longitude) {
    return _searchService.reverseGeocode(
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<void> updateSettings(AppSettings updated) async {
    final accuracyChanged = updated.highAccuracy != _settings.highAccuracy;
    _settings = updated;
    await _storage.saveSettings(updated);
    if (accuracyChanged && _isMonitoring) {
      await _stopMonitoringStream();
    }
    await _syncMonitoringState();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history = [];
    await _storage.saveHistory(_history);
    notifyListeners();
  }

  Future<void> _syncMonitoringState() async {
    if (!_autoStartPlatformServices) return;
    final shouldMonitor =
        _settings.monitoringEnabled &&
        activeAlarmCount > 0 &&
        _locationStatus.canTrack;
    if (shouldMonitor && !_isMonitoring) {
      await _startMonitoringStream();
    } else if (!shouldMonitor && _isMonitoring) {
      await _stopMonitoringStream();
    }
  }

  Future<void> _startMonitoringStream() async {
    await _positionSub?.cancel();
    _statusError = null;
    try {
      _positionSub = _locationService
          .positionStream(highAccuracy: _settings.highAccuracy)
          .listen(
            _onNewPosition,
            onError: (Object error) {
              _statusError = 'Location updates paused: $error';
              _isMonitoring = false;
              notifyListeners();
            },
          );
      _isMonitoring = true;
    } catch (e) {
      _statusError = 'Unable to start location tracking: $e';
      _isMonitoring = false;
    }
  }

  Future<void> _stopMonitoringStream() async {
    await _positionSub?.cancel();
    _positionSub = null;
    _isMonitoring = false;
  }

  void _seedSingleAlarm(LocationAlarm alarm) {
    final pos = _currentPosition;
    if (pos == null || !alarm.isEnabled) return;
    _engine.evaluate(
      latitude: pos.latitude,
      longitude: pos.longitude,
      alarms: [alarm],
      now: DateTime.now(),
    );
  }

  void _onNewPosition(Position position) {
    _currentPosition = position;
    final transitions = _engine.evaluate(
      latitude: position.latitude,
      longitude: position.longitude,
      alarms: _alarms,
      now: DateTime.now(),
    );

    for (final event in transitions) {
      _fireAlarm(
        alarm: event.alarm,
        transition: event.transition,
        distanceMeters: event.distanceMeters,
        timestamp: event.timestamp,
      );
    }
    notifyListeners();
  }

  Future<void> _fireAlarm({
    required LocationAlarm alarm,
    required TriggerMode transition,
    required double distanceMeters,
    required DateTime timestamp,
    bool isSimulated = false,
  }) async {
    final updatedAlarm = alarm.copyWith(
      lastTriggeredAt: timestamp,
      clearSnooze: true,
      isEnabled: !isSimulated && !alarm.schedule.isRepeating
          ? false
          : alarm.isEnabled,
    );

    _alarms = _alarms.map((a) => a.id == alarm.id ? updatedAlarm : a).toList();
    await _storage.saveAlarms(_alarms);

    _history = [
      AlarmTriggerEvent(
        alarmId: alarm.id,
        alarmLabel: alarm.label,
        transition: transition,
        distanceMeters: distanceMeters,
        triggeredAt: timestamp,
        isSimulated: isSimulated,
      ),
      ..._history,
    ].take(50).toList();
    await _storage.saveHistory(_history);

    _ringingAlarm = ActiveRingingAlarm(
      alarm: updatedAlarm,
      transition: transition,
      distanceMeters: distanceMeters,
      triggeredAt: timestamp,
      isSimulated: isSimulated,
    );

    if (alarm.vibrate) {
      _startVibrationLoop();
    }

    if (_autoStartPlatformServices) {
      await _notificationService.showAlarmNotification(
        alarm: updatedAlarm,
        transition: transition,
        distanceLabel: GeofenceEngine.formatDistance(
          distanceMeters,
          metric: _settings.useMetricUnits,
        ),
      );
    }

    await _syncMonitoringState();
    notifyListeners();
  }

  void _handleNotificationTap(String alarmId, String? actionId) {
    if (actionId == NotificationService.snoozeActionId) {
      snoozeAlarm(alarmId, Duration(minutes: _settings.snoozeMinutes));
      return;
    }
    if (actionId == NotificationService.dismissActionId) {
      if (_ringingAlarm?.alarm.id == alarmId) {
        dismissRingingAlarm();
      } else {
        _notificationService.cancelAlarmNotification(alarmId);
      }
      return;
    }
    final alarm = _findAlarm(alarmId);
    if (alarm != null && _ringingAlarm == null) {
      _ringingAlarm = ActiveRingingAlarm(
        alarm: alarm,
        transition: alarm.triggerMode == TriggerMode.exit
            ? TriggerMode.exit
            : TriggerMode.enter,
        distanceMeters: distanceTo(alarm) ?? 0,
        triggeredAt: alarm.lastTriggeredAt ?? DateTime.now(),
      );
      notifyListeners();
    }
  }

  void _startVibrationLoop() {
    _stopVibrationLoop();
    HapticFeedback.heavyImpact();
    _vibrationPulseTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => HapticFeedback.heavyImpact(),
    );
  }

  void _stopVibrationLoop() {
    _vibrationPulseTimer?.cancel();
    _vibrationPulseTimer = null;
  }

  LocationAlarm? _findAlarm(String id) {
    for (final alarm in _alarms) {
      if (alarm.id == id) return alarm;
    }
    return null;
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _stopVibrationLoop();
    for (final timer in _snoozeTimers.values) {
      timer.cancel();
    }
    _searchService.dispose();
    super.dispose();
  }
}
