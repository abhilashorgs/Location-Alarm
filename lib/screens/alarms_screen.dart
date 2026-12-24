import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/location_alarm.dart';
import '../services/alarm_controller.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../widgets/alarm_card.dart';
import 'alarm_editor_screen.dart';

/// Home screen displaying active summary banner, permission prompts, and the
/// user's configured location alarms.
class AlarmsScreen extends StatelessWidget {
  const AlarmsScreen({super.key});

  void _openEditor(BuildContext context, {LocationAlarm? alarm}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlarmEditorScreen(existingAlarm: alarm),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AlarmController controller,
    LocationAlarm alarm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete alarm?'),
        content: Text('Remove "${alarm.label}" from your location alarms?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteAlarm(alarm.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();
    final theme = Theme.of(context);
    final alarms = controller.alarms;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 34,
                height: 34,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Location Alarm',
                style: TextStyle(fontWeight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh GPS location',
            onPressed: controller.refreshLocation,
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          _StatusHeroCard(controller: controller),
          if (!controller.locationStatus.canTrack) ...[
            const SizedBox(height: 12),
            _PermissionBanner(controller: controller),
          ],
          if (controller.statusError != null) ...[
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        controller.statusError!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                'Your alarms',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              if (alarms.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.coralAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${alarms.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.coralAccent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (alarms.isEmpty)
            _EmptyState(onCreate: () => _openEditor(context))
          else
            ...alarms.map(
              (alarm) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AlarmCard(
                  alarm: alarm,
                  distanceLabel: controller.formattedDistanceTo(alarm),
                  useMetricUnits: controller.settings.useMetricUnits,
                  onToggle: (val) => controller.toggleAlarm(alarm.id, val),
                  onTap: () => _openEditor(context, alarm: alarm),
                  onDelete: () => _confirmDelete(context, controller, alarm),
                  onTestTrigger: () => controller.simulateTrigger(alarm),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'alarms_new_alarm_fab',
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text(
          'New Alarm',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _StatusHeroCard extends StatelessWidget {
  const _StatusHeroCard({required this.controller});

  final AlarmController controller;

  @override
  Widget build(BuildContext context) {
    final activeCount = controller.activeAlarmCount;
    final monitoring = controller.isMonitoring;
    final statusColor = monitoring
        ? AppTheme.emeraldActive
        : (activeCount > 0 ? AppTheme.amberSnooze : Colors.white60);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.deepIndigo, AppTheme.royalIndigo],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepIndigo.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      monitoring
                          ? 'GPS Monitoring Active'
                          : (controller.settings.monitoringEnabled
                                ? 'Standing By'
                                : 'Monitoring Paused'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  activeCount == 0
                      ? 'No active alarms'
                      : '$activeCount ${activeCount == 1 ? 'alarm' : 'alarms'} armed',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Location permission: ${controller.locationStatus.label}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              monitoring ? Icons.radar_rounded : Icons.location_off_outlined,
              color: monitoring ? AppTheme.coralAccent : Colors.white70,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.controller});

  final AlarmController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocked =
        controller.locationStatus == LocationAccessStatus.deniedForever;

    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              Icons.location_searching_rounded,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                blocked
                    ? 'Location permission is blocked. Enable it in Settings to trigger alarms automatically.'
                    : 'Allow location access so alarms fire when you reach or leave your saved areas.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: blocked
                  ? controller.openAppSettings
                  : controller.requestLocationPermission,
              child: Text(blocked ? 'Settings' : 'Allow'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppTheme.coralAccent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_location_alt_outlined,
                color: AppTheme.coralAccent,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Never miss your stop',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Drop a pin on OpenStreetMap, choose a radius, and get alerted when you arrive or leave.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create your first alarm'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.coralAccent,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
