# Location Alarm

A cross-platform **Flutter** location-based alarm app (**Android**, **iOS**, **Web**) powered by **OpenStreetMap** — no API keys required.

<p align="center">
  <img src="assets/icon/app_icon.png" alt="Location Alarm Icon" width="128" />
</p>

## Features

- **Core Location Alarms:** Create, edit, toggle, snooze, and delete geofence alarms with custom radii (`50 m`–`5 km`) and **On Arrival**, **On Departure**, or **Arrive & Leave** triggers.
- **Interactive OpenStreetMap:** Drop or move pins on the map, inspect every alarm geofence on the live overview map, and long-press to add alarms instantly.
- **Place Search & Favorites:** Search addresses, stations, and landmarks via OpenStreetMap Nominatim (with reverse geocoding) and save favorite places for one-tap alarm creation.
- **Smart Schedules:** Repeating alarms with day-of-week filters and optional active time windows (including overnight windows), or one-time alarms that auto-disable after triggering.
- **Background Monitoring & Local Alerts:** Android foreground-service GPS tracking, iOS background location modes, high-priority local notifications with **Snooze** and **Dismiss** actions, vibration, and a full-screen animated ringing view.
- **Built-in Test Preview:** Tap **Test** on any alarm card to preview the ringing, snooze, and dismiss flow without traveling.
- **Privacy First:** Zero accounts, ads, or analytics. All alarms, places, preferences, and trigger history stay stored locally on your device.

## Project Structure

```text
lib/
  main.dart                       # App entry point & provider setup
  theme/app_theme.dart            # Material 3 light/dark themes
  models/                         # LocationAlarm, SavedPlace, AppSettings
  services/
    geofence_engine.dart          # Pure-Dart Haversine distance, hysteresis & schedules
    storage_service.dart          # SharedPreferences JSON persistence
    place_search_service.dart     # OpenStreetMap Nominatim search & reverse geocoding
    location_service.dart         # Geolocator permissions & background position stream
    notification_service.dart     # Local notifications with Snooze/Dismiss actions
    alarm_controller.dart         # Central state controller
  screens/                        # Alarms, Map, Editor, Places, Ringing, Settings
  widgets/                        # AlarmCard, MapPinPicker
test/                             # Unit & widget tests
docs/                             # Privacy policy, store listing & launch checklist
.github/workflows/ci.yml          # CI: format, analyze, test, Android & Web builds
```

## Getting Started

```bash
# Install dependencies
flutter pub get

# Static analysis & tests
flutter analyze
flutter test

# Run on a connected device or browser
flutter run
flutter run -d chrome
```

## Building for Launch

```bash
# Android APK (debug / testing)
flutter build apk --debug

# Android release App Bundle (configure android/key.properties first)
cp android/key.properties.example android/key.properties
flutter build appbundle --release

# Web release bundle
flutter build web --release
```

See the launch docs before store submission:
- [Launch Checklist](docs/LAUNCH_CHECKLIST.md)
- [Store Listing Metadata](docs/STORE_LISTING.md)
- [Privacy Policy](docs/PRIVACY_POLICY.md)

## Attribution

Map tiles and search are powered by [OpenStreetMap](https://www.openstreetmap.org/) contributors and Nominatim.