import 'package:flutter/material.dart';
import '../ui.dart';
import '../export.dart';
import '../csv_import.dart';
import '../notif.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        Text('Profil', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: userName.value,
          decoration: const InputDecoration(labelText: 'Nama'),
          onChanged: (v) {
            userName.value = v.trim().isEmpty ? 'Atlet' : v.trim();
            savePrefs();
          },
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder<int>(
          valueListenable: weeklyGoal,
          builder: (_, g, __) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Target olahraga: $g sesi / minggu'),
            Slider(value: g.toDouble(), min: 1, max: 14, divisions: 13, onChanged: (v) { weeklyGoal.value = v.round(); savePrefs(); }),
          ]),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeMode,
          builder: (_, m, __) => SwitchListTile(
            title: const Text('Dark mode'),
            value: m == ThemeMode.dark,
            onChanged: (v) { themeMode.value = v ? ThemeMode.dark : ThemeMode.light; savePrefs(); },
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: notifOn,
          builder: (_, on, __) => SwitchListTile(
            title: const Text('Pengingat latihan'),
            subtitle: const Text('Notifikasi tepat waktu + pengingat susulan 30 menit jika latihan belum dicatat'),
            value: on,
            onChanged: (v) async {
              notifOn.value = v;
              savePrefs();
              v ? await Notif.rescheduleAll() : await Notif.cancelAll();
            },
          ),
        ),
        ValueListenableBuilder<int>(
          valueListenable: snoozeMin,
          builder: (_, v, __) => ListTile(
            title: const Text('Durasi tunda (snooze)'),
            trailing: DropdownButton<int>(
              value: v,
              items: [for (final m in [5, 10, 15, 30]) DropdownMenuItem(value: m, child: Text('$m menit'))],
              onChanged: (x) {
                snoozeMin.value = x!;
                savePrefs();
              },
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: const Text('Kirim notifikasi uji'),
          onTap: Notif.test,
        ),
        ListTile(
          leading: const Icon(Icons.file_download_outlined),
          title: const Text('Ekspor riwayat (CSV)'),
          subtitle: const Text('Simpan atau kirim seluruh riwayat latihan'),
          onTap: () => exportCsv(context),
        ),
        ListTile(
          leading: const Icon(Icons.file_upload_outlined),
          title: const Text('Impor riwayat (CSV)'),
          subtitle: const Text('Pulihkan riwayat dari file ekspor FITTRACK'),
          onTap: () => importCsv(context),
        ),
      ]);
}
