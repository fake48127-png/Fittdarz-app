import 'package:flutter/material.dart';
import 'ui.dart';
import 'notif.dart';
import 'screens/dashboard.dart';
import 'screens/schedule.dart';
import 'screens/tracker.dart';
import 'screens/progress.dart';
import 'screens/profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPrefs();
  try {
    await Notif.init();
    if (notifOn.value) await Notif.rescheduleAll();
  } catch (_) {}
  runApp(const FitTrack());
}

class FitTrack extends StatelessWidget {
  const FitTrack({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (_, m, __) => MaterialApp(
          title: 'FITTRACK',
          debugShowCheckedModeBanner: false,
          themeMode: m,
          theme: buildTheme(false),
          darkTheme: buildTheme(true),
          home: const Shell(),
        ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: IndexedStack(index: i, children: const [
            Dashboard(), SchedulePage(), TrackerPage(), ProgressPage(), ProfilePage(),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Jadwal'),
            NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Latihan'),
            NavigationDestination(icon: Icon(Icons.show_chart), label: 'Progress'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
          ],
        ),
      );
}
