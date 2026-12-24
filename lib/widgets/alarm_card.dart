import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/location_alarm.dart';
import '../theme/app_theme.dart';

/// Polished card representing a single [LocationAlarm].
class AlarmCard extends StatelessWidget {
  const AlarmCard({
    super.key,
    required this.alarm,
    required this.distanceLabel,
    required this.useMetricUnits,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
    required this.onTestTrigger,
  });

  final LocationAlarm alarm;
  final String? distanceLabel;
  final bool useMetricUnits;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onTestTrigger;

  String get _radiusLabel {
    if (useMetricUnits) return alarm.formattedRadius;
    final feet = alarm.radiusMeters * 3.28084;
    if (feet < 1000) return '${feet.round()} ft';
    return '${(alarm.radiusMeters / 1609.344).toStringAsFixed(1)} mi';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final isSnoozed = alarm.isSnoozedAt(now);
    final activeColor = alarm.isEnabled
        ? (isSnoozed ? AppTheme.amberSnooze : AppTheme.coralAccent)
        : theme.colorScheme.outline;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: activeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      alarm.triggerMode.icon,
                      color: activeColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alarm.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: alarm.isEnabled
                                ? null
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          alarm.address.isNotEmpty
                              ? alarm.address
                              : '${alarm.latitude.toStringAsFixed(4)}, ${alarm.longitude.toStringAsFixed(4)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: alarm.isEnabled,
                    onChanged: onToggle,
                    activeTrackColor: AppTheme.coralAccent,
                  ),
                ],
              ),
              if (alarm.note.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  alarm.note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MetaPill(
                    icon: Icons.radar_rounded,
                    label: '$_radiusLabel · ${alarm.triggerMode.shortLabel}',
                  ),
                  _MetaPill(
                    icon: Icons.calendar_today_rounded,
                    label: alarm.schedule.summary,
                  ),
                  if (distanceLabel != null)
                    _MetaPill(
                      icon: Icons.near_me_rounded,
                      label: '$distanceLabel away',
                      highlight: true,
                    ),
                  if (isSnoozed)
                    _MetaPill(
                      icon: Icons.snooze_rounded,
                      label:
                          'Snoozed until ${DateFormat.jm().format(alarm.snoozedUntil!)}',
                      accentColor: AppTheme.amberSnooze,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    alarm.sound.icon,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    alarm.sound.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (alarm.vibrate) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.vibration_rounded,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onTestTrigger,
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Test'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete alarm',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: theme.colorScheme.error,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    this.highlight = false,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final bool highlight;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        accentColor ??
        (highlight
            ? AppTheme.emeraldActive
            : theme.colorScheme.onSurfaceVariant);
    final bg = accentColor != null
        ? accentColor!.withValues(alpha: 0.14)
        : highlight
        ? AppTheme.emeraldActive.withValues(alpha: 0.12)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accentColor != null || highlight ? color : null,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
