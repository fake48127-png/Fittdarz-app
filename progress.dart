import 'package:flutter/material.dart';
import '../db.dart';
import '../ui.dart';
import '../export.dart';
import '../csv_import.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});
  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  int range = 7;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Db.tick,
        builder: (_, __, ___) => FutureBuilder<List<Map<String, dynamic>>>(
          future: Db.q('logs', order: 'id DESC'),
          builder: (ctx, snap) {
            final all = snap.data ?? [];
            final now = DateTime.now();
            final from = ds(now.subtract(Duration(days: range - 1)));
            final logs = all.where((l) => (l['date'] as String).compareTo(from) >= 0).toList();
            final perDay = [for (var k = range - 1; k >= 0; k--) logs.where((l) => l['date'] == ds(now.subtract(Duration(days: k)))).length];
            final secs = logs.fold<int>(0, (a, l) => a + (l['seconds'] as int));
            final km = logs.fold<double>(0, (a, l) => a + (l['km'] as num));
            return ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                Expanded(child: Text('Progress', style: Theme.of(ctx).textTheme.headlineSmall)),
                IconButton(
                  tooltip: 'Impor riwayat (CSV)',
                  icon: const Icon(Icons.file_upload_outlined),
                  onPressed: () => importCsv(ctx),
                ),
                IconButton(
                  tooltip: 'Ekspor riwayat (CSV)',
                  icon: const Icon(Icons.file_download_outlined),
                  onPressed: () => exportCsv(ctx),
                ),
              ]),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 7, label: Text('Mingguan')), ButtonSegment(value: 30, label: Text('Bulanan'))],
                selected: {range},
                onSelectionChanged: (v) => setState(() => range = v.first),
              ),
              const SizedBox(height: 16),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: bars(perDay, h: 120))),
              Row(children: [
                for (final e in [('Sesi', '${logs.length}'), ('Menit', '${secs ~/ 60}'), ('Km', km.toStringAsFixed(1))])
                  Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text(e.$2, style: Theme.of(ctx).textTheme.titleLarge), Text(e.$1)])))),
              ]),
              Text('Total sepanjang waktu: ${all.length} aktivitas', style: const TextStyle(color: Colors.grey)),
              _GoalCard(all),
              _PaceCard(all),
              const SizedBox(height: 12),
              Text('Riwayat', style: Theme.of(ctx).textTheme.titleMedium),
              for (final l in all.take(50))
                ListTile(
                  title: Text(l['type']),
                  subtitle: Text('${l['date']} · ${l['reps']} reps · ${mmss(l['seconds'])}${l['km'] > 0 ? ' · ${l['km']} km' : ''}'),
                ),
            ]);
          },
        ),
      );
}

/// Pelacak target mingguan: jumlah sesi per minggu (8 minggu terakhir) vs target.
class _GoalCard extends StatelessWidget {
  final List<Map<String, dynamic>> logs;
  const _GoalCard(this.logs);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: weeklyGoal,
        builder: (ctx, goal, _) {
          final now = DateTime.now();
          final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
          final counts = <int>[]; // index 0 = minggu ini
          for (var k = 0; k < 8; k++) {
            final st = monday.subtract(Duration(days: 7 * k));
            final a = ds(st), b = ds(st.add(const Duration(days: 6)));
            counts.add(logs.where((l) => (l['date'] as String).compareTo(a) >= 0 && (l['date'] as String).compareTo(b) <= 0).length);
          }
          var streak = 0, k = counts[0] >= goal ? 0 : 1;
          while (k < counts.length && counts[k] >= goal) {
            streak++;
            k++;
          }
          final met = counts.where((c) => c >= goal).length;
          final p = Theme.of(ctx).colorScheme.primary;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Target mingguan', style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Minggu ini: ${counts[0]} / $goal sesi' + (counts[0] >= goal ? ' ✅' : ''),),
                Text('Streak: $streak minggu · Tercapai $met dari 8 minggu', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 100,
                  width: double.infinity,
                  child: CustomPaint(painter: _GoalPainter(counts.reversed.toList(), goal, p)),
                ),
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('8 minggu lalu', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  Text('Minggu ini', style: TextStyle(fontSize: 11, color: Colors.grey)),
                ]),
              ]),
            ),
          );
        },
      );
}

class _GoalPainter extends CustomPainter {
  final List<int> c;
  final int goal;
  final Color on;
  _GoalPainter(this.c, this.goal, this.on);

  @override
  void paint(Canvas canvas, Size size) {
    final m = c.fold<int>(goal, (a, b) => a > b ? a : b);
    final w = size.width / c.length;
    for (var i = 0; i < c.length; i++) {
      final h = c[i] == 0 ? 3.0 : size.height * c[i] / m;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(i * w + 6, size.height - h, w - 12, h), const Radius.circular(4)),
        Paint()..color = c[i] >= goal ? on : Colors.grey.withOpacity(.4),
      );
    }
    final y = size.height * (1 - goal / m);
    final line = Paint()..color = Colors.white54..strokeWidth = 1.2;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, y), Offset(x + 5, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant _GoalPainter o) => true;
}

/// Tren pace lari: 20 lari terakhir. Titik lebih tinggi = pace lebih cepat.
class _PaceCard extends StatelessWidget {
  final List<Map<String, dynamic>> logs;
  const _PaceCard(this.logs);

  @override
  Widget build(BuildContext ctx) {
    final runs = logs.where((l) => l['type'] == 'Running' && (l['km'] as num) > 0 && (l['seconds'] as int) > 0).toList().reversed.toList();
    final recent = runs.length > 20 ? runs.sublist(runs.length - 20) : runs;
    final paces = [for (final r in recent) (r['seconds'] as int) / (r['km'] as num).toDouble()];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tren pace lari', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 4),
          if (paces.length < 2)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Catat minimal 2 lari untuk melihat tren.', style: TextStyle(color: Colors.grey)))
          else ...[
            Text(
              'Terbaik: ${mmss(paces.reduce((a, b) => a < b ? a : b).round())}/km · Terakhir: ${mmss(paces.last.round())}/km',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              width: double.infinity,
              child: CustomPaint(painter: _PacePainter(paces, Theme.of(ctx).colorScheme.primary)),
            ),
            const Text('Makin tinggi = makin cepat', style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ]),
      ),
    );
  }
}

class _PacePainter extends CustomPainter {
  final List<double> v;
  final Color c;
  _PacePainter(this.v, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final lo = v.reduce((a, b) => a < b ? a : b), hi = v.reduce((a, b) => a > b ? a : b);
    final range = hi - lo < 1 ? 1.0 : hi - lo;
    const pad = 8.0;
    Offset pt(int i) => Offset(
          pad + (size.width - 2 * pad) * i / (v.length - 1),
          pad + (size.height - 2 * pad) * (v[i] - lo) / range, // pace kecil -> di atas
        );
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    canvas.drawPath(path, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(pt(i), 4, Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(covariant _PacePainter o) => true;
}
