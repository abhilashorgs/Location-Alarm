import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:location_alarm/models/app_settings.dart';
import 'package:location_alarm/models/location_alarm.dart';
import 'package:location_alarm/models/saved_place.dart';
import 'package:location_alarm/services/place_search_service.dart';
import 'package:location_alarm/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StorageService', () {
    test('round-trips alarms, places, history, and settings', () async {
      final storage = StorageService();
      final alarm = LocationAlarm(
        id: 'alarm-1',
        label: 'Central Station',
        address: 'Majestic, Bengaluru',
        note: 'Get off here',
        latitude: 12.9781,
        longitude: 77.5715,
        radiusMeters: 400,
        triggerMode: TriggerMode.both,
        sound: AlarmSound.radarPulse,
        schedule: const AlarmSchedule(
          isRepeating: false,
          activeDays: [1, 3, 5],
          hasTimeWindow: true,
          startMinutes: 480,
          endMinutes: 1080,
        ),
        createdAt: DateTime(2026, 12, 24, 8, 30),
      );
      final place = SavedPlace(
        id: 'place-1',
        name: 'Office',
        address: 'MG Road, Bengaluru',
        latitude: 12.9756,
        longitude: 77.6066,
        createdAt: DateTime(2026, 12, 24, 8, 30),
      );
      final event = AlarmTriggerEvent(
        alarmId: 'alarm-1',
        alarmLabel: 'Central Station',
        transition: TriggerMode.enter,
        distanceMeters: 120,
        triggeredAt: DateTime(2026, 12, 24, 9, 15),
        isSimulated: true,
      );
      const settings = AppSettings(
        monitoringEnabled: false,
        highAccuracy: false,
        defaultRadiusMeters: 500,
        snoozeMinutes: 10,
        themeMode: ThemeMode.dark,
        useMetricUnits: false,
      );

      await storage.saveAlarms([alarm]);
      await storage.savePlaces([place]);
      await storage.saveHistory([event]);
      await storage.saveSettings(settings);

      final loadedAlarms = await storage.loadAlarms();
      final loadedPlaces = await storage.loadPlaces();
      final loadedHistory = await storage.loadHistory();
      final loadedSettings = await storage.loadSettings();

      expect(loadedAlarms, hasLength(1));
      expect(loadedAlarms.first.label, 'Central Station');
      expect(loadedAlarms.first.triggerMode, TriggerMode.both);
      expect(loadedAlarms.first.schedule.isRepeating, isFalse);
      expect(loadedAlarms.first.schedule.activeDays, [1, 3, 5]);

      expect(loadedPlaces, hasLength(1));
      expect(loadedPlaces.first.name, 'Office');

      expect(loadedHistory, hasLength(1));
      expect(loadedHistory.first.isSimulated, isTrue);

      expect(loadedSettings.monitoringEnabled, isFalse);
      expect(loadedSettings.snoozeMinutes, 10);
      expect(loadedSettings.themeMode, ThemeMode.dark);
      expect(loadedSettings.useMetricUnits, isFalse);
    });
  });

  group('PlaceSearchService', () {
    test('parses Nominatim search suggestions', () async {
      final client = MockClient((request) async {
        expect(request.url.host, 'nominatim.openstreetmap.org');
        expect(request.url.path, '/search');
        expect(request.url.queryParameters['q'], 'Bengaluru');
        return http.Response(
          jsonEncode([
            {
              'name': 'Bengaluru',
              'display_name': 'Bengaluru, Karnataka, India',
              'lat': '12.9715987',
              'lon': '77.5945627',
              'category': 'place',
            },
          ]),
          200,
        );
      });

      final service = PlaceSearchService(client: client);
      final results = await service.search('Bengaluru');

      expect(results, hasLength(1));
      expect(results.first.name, 'Bengaluru');
      expect(results.first.latitude, closeTo(12.9716, 0.001));
      expect(results.first.longitude, closeTo(77.5946, 0.001));
    });

    test('reverse geocode returns display_name', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/reverse');
        return http.Response(
          jsonEncode({'display_name': 'Cubbon Park, Bengaluru, India'}),
          200,
        );
      });

      final service = PlaceSearchService(client: client);
      final label = await service.reverseGeocode(
        latitude: 12.9763,
        longitude: 77.5929,
      );

      expect(label, 'Cubbon Park, Bengaluru, India');
    });

    test('ignores queries shorter than 2 characters', () async {
      final service = PlaceSearchService(
        client: MockClient(
          (_) async => throw StateError('Should not call HTTP'),
        ),
      );
      expect(await service.search('a'), isEmpty);
    });
  });
}
