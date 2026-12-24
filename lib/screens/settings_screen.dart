import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/alarm_controller.dart';
import '../services/geofence_engine.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

/// Preferences, permission diagnostics, alarm trigger history, and launch info.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();
    final settings = controller.settings;
    final theme = Theme.of(context);
    final history = controller.history;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _SectionLabel('Monitoring & Permissions'),
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Background GPS monitoring'),
                  subtitle: const Text('Watch active geofences automatically'),
                  value: settings.monitoringEnabled,
                  onChanged: (v) => controller.updateSettings(
                    settings.copyWith(monitoringEnabled: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('High-accuracy GPS'),
                  subtitle: const Text(
                    'Better precision for small radii (uses more battery)',
                  ),
                  value: settings.highAccuracy,
                  onChanged: (v) => controller.updateSettings(
                    settings.copyWith(highAccuracy: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Location permission'),
                  subtitle: Text(controller.locationStatus.label),
                  trailing: FilledButton.tonal(
                    onPressed:
                        controller.locationStatus ==
                            LocationAccessStatus.deniedForever
                        ? controller.openAppSettings
                        : (controller.locationStatus ==
                                  LocationAccessStatus.serviceDisabled
                              ? controller.openLocationSettings
                              : controller.requestLocationPermission),
                    child: Text(
                      controller.locationStatus.canTrack ? 'Update' : 'Enable',
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Alarm notifications'),
                  subtitle: Text(
                    controller.notificationsGranted
                        ? 'Allowed'
                        : 'Tap to request notification permission',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: controller.requestNotificationPermission,
                    child: const Text('Request'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Defaults & Appearance'),
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Default geofence radius'),
                  subtitle: Slider(
                    value: settings.defaultRadiusMeters.clamp(50, 2000),
                    min: 50,
                    max: 2000,
                    divisions: 39,
                    activeColor: AppTheme.coralAccent,
                    onChanged: (v) => controller.updateSettings(
                      settings.copyWith(
                        defaultRadiusMeters: (v / 50).round() * 50,
                      ),
                    ),
                  ),
                  trailing: Text(
                    '${settings.defaultRadiusMeters.round()} m',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Default snooze duration'),
                  trailing: DropdownButton<int>(
                    value: settings.snoozeMinutes,
                    underline: const SizedBox.shrink(),
                    items: const [3, 5, 10, 15, 30]
                        .map(
                          (m) =>
                              DropdownMenuItem(value: m, child: Text('$m min')),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        controller.updateSettings(
                          settings.copyWith(snoozeMinutes: v),
                        );
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Use metric units'),
                  subtitle: const Text('Meters and kilometers (off for ft/mi)'),
                  value: settings.useMetricUnits,
                  onChanged: (v) => controller.updateSettings(
                    settings.copyWith(useMetricUnits: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Theme'),
                  trailing: DropdownButton<ThemeMode>(
                    value: settings.themeMode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                    onChanged: (m) {
                      if (m != null) {
                        controller.updateSettings(
                          settings.copyWith(themeMode: m),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _SectionLabel('Recent Trigger History')),
              if (history.isNotEmpty)
                TextButton(
                  onPressed: controller.clearHistory,
                  child: const Text('Clear'),
                ),
            ],
          ),
          Card(
            child: history.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Triggered alarms will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : Column(
                    children: history.take(15).map((event) {
                      final dist = GeofenceEngine.formatDistance(
                        event.distanceMeters,
                        metric: settings.useMetricUnits,
                      );
                      final when = DateFormat('MMM d · h:mm a')
                          .format(event.triggeredAt);
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          event.transition.icon,
                          color: event.isSimulated
                              ? AppTheme.amberSnooze
                              : AppTheme.coralAccent,
                        ),
                        title: Text(
                          event.isSimulated
                              ? '${event.alarmLabel} (Test)'
                              : event.alarmLabel,
                        ),
                        subtitle: Text(
                          '${event.transition.shortLabel} · $dist · $when',
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('About'),
          Card(
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 40,
                  height: 40,
                ),
              ),
              title: const Text(
                'Location Alarm v1.0.0',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Powered by OpenStreetMap · All alarms stay stored privately on your device.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          letterSpacing: 1.0,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
