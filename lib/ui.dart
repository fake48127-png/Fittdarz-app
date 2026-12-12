import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const neon = Color(0xFF39FF14);
const types = ['Running', 'Push Up', 'Sit Up', 'Squat', 'Plank', 'Pull Up', 'Jumping Jack', 'Stretching'];
const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

final themeMode = ValueNotifier(ThemeMode.dark);
final userName = ValueNotifier('Atlet');
final weeklyGoal = ValueNotifier(4);
final notifOn = ValueNotifier(true);
final snoozeMin = ValueNotifier(15);

Future<void> loadPrefs() async {
  final p = await SharedPreferences.getInstance();
  themeMode.value = (p.getBool('dark') ?? true) ? ThemeMode.dark : ThemeMode.light;
  userName.value = p.getString('name') ?? 'Atlet';
  weeklyGoal.value = p.getInt('goal') ?? 4;
  notifOn.value = p.getBool('notif') ?? true;
  snoozeMin.value = p.getInt('snooze') ?? 15;
}

Future<void> savePrefs() async {
  final p = await SharedPreferences.getInstance();
  await p.setBool('dark', themeMode.value == ThemeMode.dark);
  await p.setString('name', userName.value);
  await p.setInt('goal', weeklyGoal.value);
  await p.setBool('notif', notifOn.value);
  await p.setInt('snooze', snoozeMin.value);
}

ThemeData buildTheme(bool dark) {
  final accent = dark ? neon : const Color(0xFF1B9E00);
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: dark ? const Color(0xFF0A0A0A) : const Color(0xFFF4F4F4),
    colorScheme: ColorScheme.fromSeed(seedColor: neon, brightness: dark ? Brightness.dark : Brightness.light)
        .copyWith(primary: accent, onPrimary: dark ? Colors.black : Colors.white),
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF1A1A1A) : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF111111) : Colors.white,
      indicatorColor: accent.withOpacity(.2),
    ),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
  );
}

String ds(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

Widget bars(List<int> v, {double h = 100, List<String>? labels}) {
  final m = v.fold<int>(1, (a, b) => a > b ? a : b);
  return Column(children: [
    SizedBox(
      height: h,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final x in v)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Container(
                height: 4 + (h - 4) * x / m,
                decoration: BoxDecoration(
                  color: x == 0 ? Colors.grey.withOpacity(.3) : neon,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
      ]),
    ),
    if (labels != null)
      Row(children: [for (final l in labels) Expanded(child: Center(child: Text(l, style: const TextStyle(fontSize: 11, color: Colors.grey))))]),
  ]);
}
