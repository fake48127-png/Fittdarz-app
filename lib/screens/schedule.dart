import 'package:flutter/material.dart';
import '../db.dart';
import '../ui.dart';
import '../notif.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  void edit(BuildContext c, [Map<String, dynamic>? s]) => showModalBottomSheet(
        context: c,
        isScrollControlled: true,
        builder: (_) => _Form(s),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Jadwal Olahraga')),
        floatingActionButton: FloatingActionButton(onPressed: () => edit(context), child: const Icon(Icons.add)),
        body: ValueListenableBuilder(
          valueListenable: Db.tick,
          builder: (_, __, ___) => FutureBuilder<List<Map<String, dynamic>>>(
            future: Db.q('schedules', order: 'time'),
            builder: (ctx, snap) {
              final list = snap.data ?? [];
              if (list.isEmpty) return const Center(child: Text('Belum ada jadwal. Tekan + untuk menambah.'));
              return ListView(padding: const EdgeInsets.all(16), children: [
                for (final s in list)
                  Card(
                    child: ListTile(
                      title: Text(s['type']),
                      subtitle: Text([for (final d in (s['days'] as String).split(',')) dayNames[int.parse(d) - 1]].join(', ') +
                          '\n${s['time']} · ${s['reps']} reps · ${s['minutes']} menit'),
                      isThreeLine: true,
                      onTap: () => edit(ctx, s),
                      trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                        await Notif.cancel(s['id']);
                        await Db.del('schedules', s['id']);
                      }),
                    ),
                  ),
              ]);
            },
          ),
        ),
      );
}

class _Form extends StatefulWidget {
  final Map<String, dynamic>? s;
  const _Form(this.s);
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late String type = widget.s?['type'] ?? types[1];
  late Set<int> days = {for (final d in (widget.s?['days'] ?? '1,3,5').split(',')) int.parse(d)};
  late TimeOfDay time = () {
    final t = (widget.s?['time'] ?? '06:00').split(':');
    return TimeOfDay(hour: int.parse(t[0]), minute: int.parse(t[1]));
  }();
  late double reps = (widget.s?['reps'] ?? 20).toDouble();
  late double mins = (widget.s?['minutes'] ?? 10).toDouble();

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: 'Jenis latihan'),
              items: [for (final t in types) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (v) => setState(() => type = v!),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(dayNames[d - 1]),
                  selected: days.contains(d),
                  onSelected: (v) => setState(() => v ? days.add(d) : days.remove(d)),
                ),
            ]),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Waktu: ${time.format(context)}'),
              trailing: const Icon(Icons.access_time),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: time);
                if (t != null) setState(() => time = t);
              },
            ),
            Text('Target repetisi: ${reps.round()}'),
            Slider(value: reps, min: 1, max: 200, onChanged: (v) => setState(() => reps = v)),
            Text('Durasi: ${mins.round()} menit'),
            Slider(value: mins, min: 1, max: 120, onChanged: (v) => setState(() => mins = v)),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: days.isEmpty
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        final m = <String, Object?>{
                          'id': widget.s?['id'],
                          'type': type,
                          'days': (days.toList()..sort()).join(','),
                          'time': '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                          'reps': reps.round(),
                          'minutes': mins.round(),
                        };
                        final id = await Db.save('schedules', m);
                        await Notif.schedule(id, m['type'] as String, m['days'] as String, m['time'] as String);
                        nav.pop();
                      },
                child: const Text('Simpan'),
              ),
            ),
          ]),
        ),
      );
}
