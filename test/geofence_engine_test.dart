import 'package:flutter_test/flutter_test.dart';
import 'package:location_alarm/models/location_alarm.dart';
import 'package:location_alarm/services/geofence_engine.dart';

void main() {
  LocationAlarm buildAlarm({
    String id = 'a1',
    double lat = 12.9716,
    double lon = 77.5946,
    double radiusMeters = 200,
    TriggerMode triggerMode = TriggerMode.enter,
    bool isEnabled = true,
    AlarmSchedule schedule = const AlarmSchedule(),
    DateTime? lastTriggeredAt,
    DateTime? snoozedUntil,
  }) {
    return LocationAlarm(
      id: id,
      label: 'Test Alarm',
      latitude: lat,
      longitude: lon,
      radiusMeters: radiusMeters,
      triggerMode: triggerMode,
      isEnabled: isEnabled,
      schedule: schedule,
      lastTriggeredAt: lastTriggeredAt,
      snoozedUntil: snoozedUntil,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  group('GeofenceEngine distance & formatting', () {
    test('distance between identical coordinates is 0', () {
      final d = GeofenceEngine.distanceMeters(
        lat1: 12.9716,
        lon1: 77.5946,
        lat2: 12.9716,
        lon2: 77.5946,
      );
      expect(d, closeTo(0, 0.001));
    });

    test('distance approximates 1 degree of latitude (~111.19 km)', () {
      final d = GeofenceEngine.distanceMeters(
        lat1: 0,
        lon1: 0,
        lat2: 1,
        lon2: 0,
      );
      expect(d, closeTo(111195, 250));
    });

    test('formats metric and imperial distances cleanly', () {
      expect(GeofenceEngine.formatDistance(420), '420 m');
      expect(GeofenceEngine.formatDistance(2340), '2.34 km');
      expect(GeofenceEngine.formatDistance(15400), '15.4 km');
      expect(GeofenceEngine.formatDistance(100, metric: false), '328 ft');
      expect(GeofenceEngine.formatDistance(1609.344, metric: false), '1.00 mi');
    });
  });

  group('GeofenceEngine transitions', () {
    test('first fix seeds state without firing immediately', () {
      final engine = GeofenceEngine();
      final alarm = buildAlarm();
      final now = DateTime(2026, 12, 24, 9, 0);

      final events = engine.evaluate(
        latitude: alarm.latitude,
        longitude: alarm.longitude,
        alarms: [alarm],
        now: now,
      );

      expect(events, isEmpty);
      expect(engine.lastKnownInside(alarm.id), isTrue);
    });

    test('fires on enter when moving from outside to inside', () {
      final engine = GeofenceEngine();
      final alarm = buildAlarm(radiusMeters: 200);
      final now = DateTime(2026, 12, 24, 9, 0);

      // Seed outside (~1.1 km north)
      expect(
        engine.evaluate(
          latitude: alarm.latitude + 0.01,
          longitude: alarm.longitude,
          alarms: [alarm],
          now: now,
        ),
        isEmpty,
      );

      // Enter center
      final events = engine.evaluate(
        latitude: alarm.latitude,
        longitude: alarm.longitude,
        alarms: [alarm],
        now: now.add(const Duration(seconds: 30)),
      );

      expect(events, hasLength(1));
      expect(events.first.transition, TriggerMode.enter);
      expect(events.first.alarm.id, alarm.id);
    });

    test('applies hysteresis buffer before registering exit', () {
      final engine = GeofenceEngine(exitHysteresisMeters: 30);
      final alarm = buildAlarm(
        radiusMeters: 200,
        triggerMode: TriggerMode.exit,
      );
      final now = DateTime(2026, 12, 24, 9, 0);

      // Seed inside
      engine.evaluate(
        latitude: alarm.latitude,
        longitude: alarm.longitude,
        alarms: [alarm],
        now: now,
      );

      // Move to ~215m north (outside 200m, inside 230m hysteresis zone)
      final jitterEvents = engine.evaluate(
        latitude: alarm.latitude + 0.00193,
        longitude: alarm.longitude,
        alarms: [alarm],
        now: now.add(const Duration(seconds: 15)),
      );
      expect(jitterEvents, isEmpty);

      // Move to ~280m north (clearly exited)
      final exitEvents = engine.evaluate(
        latitude: alarm.latitude + 0.00255,
        longitude: alarm.longitude,
        alarms: [alarm],
        now: now.add(const Duration(seconds: 30)),
      );
      expect(exitEvents, hasLength(1));
      expect(exitEvents.first.transition, TriggerMode.exit);
    });

    test('respects schedule weekday and overnight time window', () {
      final schedule = const AlarmSchedule(
        activeDays: [1, 2, 3, 4, 5], // Mon-Fri
        hasTimeWindow: true,
        startMinutes: 22 * 60, // 10:00 PM
        endMinutes: 6 * 60, // 06:00 AM
      );
      // Wednesday 23:00 -> active
      expect(schedule.isActiveAt(DateTime(2026, 12, 23, 23, 0)), isTrue);
      // Wednesday 12:00 -> outside window
      expect(schedule.isActiveAt(DateTime(2026, 12, 23, 12, 0)), isFalse);
      // Sunday 23:00 -> inactive day
      expect(schedule.isActiveAt(DateTime(2026, 12, 27, 23, 0)), isFalse);
    });

    test('suppresses trigger while snoozed or inside cooldown', () {
      final engine = GeofenceEngine(
        retriggerCooldown: const Duration(minutes: 5),
      );
      final base = DateTime(2026, 12, 24, 9, 0);
      final snoozedAlarm = buildAlarm(
        snoozedUntil: base.add(const Duration(minutes: 10)),
      );

      // Seed outside
      engine.evaluate(
        latitude: snoozedAlarm.latitude + 0.01,
        longitude: snoozedAlarm.longitude,
        alarms: [snoozedAlarm],
        now: base,
      );

      // Move inside while snoozed -> suppressed
      expect(
        engine.evaluate(
          latitude: snoozedAlarm.latitude,
          longitude: snoozedAlarm.longitude,
          alarms: [snoozedAlarm],
          now: base.add(const Duration(minutes: 1)),
        ),
        isEmpty,
      );

      // Fresh engine test for cooldown
      final cooldownEngine = GeofenceEngine(
        retriggerCooldown: const Duration(minutes: 5),
      );
      final recentAlarm = buildAlarm(lastTriggeredAt: base);
      cooldownEngine.evaluate(
        latitude: recentAlarm.latitude + 0.01,
        longitude: recentAlarm.longitude,
        alarms: [recentAlarm],
        now: base.add(const Duration(minutes: 1)),
      );
      expect(
        cooldownEngine.evaluate(
          latitude: recentAlarm.latitude,
          longitude: recentAlarm.longitude,
          alarms: [recentAlarm],
          now: base.add(const Duration(minutes: 2)),
        ),
        isEmpty,
      );
    });
  });
}
