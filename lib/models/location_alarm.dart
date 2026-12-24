import 'package:material_ui/material_ui.dart';

/// Determines whether an alarm triggers when entering, exiting, or either.
enum TriggerMode {
  enter,
  exit,
  both;

  String get label => switch (this) {
    TriggerMode.enter => 'On Arrival',
    TriggerMode.exit => 'On Departure',
    TriggerMode.both => 'Arrive & Leave',
  };

  String get shortLabel => switch (this) {
    TriggerMode.enter => 'Enter',
    TriggerMode.exit => 'Exit',
    TriggerMode.both => 'Both',
  };

  IconData get icon => switch (this) {
    TriggerMode.enter => Icons.login_rounded,
    TriggerMode.exit => Icons.logout_rounded,
    TriggerMode.both => Icons.swap_horiz_rounded,
  };
}

/// Built-in alarm alert sound styles.
enum AlarmSound {
  urgentBell,
  radarPulse,
  gentleChime,
  silent;

  String get label => switch (this) {
    AlarmSound.urgentBell => 'Urgent Bell',
    AlarmSound.radarPulse => 'Radar Pulse',
    AlarmSound.gentleChime => 'Gentle Chime',
    AlarmSound.silent => 'Silent (Vibrate only)',
  };

  IconData get icon => switch (this) {
    AlarmSound.urgentBell => Icons.notifications_active_rounded,
    AlarmSound.radarPulse => Icons.radar_rounded,
    AlarmSound.gentleChime => Icons.music_note_rounded,
    AlarmSound.silent => Icons.notifications_off_outlined,
  };
}

/// Optional active schedule for a location alarm.
class AlarmSchedule {
  const AlarmSchedule({
    this.isRepeating = true,
    this.activeDays = const [1, 2, 3, 4, 5, 6, 7],
    this.hasTimeWindow = false,
    this.startMinutes = 8 * 60,
    this.endMinutes = 20 * 60,
  });

  /// When false, the alarm disables itself after firing once.
  final bool isRepeating;

  /// Active ISO weekdays (`1` = Monday ... `7` = Sunday).
  final List<int> activeDays;

  /// Optional daily time window during which geofence triggers fire.
  final bool hasTimeWindow;

  /// Window start in minutes from midnight (0..1439).
  final int startMinutes;

  /// Window end in minutes from midnight (0..1439). Supports overnight windows.
  final int endMinutes;

  bool get isEveryDay => activeDays.toSet().length == 7;

  bool isActiveAt(DateTime time) {
    if (activeDays.isNotEmpty && !activeDays.contains(time.weekday)) {
      return false;
    }
    if (!hasTimeWindow) return true;
    final current = time.hour * 60 + time.minute;
    if (startMinutes <= endMinutes) {
      return current >= startMinutes && current <= endMinutes;
    }
    // Overnight window, e.g., 22:00 -> 06:00.
    return current >= startMinutes || current <= endMinutes;
  }

  String get summary {
    final dayText = switch (isRepeating) {
      false => 'One-time',
      true when isEveryDay => 'Every day',
      true when _sameDaySet(activeDays, const [1, 2, 3, 4, 5]) => 'Weekdays',
      true when _sameDaySet(activeDays, const [6, 7]) => 'Weekends',
      true => activeDays.map(_shortWeekday).join(', '),
    };
    if (!hasTimeWindow) return dayText;
    return '$dayText · ${formatMinutes(startMinutes)}–${formatMinutes(endMinutes)}';
  }

  static String formatMinutes(int minutes) {
    final safe = minutes.clamp(0, 1439);
    final h = safe ~/ 60;
    final m = safe % 60;
    final period = h >= 12 ? 'PM' : 'AM';
    final displayHour = h % 12 == 0 ? 12 : h % 12;
    return '$displayHour:${m.toString().padLeft(2, '0')} $period';
  }

  static String _shortWeekday(int day) => switch (day) {
    1 => 'Mon',
    2 => 'Tue',
    3 => 'Wed',
    4 => 'Thu',
    5 => 'Fri',
    6 => 'Sat',
    7 => 'Sun',
    _ => '',
  };

  static bool _sameDaySet(List<int> a, List<int> b) {
    final sa = a.toSet();
    final sb = b.toSet();
    return sa.length == sb.length && sa.containsAll(sb);
  }

  AlarmSchedule copyWith({
    bool? isRepeating,
    List<int>? activeDays,
    bool? hasTimeWindow,
    int? startMinutes,
    int? endMinutes,
  }) {
    return AlarmSchedule(
      isRepeating: isRepeating ?? this.isRepeating,
      activeDays: activeDays ?? this.activeDays,
      hasTimeWindow: hasTimeWindow ?? this.hasTimeWindow,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
    'isRepeating': isRepeating,
    'activeDays': activeDays,
    'hasTimeWindow': hasTimeWindow,
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
  };

  factory AlarmSchedule.fromJson(Map<String, dynamic> json) {
    final daysRaw = json['activeDays'];
    final days = daysRaw is List
        ? daysRaw.whereType<int>().toList()
        : const [1, 2, 3, 4, 5, 6, 7];
    return AlarmSchedule(
      isRepeating: json['isRepeating'] as bool? ?? true,
      activeDays: days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : days,
      hasTimeWindow: json['hasTimeWindow'] as bool? ?? false,
      startMinutes: json['startMinutes'] as int? ?? 8 * 60,
      endMinutes: json['endMinutes'] as int? ?? 20 * 60,
    );
  }
}

/// Core location-based alarm entity persisted locally.
class LocationAlarm {
  const LocationAlarm({
    required this.id,
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    this.address = '',
    this.note = '',
    this.triggerMode = TriggerMode.enter,
    this.isEnabled = true,
    this.sound = AlarmSound.urgentBell,
    this.vibrate = true,
    this.schedule = const AlarmSchedule(),
    this.lastTriggeredAt,
    this.snoozedUntil,
    required this.createdAt,
  });

