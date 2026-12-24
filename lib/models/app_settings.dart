import 'package:material_ui/material_ui.dart';

/// Persisted global application preferences.
class AppSettings {
  const AppSettings({
    this.monitoringEnabled = true,
    this.highAccuracy = true,
    this.defaultRadiusMeters = 300,
    this.snoozeMinutes = 5,
    this.themeMode = ThemeMode.system,
    this.useMetricUnits = true,
  });

  final bool monitoringEnabled;
  final bool highAccuracy;
  final double defaultRadiusMeters;
  final int snoozeMinutes;
  final ThemeMode themeMode;
  final bool useMetricUnits;

  AppSettings copyWith({
    bool? monitoringEnabled,
    bool? highAccuracy,
    double? defaultRadiusMeters,
    int? snoozeMinutes,
    ThemeMode? themeMode,
    bool? useMetricUnits,
  }) {
    return AppSettings(
      monitoringEnabled: monitoringEnabled ?? this.monitoringEnabled,
      highAccuracy: highAccuracy ?? this.highAccuracy,
      defaultRadiusMeters: defaultRadiusMeters ?? this.defaultRadiusMeters,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      themeMode: themeMode ?? this.themeMode,
      useMetricUnits: useMetricUnits ?? this.useMetricUnits,
    );
  }

  Map<String, dynamic> toJson() => {
    'monitoringEnabled': monitoringEnabled,
    'highAccuracy': highAccuracy,
    'defaultRadiusMeters': defaultRadiusMeters,
    'snoozeMinutes': snoozeMinutes,
    'themeMode': themeMode.name,
    'useMetricUnits': useMetricUnits,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final themeName = json['themeMode'] as String?;
    return AppSettings(
      monitoringEnabled: json['monitoringEnabled'] as bool? ?? true,
      highAccuracy: json['highAccuracy'] as bool? ?? true,
      defaultRadiusMeters: (json['defaultRadiusMeters'] as num? ?? 300)
          .toDouble(),
      snoozeMinutes: json['snoozeMinutes'] as int? ?? 5,
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => ThemeMode.system,
      ),
      useMetricUnits: json['useMetricUnits'] as bool? ?? true,
    );
  }
}
