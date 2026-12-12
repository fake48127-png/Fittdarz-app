import 'package:flutter/material.dart';
import '../db.dart';
import '../ui.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  String greet() {
    final h = DateTime.now().hour;
    return h < 11 ? 'Selamat pagi' : h < 15 ? 'Selamat siang' : h < 19 ? 'Selamat sore' : 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Db.tick,
        builder: (_, __, ___) => FutureBuilder<List<List<Map<String, dynamic>>>>(
          future: Future.wait([
            Db.q('schedules'),
            Db.q('logs', where: 'date>=?', args: [ds(DateTime.now().subtract(const Duration(days: 6)))]),
            Db.q('logs'),
          ]),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final now = DateTime.now();
            final today = snap.data![0].where((s) => (s['days'] as String).split(',').contains('${now.weekday}')).toList();
            final week = snap.data![1];
            final doneTypes = week.where((l) => l['date'] == ds(now)).map((l) => l['type']).toSet();
            final done = today.where((s) => doneTypes.contains(s['type'])).length;
            final p = today.isEmpty ? 0.0 : done / today.length;
            final perDay = [
              for (var k = 6; k >= 0; k--) week.where((l) => l['date'] == ds(now.subtract(Duration(days: k)))).length
            ];
            final labels = [for (var k = 6; k >= 0; k--) dayNames[now.subtract(Duration(days: k)).weekday - 1]];
            return ListView(padding: const EdgeInsets.all(20), children: [
              ValueListenableBuilder(
                valueListenable: userName,
                builder: (_, n, __) => Text('${greet()}, $n 👋', style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(children: [
                    SizedBox(
                      width: 80, height: 80,
                      child: Stack(alignment: Alignment.center, children: [
                        CircularProgressIndicator(value: p, strokeWidth: 8, backgroundColor: Colors.grey.withOpacity(.2)),
                        Text('${(p * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ]),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Progress hari ini'),
                        Text('$done / ${today.length} latihan', style: Theme.of(ctx).textTheme.titleLarge),
                        Text('Total selesai: ${snap.data![2].length}', style: const TextStyle(color: Colors.grey)),
                      ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable: weeklyGoal,
                builder: (_, g, __) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Target mingguan: ${week.length} / $g sesi'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: (week.length / g).clamp(0.0, 1.0), minHeight: 8),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Statistik 7 hari', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: bars(perDay, labels: labels))),
              const SizedBox(height: 16),
              Text('Jadwal hari ini', style: Theme.of(ctx).textTheme.titleMedium),
              if (today.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada jadwal hari ini. Tambahkan di tab Jadwal.')),
              for (final s in today)
                Card(
                  child: ListTile(
                    leading: Icon(doneTypes.contains(s['type']) ? Icons.check_circle : Icons.radio_button_unchecked, color: Theme.of(ctx).colorScheme.primary),
                    title: Text(s['type']),
                    subtitle: Text('${s['time']} · ${s['reps']} reps · ${s['minutes']} menit'),
                  ),
                ),
            ]);
          },
        ),
      );
}
