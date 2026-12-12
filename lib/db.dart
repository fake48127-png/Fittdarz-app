import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Penyimpanan lokal SQLite. Data tetap ada setelah aplikasi ditutup.
class Db {
  static Database? _d;
  static final tick = ValueNotifier(0); // naik setiap data berubah -> UI refresh

  static Future<Database> get _db async => _d ??= await openDatabase(
        join(await getDatabasesPath(), 'fittrack.db'),
        version: 1,
        onCreate: (d, v) async {
          await d.execute('CREATE TABLE schedules(id INTEGER PRIMARY KEY AUTOINCREMENT,'
              'type TEXT,days TEXT,time TEXT,reps INTEGER,minutes INTEGER)');
          await d.execute('CREATE TABLE logs(id INTEGER PRIMARY KEY AUTOINCREMENT,'
              'type TEXT,date TEXT,reps INTEGER,seconds INTEGER,km REAL)');
        },
      );

  static Future<List<Map<String, dynamic>>> q(String t,
          {String? where, List<Object?>? args, String? order}) async =>
      (await _db).query(t, where: where, whereArgs: args, orderBy: order);

  static Future<int> save(String t, Map<String, Object?> v) async {
    final d = await _db;
    int id;
    if (v['id'] == null) {
      v.remove('id');
      id = await d.insert(t, v);
    } else {
      id = v['id'] as int;
      await d.update(t, v, where: 'id=?', whereArgs: [id]);
    }
    tick.value++;
    return id;
  }

  static Future<void> insertMany(String t, List<Map<String, Object?>> rows) async {
    final b = (await _db).batch();
    for (final r in rows) {
      b.insert(t, r);
    }
    await b.commit(noResult: true);
    tick.value++;
  }

  static Future<void> del(String t, int id) async {
    await (await _db).delete(t, where: 'id=?', whereArgs: [id]);
    tick.value++;
  }
}
