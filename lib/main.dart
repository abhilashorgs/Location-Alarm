import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'services/alarm_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LocationAlarmApp());
}

/// Root widget for Location Alarm.
class LocationAlarmApp extends StatelessWidget {
  const LocationAlarmApp({super.key, this.controller});

  /// Optional injected controller (used by widget tests).
  final AlarmController? controller;

  @override
  Widget build(BuildContext context) {
    final child = Consumer<AlarmController>(
      builder: (context, ctrl, _) => MaterialApp(
        title: 'Location Alarm',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ctrl.settings.themeMode,
        home: const HomeShell(),
      ),
    );

    if (controller != null) {
      return ChangeNotifierProvider<AlarmController>.value(
        value: controller!,
        child: child,
      );
    }

    return ChangeNotifierProvider<AlarmController>(
      create: (_) => AlarmController()..initialize(),
      child: child,
    );
  }
}
