import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/alarm_controller.dart';
import 'alarm_ringing_screen.dart';
import 'alarms_screen.dart';
import 'map_overview_screen.dart';
import 'places_screen.dart';
import 'settings_screen.dart';

/// Top-level bottom-navigation shell that also displays [AlarmRingingScreen]
/// whenever an alarm is actively firing.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = [
    AlarmsScreen(),
    MapOverviewScreen(),
    PlacesScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AlarmController>();

    if (!controller.initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final ringing = controller.ringingAlarm;

    return Stack(
      children: [
        Scaffold(
          body: IndexedStack(index: _index, children: _pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.alarm_outlined),
                selectedIcon: Icon(Icons.alarm_rounded),
                label: 'Alarms',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded),
                label: 'Map',
              ),
              NavigationDestination(
                icon: Icon(Icons.star_outline_rounded),
                selectedIcon: Icon(Icons.star_rounded),
                label: 'Places',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ),
        if (ringing != null)
          Positioned.fill(
            child: AlarmRingingScreen(
              ringing: ringing,
              defaultSnoozeMinutes: controller.settings.snoozeMinutes,
              useMetricUnits: controller.settings.useMetricUnits,
              onSnooze: (min) => controller.snoozeRingingAlarm(minutes: min),
              onDismiss: controller.dismissRingingAlarm,
            ),
          ),
      ],
    );
  }
}
