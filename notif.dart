import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'db.dart';
import 'ui.dart';

/// Pengingat mingguan berulang. Tiap jadwal -> 2 notifikasi per hari latihan:
/// tepat waktu, dan pengingat susulan 30 menit kemudian.
class Notif {
  static final _p = FlutterLocalNotificationsPlugin();
  static const _d = NotificationDetails(
    android: AndroidNotificationDetails('fittrack_reminder', 'Pengingat Latihan',
        importance: Importance.high,
        priority: Priority.high,
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction('done', 'Tandai selesai', showsUserInterface: true, cancelNotification: true),
          AndroidNotificationAction('snooze', 'Tunda', cancelNotification: true),
        ]),
  );
  static const _t = NotificationDetails(
    android: AndroidNotificationDetails('fittrack_reminder', 'Pengingat Latihan',
        importance: Importance.high, priority: Priority.high),
  );

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    await _p.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: _handle,
      onDidReceiveBackgroundNotificationResponse: notifBackground,
    );
    await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    // Aplikasi dibuka dari kondisi tertutup lewat tombol "Tandai selesai"
    final launch = await _p.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true && launch?.notificationResponse != null) {
      await _handle(launch!.notificationResponse!);
    }
  }

  static Future<void> _handle(NotificationResponse r) async {
    if (r.actionId == 'snooze') return snooze(r);
    if (r.actionId != 'done') return;
    final id = int.tryParse(r.payload ?? '');
    if (id == null) return;
    final rows = await Db.q('schedules', where: 'id=?', args: [id]);
    if (rows.isNotEmpty) await markDone(rows.first);
  }

  /// Catat latihan sebagai selesai sesuai target jadwal (repetisi + durasi).
  /// Dipakai tombol di notifikasi dan tombol centang di checklist.
  static Future<void> markDone(Map<String, dynamic> s) async {
    final today = ds(DateTime.now());
    final exist = await Db.q('logs', where: 'date=? AND type=?', args: [today, s['type']]);
    if (exist.isNotEmpty) return; // sudah tercatat, hindari ganda
    await Db.save('logs', {
      'type': s['type'],
      'date': today,
      'reps': s['type'] == 'Running' ? 0 : s['reps'],
      'seconds': (s['minutes'] as int) * 60,
      'km': 0.0,
    });
    await onLogged(s['type']);
  }

  static tz.TZDateTime _next(int wd, int h, int m, {int plus = 0, bool skipToday = false}) {
    final n = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, n.year, n.month, n.day, h, m);
    bool bad() =>
        d.weekday != wd || d.add(Duration(minutes: plus)).isBefore(n) || (skipToday && d.day == n.day);
    while (bad()) {
      d = d.add(const Duration(days: 1));
    }
    return d.add(Duration(minutes: plus));
  }

  static Future<void> cancel(int id) async {
    for (var wd = 1; wd <= 7; wd++) {
      await _p.cancel(id * 100 + wd);
      await _p.cancel(id * 100 + wd + 50);
    }
    await _p.cancel(id * 100 + 99); // pengingat tunda (snooze)
  }

  static Future<void> schedule(int id, String type, String days, String time) async {
    await cancel(id);
    if (!notifOn.value) return;
    final t = time.split(':');
    final h = int.parse(t[0]), m = int.parse(t[1]);
    final doneToday = (await Db.q('logs', where: 'date=? AND type=?', args: [ds(DateTime.now()), type])).isNotEmpty;
    for (final w in days.split(',')) {
      final wd = int.parse(w);
      final skip = doneToday && wd == DateTime.now().weekday;
      for (final late in [false, true]) {
        final at = _next(wd, h, m, plus: late ? 30 : 0, skipToday: skip);
        await _p.zonedSchedule(
          id * 100 + wd + (late ? 50 : 0),
          late ? 'Jangan lewatkan latihanmu!' : 'Waktunya latihan 💪',
          late ? '$type belum dicatat. Yuk mulai sekarang.' : 'Jadwal $type sudah tiba.',
          at,
          _d,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          payload: '$id',
        );
      }
    }
  }

  static Future<void> rescheduleAll() async {
    for (final s in await Db.q('schedules')) {
      await schedule(s['id'], s['type'], s['days'], s['time']);
    }
  }

  /// Dipanggil setelah latihan disimpan: pengingat hari ini untuk jenis ini dibatalkan
  /// (jadwal berikutnya tetap berjalan).
  static Future<void> onLogged(String type) async {
    try {
      final wd = '${DateTime.now().weekday}';
      for (final s in await Db.q('schedules', where: 'type=?', args: [type])) {
        if ((s['days'] as String).split(',').contains(wd)) {
          await schedule(s['id'], s['type'], s['days'], s['time']);
        }
      }
    } catch (_) {}
  }

  /// Tunda pengingat: notifikasi sekali jalan N menit lagi (N dari Profil).
  /// Berjalan di background isolate, jadi tidak membuka aplikasi.
  static Future<void> snooze(NotificationResponse r) async {
    final id = int.tryParse(r.payload ?? '');
    if (id == null) return;
    tzdata.initializeTimeZones();
    final mins = (await SharedPreferences.getInstance()).getInt('snooze') ?? 15;
    final rows = await Db.q('schedules', where: 'id=?', args: [id]);
    if (rows.isEmpty) return;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    await plugin.zonedSchedule(
      id * 100 + 99,
      'Pengingat ditunda ⏰',
      'Jadwal ${rows.first['type']} — waktunya mulai sekarang?',
      tz.TZDateTime.now(tz.UTC).add(Duration(minutes: mins)),
      _d,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: '$id',
    );
  }

  static Future<void> cancelAll() => _p.cancelAll();
  static Future<void> test() => _p.show(0, 'FITTRACK', 'Notifikasi berfungsi 💪', _t);
}

/// Entry point untuk aksi notifikasi yang berjalan di latar belakang.
@pragma('vm:entry-point')
Future<void> notifBackground(NotificationResponse r) async {
  if (r.actionId == 'snooze') await Notif.snooze(r);
}
