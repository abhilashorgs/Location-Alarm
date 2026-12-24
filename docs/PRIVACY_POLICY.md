# Privacy Policy — Location Alarm

**Effective Date:** December 24, 2026  
**Developer:** abhilashorgs  
**Application ID:** `com.abhilashorgs.location_alarm`

## Overview

Location Alarm is a privacy-first utility that triggers alarms when your device enters or leaves areas you choose. We do **not** run user accounts, tracking SDKs, advertising networks, or remote databases for your alarm data.

## Data We Access and Why

### 1. Location Data (Foreground & Background)
- **Purpose:** Used strictly on your device to calculate distance to your configured geofences and fire alarms when you arrive at or depart from a chosen location—even when the app is closed or your screen is locked.
- **Storage:** Your saved alarm coordinates, favorite places, preferences, and recent trigger history are stored **locally on your device** via `SharedPreferences`. They are never uploaded to our servers.
- **Third-Party Map & Search Requests:**
  - Map tiles are loaded from **OpenStreetMap** (`tile.openstreetmap.org`).
  - Optional place searches and reverse-geocoding requests you trigger are sent to **OpenStreetMap Nominatim** (`nominatim.openstreetmap.org`) containing the search text or tapped map pin coordinates.
  - Both services operate under the [OpenStreetMap Foundation Privacy Policy](https://wiki.osmfoundation.org/wiki/Privacy_Policy).

### 2. Notifications & Vibration
- **Purpose:** Used to deliver high-priority local alarm notifications with Snooze and Dismiss actions.

### 3. Data Retention & Deletion
- All alarms, saved places, settings, and history stay on your device until you delete them in the app, clear app storage, or uninstall the app.

## Children's Privacy

Location Alarm does not knowingly collect personal information from children.

## Contact

For questions about this policy, open an issue at [github.com/abhilashorgs/Location-Alarm](https://github.com/abhilashorgs/Location-Alarm/issues).