  final String id;
  final String label;
  final String address;
  final String note;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final TriggerMode triggerMode;
  final bool isEnabled;
  final AlarmSound sound;
  final bool vibrate;
  final AlarmSchedule schedule;
  final DateTime? lastTriggeredAt;
  final DateTime? snoozedUntil;
  final DateTime createdAt;

  bool isSnoozedAt(DateTime now) =>
      snoozedUntil != null && snoozedUntil!.isAfter(now);

  String get formattedRadius => radiusMeters >= 1000
      ? '${(radiusMeters / 1000).toStringAsFixed(radiusMeters % 1000 == 0 ? 0 : 1)} km'
      : '${radiusMeters.round()} m';

  LocationAlarm copyWith({
    String? id,
    String? label,
    String? address,
    String? note,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    TriggerMode? triggerMode,
    bool? isEnabled,
    AlarmSound? sound,
    bool? vibrate,
    AlarmSchedule? schedule,
    DateTime? lastTriggeredAt,
    bool clearLastTriggered = false,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
    DateTime? createdAt,
  }) {
    return LocationAlarm(
      id: id ?? this.id,
      label: label ?? this.label,
      address: address ?? this.address,
      note: note ?? this.note,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      triggerMode: triggerMode ?? this.triggerMode,
      isEnabled: isEnabled ?? this.isEnabled,
      sound: sound ?? this.sound,
      vibrate: vibrate ?? this.vibrate,
      schedule: schedule ?? this.schedule,
      lastTriggeredAt: clearLastTriggered
          ? null
          : (lastTriggeredAt ?? this.lastTriggeredAt),
      snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'address': address,
    'note': note,
    'latitude': latitude,
    'longitude': longitude,
    'radiusMeters': radiusMeters,
    'triggerMode': triggerMode.name,
    'isEnabled': isEnabled,
    'sound': sound.name,
    'vibrate': vibrate,
    'schedule': schedule.toJson(),
    'lastTriggeredAt': lastTriggeredAt?.toIso8601String(),
    'snoozedUntil': snoozedUntil?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory LocationAlarm.fromJson(Map<String, dynamic> json) {
    final triggerName = json['triggerMode'] as String?;
    final soundName = json['sound'] as String?;
    return LocationAlarm(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Location Alarm',
      address: json['address'] as String? ?? '',
      note: json['note'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      radiusMeters: (json['radiusMeters'] as num? ?? 250).toDouble(),
      triggerMode: TriggerMode.values.firstWhere(
        (m) => m.name == triggerName,
        orElse: () => TriggerMode.enter,
      ),
      isEnabled: json['isEnabled'] as bool? ?? true,
      sound: AlarmSound.values.firstWhere(
        (s) => s.name == soundName,
        orElse: () => AlarmSound.urgentBell,
      ),
      vibrate: json['vibrate'] as bool? ?? true,
      schedule: json['schedule'] is Map<String, dynamic>
          ? AlarmSchedule.fromJson(json['schedule'] as Map<String, dynamic>)
          : const AlarmSchedule(),
      lastTriggeredAt: json['lastTriggeredAt'] is String
          ? DateTime.tryParse(json['lastTriggeredAt'] as String)
          : null,
      snoozedUntil: json['snoozedUntil'] is String
          ? DateTime.tryParse(json['snoozedUntil'] as String)
          : null,
      createdAt: json['createdAt'] is String
          ? (DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Recorded history entry whenever an alarm fires.
class AlarmTriggerEvent {
  const AlarmTriggerEvent({
    required this.alarmId,
    required this.alarmLabel,
    required this.transition,
    required this.distanceMeters,
    required this.triggeredAt,
    this.isSimulated = false,
  });

  final String alarmId;
  final String alarmLabel;
  final TriggerMode transition;
  final double distanceMeters;
  final DateTime triggeredAt;
  final bool isSimulated;

  Map<String, dynamic> toJson() => {
    'alarmId': alarmId,
    'alarmLabel': alarmLabel,
    'transition': transition.name,
    'distanceMeters': distanceMeters,
    'triggeredAt': triggeredAt.toIso8601String(),
    'isSimulated': isSimulated,
  };

  factory AlarmTriggerEvent.fromJson(Map<String, dynamic> json) {
    final name = json['transition'] as String?;
    return AlarmTriggerEvent(
      alarmId: json['alarmId'] as String? ?? '',
      alarmLabel: json['alarmLabel'] as String? ?? 'Alarm',
      transition: TriggerMode.values.firstWhere(
        (m) => m.name == name,
        orElse: () => TriggerMode.enter,
      ),
      distanceMeters: (json['distanceMeters'] as num? ?? 0).toDouble(),
      triggeredAt: json['triggeredAt'] is String
          ? (DateTime.tryParse(json['triggeredAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      isSimulated: json['isSimulated'] as bool? ?? false,
    );
  }
}
