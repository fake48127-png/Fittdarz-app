import 'dart:async';
import 'package:flutter/material.dart';
import '../db.dart';
import '../ui.dart';
import '../notif.dart';

class TrackerPage extends StatelessWidget {
  const TrackerPage({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(title: const Text('Latihan'), bottom: const TabBar(tabs: [Tab(text: 'Checklist'), Tab(text: 'Lari')])),
          body: const TabBarView(children: [_Checklist(), RunView()]),
        ),
      );
}

class _Checklist extends StatelessWidget {
  const _Checklist();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Db.tick,
        builder: (_, __, ___) => FutureBuilder<List<List<Map<String, dynamic>>>>(
          future: Future.wait([Db.q('schedules'), Db.q('logs', where: 'date=?', args: [ds(DateTime.now())])]),
          builder: (ctx, snap) {
            if (!snap.hasData) return const SizedBox();
            final wd = '${DateTime.now().weekday}';
            final today = snap.data![0].where((s) => (s['days'] as String).split(',').contains(wd)).toList();
            final done = snap.data![1].map((l) => l['type']).toSet();
            if (today.isEmpty) return const Center(child: Text('Tidak ada jadwal hari ini.'));
            return ListView(padding: const EdgeInsets.all(16), children: [
              LinearProgressIndicator(value: today.where((s) => done.contains(s['type'])).length / today.length, minHeight: 8),
              const SizedBox(height: 12),
              for (final s in today)
                Card(
                  child: ListTile(
                    leading: Icon(done.contains(s['type']) ? Icons.check_circle : Icons.circle_outlined, color: Theme.of(ctx).colorScheme.primary),
                    title: Text(s['type']),
                    subtitle: Text('Target ${s['reps']} reps · ${s['minutes']} menit'),
                    trailing: done.contains(s['type'])
                        ? const Text('Selesai')
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              tooltip: 'Tandai selesai',
                              icon: const Icon(Icons.check),
                              onPressed: () => Notif.markDone(s),
                            ),
                            FilledButton(
                            onPressed: () => Navigator.push(ctx, MaterialPageRoute(
                              builder: (_) => s['type'] == 'Running' ? Scaffold(appBar: AppBar(title: const Text('Lari')), body: const RunView()) : WorkoutPage(s),
                            )),
                            child: const Text('Mulai'),
                          ),
                          ]),
                  ),
                ),
            ]);
          },
        ),
      );
}

class WorkoutPage extends StatefulWidget {
  final Map<String, dynamic> s;
  const WorkoutPage(this.s, {super.key});
  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  int sec = 0, reps = 0;
  Timer? t;

  void toggle() {
    if (t != null) {
      t!.cancel();
      t = null;
    } else {
      t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => sec++));
    }
    setState(() {});
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = (widget.s['minutes'] as int) * 60;
    return Scaffold(
      appBar: AppBar(title: Text(widget.s['type'])),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(mmss(sec), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold)),
          Text('Sisa waktu: ${mmss((target - sec).clamp(0, target))}', style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 32),
          Text('Repetisi: $reps / ${widget.s['reps']}', style: Theme.of(context).textTheme.titleLarge),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(iconSize: 36, onPressed: () => setState(() => reps = reps > 0 ? reps - 1 : 0), icon: const Icon(Icons.remove)),
            const SizedBox(width: 24),
            IconButton.filled(iconSize: 36, onPressed: () => setState(() => reps++), icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 32),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: toggle, child: Text(t == null ? 'Mulai' : 'Jeda'))),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  t?.cancel();
                  await Db.save('logs', {'type': widget.s['type'], 'date': ds(DateTime.now()), 'reps': reps, 'seconds': sec, 'km': 0.0});
                  await Notif.onLogged(widget.s['type']);
                  nav.pop();
                },
                child: const Text('Selesai'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class RunView extends StatefulWidget {
  const RunView({super.key});
  @override
  State<RunView> createState() => _RunViewState();
}

class _RunViewState extends State<RunView> {
  int sec = 0;
  Timer? t;
  final km = TextEditingController();

  double get dist => double.tryParse(km.text.replaceAll(',', '.')) ?? 0;
  String pace(double d, int s) {
    if (d <= 0 || s <= 0) return '--:--';
    return mmss((s / d).round());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: Text(mmss(sec), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold))),
        TextField(controller: km, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Jarak (km)'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        Center(child: Text('Pace: ${pace(dist, sec)} /km')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                if (t != null) {
                  t!.cancel();
                  t = null;
                } else {
                  t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => sec++));
                }
                setState(() {});
              },
              child: Text(t == null ? 'Mulai' : 'Jeda'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: dist > 0 && sec > 0
                  ? () async {
                      t?.cancel();
                      t = null;
                      await Db.save('logs', {'type': 'Running', 'date': ds(DateTime.now()), 'reps': 0, 'seconds': sec, 'km': dist});
                      await Notif.onLogged('Running');
                      setState(() {
                        sec = 0;
                        km.clear();
                      });
                    }
                  : null,
              child: const Text('Simpan'),
            ),
          ),
        ]),
        const Divider(height: 32),
        const Text('Riwayat lari'),
        ValueListenableBuilder(
          valueListenable: Db.tick,
          builder: (_, __, ___) => FutureBuilder<List<Map<String, dynamic>>>(
            future: Db.q('logs', where: "type='Running'", order: 'id DESC'),
            builder: (_, s) => Column(children: [
              for (final r in s.data ?? [])
                ListTile(
                  title: Text('${r['km']} km · ${mmss(r['seconds'])}'),
                  subtitle: Text('${r['date']} · pace ${pace(r['km'], r['seconds'])}/km'),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => Db.del('logs', r['id'])),
                ),
            ]),
          ),
        ),
      ]);
}
