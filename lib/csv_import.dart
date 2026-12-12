import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'db.dart';
import 'notif.dart';
import 'ui.dart';

/// Parser CSV sederhana: mendukung tanda kutip, koma/baris baru di dalam kutip, BOM, CRLF.
List<List<String>> _parse(String t) {
  if (t.startsWith('\uFEFF')) t = t.substring(1);
  final rows = <List<String>>[];
  var row = <String>[];
  var f = StringBuffer();
  var quoted = false;
  for (var i = 0; i < t.length; i++) {
    final c = t[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < t.length && t[i + 1] == '"') {
          f.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        f.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(f.toString());
      f = StringBuffer();
    } else if (c == '\n') {
      row.add(f.toString());
      rows.add(row);
      row = <String>[];
      f = StringBuffer();
    } else if (c != '\r') {
      f.write(c);
    }
  }
  if (f.isNotEmpty || row.isNotEmpty) {
    row.add(f.toString());
    rows.add(row);
  }
  return rows.where((r) => !(r.length == 1 && r[0].trim().isEmpty)).toList();
}

/// Impor riwayat dari CSV hasil ekspor FITTRACK. Data yang sudah ada tidak digandakan.
Future<void> importCsv(BuildContext context) async {
  final m = ScaffoldMessenger.of(context);
  void say(String s) => m.showSnackBar(SnackBar(content: Text(s)));
  try {
    final res = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    if (res == null || res.files.isEmpty) return;
    final bytes = res.files.first.bytes;
    if (bytes == null) return say('File tidak dapat dibaca.');
    if (bytes.length > 5 * 1024 * 1024) return say('File terlalu besar (maks 5 MB).');

    final rows = _parse(utf8.decode(bytes, allowMalformed: true));
    if (rows.isEmpty) return say('File kosong.');
    final head = [for (final h in rows.first) h.trim().toLowerCase()];
    final iD = head.indexOf('tanggal'), iT = head.indexOf('latihan');
    if (iD < 0 || iT < 0) return say('Format tidak dikenali. Gunakan file hasil ekspor FITTRACK.');
    final iR = head.indexOf('repetisi'), iS = head.indexOf('durasi_detik'), iK = head.indexOf('jarak_km');

    String key(String d, String t, int r, int s, double k) => '$d|$t|$r|$s|${k.toStringAsFixed(2)}';
    final counts = <String, int>{};
    for (final l in await Db.q('logs')) {
      final k = key(l['date'], l['type'], l['reps'], l['seconds'], (l['km'] as num).toDouble());
      counts[k] = (counts[k] ?? 0) + 1;
    }

    final canon = {for (final t in types) t.toLowerCase(): t};
    final toAdd = <Map<String, Object?>>[];
    var dup = 0, bad = 0;
    for (final r in rows.skip(1)) {
      String g(int i) => i >= 0 && i < r.length ? r[i].trim() : '';
      final date = g(iD), type = canon[g(iT).toLowerCase()];
      final parsed = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ? DateTime.tryParse(date) : null;
      final reps = g(iR).isEmpty ? 0 : int.tryParse(g(iR));
      final secs = g(iS).isEmpty ? 0 : int.tryParse(g(iS));
      final km = g(iK).isEmpty ? 0.0 : double.tryParse(g(iK).replaceAll(',', '.'));
      if (type == null || parsed == null || ds(parsed) != date || reps == null || secs == null || km == null ||
          reps < 0 || secs < 0 || km < 0) {
        bad++;
        continue;
      }
      final k = key(date, type, reps, secs, km);
      if ((counts[k] ?? 0) > 0) {
        counts[k] = counts[k]! - 1;
        dup++;
        continue;
      }
      toAdd.add({'type': type, 'date': date, 'reps': reps, 'seconds': secs, 'km': km});
    }

    final info = '${toAdd.length} latihan baru\n• $dup sudah ada (dilewati)\n• $bad baris tidak valid (dilewati)';
    if (toAdd.isEmpty) return say('Tidak ada data baru. $dup sudah ada, $bad tidak valid.');
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Impor riwayat'),
        content: Text('Ditemukan $info'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Impor')),
        ],
      ),
    );
    if (ok != true) return;
    await Db.insertMany('logs', toAdd);
    if (notifOn.value) {
      try {
        await Notif.rescheduleAll();
      } catch (_) {}
    }
    say('Berhasil mengimpor ${toAdd.length} latihan.');
  } catch (e) {
    say('Gagal mengimpor: $e');
  }
}
