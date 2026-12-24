import 'package:flutter_test/flutter_test.dart';
import 'package:location_alarm/main.dart';
import 'package:location_alarm/models/location_alarm.dart';
import 'package:location_alarm/services/alarm_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('renders empty state and switches navigation tabs', (
    tester,
  ) async {
    final controller = AlarmController(autoStartPlatformServices: false);
    await controller.initialize();

    await tester.pumpWidget(LocationAlarmApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Location Alarm'), findsOneWidget);
    expect(find.text('Never miss your stop'), findsOneWidget);
    expect(find.text('No active alarms'), findsOneWidget);

    await tester.tap(find.text('Places'));
    await tester.pumpAndSettle();
    expect(find.text('No favorite places yet'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Background GPS monitoring'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Location Alarm v1.0.0'), 300);
    expect(find.text('Location Alarm v1.0.0'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('displays alarm card and handles test trigger, snooze, dismiss', (
    tester,
  ) async {
    final controller = AlarmController(autoStartPlatformServices: false);
    await controller.initialize();
    await controller.addAlarm(
      label: 'Central Station',
      address: 'Majestic, Bengaluru',
      latitude: 12.9781,
      longitude: 77.5715,
      radiusMeters: 350,
      triggerMode: TriggerMode.enter,
    );

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(LocationAlarmApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Central Station'), findsOneWidget);
    expect(find.text('1 alarm armed'), findsOneWidget);

    // Trigger test preview ringing screen
    await tester.tap(find.text('Test'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('TEST PREVIEW'), findsOneWidget);
    expect(find.text('Dismiss Alarm'), findsOneWidget);
    expect(find.text('Snooze 5 min'), findsOneWidget);

    // Dismiss alarm
    await tester.tap(find.text('Dismiss Alarm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('TEST PREVIEW'), findsNothing);
    expect(controller.history, hasLength(1));

    controller.dispose();
  });
}
