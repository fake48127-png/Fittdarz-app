import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'db.dart';
import 'ui.dart';

String _esc(Object? v) {
  final s = '$v';
  return s.contains(RegExp(r'[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// Ekspor seluruh riwayat latihan ke CSV lalu buka share sheet Android
/// (simpan ke Files/Drive, kirim lewat email/WhatsApp, dll).
Future<void> exportCsv(BuildContext context) async {
  final m = ScaffoldMessenger.of(context);
  try {
    final logs = await Db.q('logs', order: 'date ASC, id ASC');
    if (logs.isEmpty) {
      m.showSnackBar(const SnackBar(content: Text('Belum ada riwayat untuk diekspor.')));
      return;
    }
    final b = StringBuffer('\uFEFF') // BOM agar Excel membaca UTF-8
      ..write('tanggal,latihan,repetisi,durasi_detik,durasi_mmss,jarak_km,pace_mmss_per_km\r\n');
    for (final l in logs) {
      final km = (l['km'] as num).toDouble();
      final sec = l['seconds'] as int;
      final row = [
        l['date'], l['type'], l['reps'], sec, mmss(sec),
        km > 0 ? km.toStringAsFixed(2) : '',
        km > 0 && sec > 0 ? mmss((sec / km).round()) : '',
      ];
      b.write('${row.map(_esc).join(',')}\r\n');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/fittrack_riwayat_${ds(DateTime.now())}.csv');
    await file.writeAsString(b.toString());
    await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')], subject: 'Riwayat FITTRACK');
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text('Gagal mengekspor: $e')));
  }
}
