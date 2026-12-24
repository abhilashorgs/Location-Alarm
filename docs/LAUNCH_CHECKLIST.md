# Launch Readiness Checklist

Use this checklist to move **Location Alarm** from this launch-ready repository to public release on Google Play, Apple App Store, and Web.

## Already Completed in This Repo
- [x] Flutter cross-platform project (`android`, `ios`, `web`) with Material 3 light & dark themes
- [x] OpenStreetMap map picker, overview map, and Nominatim place search (zero API keys needed)
- [x] Pure-Dart Haversine geofence engine with exit hysteresis, cooldown, schedules, snooze, and one-time auto-disable
- [x] Local persistence (`SharedPreferences`) for alarms, favorite places, trigger history, and settings
- [x] Local notifications with Snooze & Dismiss actions (`flutter_local_notifications`)
- [x] Android foreground service & background location permissions + receivers configured
- [x] iOS location usage descriptions & background modes configured
- [x] Generated launcher icons for Android (`mipmap-*`), iOS (`AppIcon.appiconset` RGB), Web (`icons/` + `favicon.png`), and `assets/icon/app_icon.png`
- [x] Unit & widget test suite (`flutter test`)
- [x] GitHub Actions CI workflow (`.github/workflows/ci.yml`)
- [x] Privacy policy draft, store listing metadata, and release signing template

## Remaining Steps Before Store Submission
- [ ] **Android release keystore:** Generate an upload keystore, copy `android/key.properties.example` → `android/key.properties`, and store secrets safely (never commit).
- [ ] **Build signed Android App Bundle:** Run `flutter build appbundle --release`.
- [ ] **Host Privacy Policy URL:** Publish `docs/PRIVACY_POLICY.md` (e.g., via GitHub Pages) and paste the HTTPS link into Google Play Console and App Store Connect.
- [ ] **Real-device field test:** Test background geofencing, battery optimization exemptions (Android OEM settings), lock-screen alerts, and Snooze/Dismiss on physical Android and iOS devices.
- [ ] **Play Store Data Safety & Background Location video:** Record a short walkthrough video demonstrating alarm creation + triggering for Google Play's background location review.
- [ ] **iOS signing & archive:** Open `ios/Runner.xcworkspace` in Xcode on macOS, assign your Apple Developer Team, verify Capabilities (Background Modes: Location updates & Audio), and archive for TestFlight / App Store.
- [ ] **Capture store screenshots** (see `docs/STORE_LISTING.md`) and submit `1.0.0+1`.
- [ ] **Optional web hosting:** Deploy `build/web` to GitHub Pages, Firebase Hosting, Netlify, or Vercel (HTTPS is required for browser geolocation).
