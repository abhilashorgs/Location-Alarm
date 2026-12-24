import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/location_alarm.dart';

/// Handles local alarm notifications with Snooze and Dismiss actions on
/// Android and iOS. Safely degrades to a no-op on Web where the in-app ringing
/// modal handles user alerts.
class NotificationService {
  NotificationService();

  static const String snoozeActionId = 'snooze_alarm';
  static const String dismissActionId = 'dismiss_alarm';

  static const String _alarmChannelId = 'location_alarm_alerts_v1';
  static const String _alarmChannelName = 'Location Alarms';
  static const String _alarmChannelDescription =
      'High-priority alerts when you enter or leave an alarm area.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize({
    required void Function(String alarmId, String? actionId) onResponse,
  }) async {
    if (_initialized || kIsWeb) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          onResponse(payload, response.actionId);
        }
      },
    );

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();

    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  Future<void> showAlarmNotification({
    required LocationAlarm alarm,
    required TriggerMode transition,
    required String distanceLabel,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) return;

    final actionText = transition == TriggerMode.enter
        ? 'Arrived near'
        : 'Left';
    final title = alarm.label;
    final body = alarm.note.isNotEmpty
        ? '$actionText ${alarm.address.isNotEmpty ? alarm.address : 'alarm zone'} ($distanceLabel) · ${alarm.note}'
        : '$actionText ${alarm.address.isNotEmpty ? alarm.address : 'alarm zone'} ($distanceLabel)';

    final androidDetails = AndroidNotificationDetails(
      _alarmChannelId,
      _alarmChannelName,
      channelDescription: _alarmChannelDescription,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      enableVibration: alarm.vibrate,
      playSound: alarm.sound != AlarmSound.silent,
      ongoing: true,
      autoCancel: false,
      actions: const [
        AndroidNotificationAction(
          snoozeActionId,
          'Snooze',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          dismissActionId,
          'Dismiss',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: alarm.sound != AlarmSound.silent,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    await _plugin.show(
      id: alarm.id.hashCode & 0x7FFFFFFF,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      payload: alarm.id,
    );
  }

  Future<void> cancelAlarmNotification(String alarmId) async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancel(id: alarmId.hashCode & 0x7FFFFFFF);
  }
}
