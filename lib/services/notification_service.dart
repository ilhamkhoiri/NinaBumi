import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Pembungkus flutter_local_notifications untuk alarm Ninabumi.
/// Aman dipanggil dari isolate UI maupun isolate foreground service.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const int scheduledAlarmId = 1001;
  static const int immediateAlarmId = 1002;
  static const String alarmPayload = 'alarm';

  static const String _channelId = 'ninabumi_alarm_v1';

  static Future<void> init({
    void Function(NotificationResponse)? onTap,
  }) async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: onTap,
    );
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android {
    if (!_ready) return null;
    try {
      return _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
    } catch (_) {
      return null;
    }
  }

  static Future<void> requestPermissions() async {
    try {
      await _android?.requestNotificationsPermission();
      final canExact = await _android?.canScheduleExactNotifications() ?? true;
      if (!canExact) await _android?.requestExactAlarmsPermission();
      await _android?.requestFullScreenIntentPermission();
    } catch (_) {}
  }

  static Future<bool> canScheduleExact() async {
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  static NotificationDetails _alarmDetails() => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Alarm Ninabumi',
          channelDescription: 'Alarm bangun pintar Ninabumi',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          playSound: true,
          enableVibration: true,
          ongoing: true,
          autoCancel: false,
          // FLAG_INSISTENT (4): suara diulang hingga notifikasi ditangani.
          additionalFlags: Int32List.fromList(<int>[4]),
        ),
      );

  /// Jadwalkan alarm "keras" pada [target] menggunakan AlarmManager
  /// (mode alarmClock: tetap berbunyi walau perangkat Doze).
  static Future<void> scheduleAlarm(DateTime target,
      {String body = 'Selamat pagi! Saatnya bangun dengan tenang.'}) async {
    if (!_ready) return;
    await cancelAlarms();
    final when = tz.TZDateTime.from(target, tz.UTC);
    try {
      await _plugin.zonedSchedule(
        id: scheduledAlarmId,
        scheduledDate: when,
        notificationDetails: _alarmDetails(),
        androidScheduleMode: AndroidScheduleMode.alarmClock,
        title: '🌅 Ninabumi',
        body: body,
        payload: alarmPayload,
      );
    } catch (e) {
      debugPrint('Gagal jadwal exact alarm, fallback inexact: $e');
      await _plugin.zonedSchedule(
        id: scheduledAlarmId,
        scheduledDate: when,
        notificationDetails: _alarmDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: '🌅 Ninabumi',
        body: body,
        payload: alarmPayload,
      );
    }
  }

  /// Bunyikan alarm segera (dipakai oleh smart alarm di service).
  static Future<void> ringNow({required bool smart}) async {
    await _plugin.show(
      id: immediateAlarmId,
      title: smart ? '🌿 Bangun di fase tidur ringan' : '🌅 Ninabumi',
      body: smart
          ? 'Ninabumi mendeteksi kamu sedang tidur ringan. Waktu terbaik untuk bangun!'
          : 'Selamat pagi! Saatnya bangun dengan tenang.',
      notificationDetails: _alarmDetails(),
      payload: alarmPayload,
    );
  }

  static Future<void> cancelAlarms() async {
    if (!_ready) return;
    await _plugin.cancel(id: scheduledAlarmId);
    await _plugin.cancel(id: immediateAlarmId);
  }

  static Future<bool> launchedFromAlarm() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    return (d?.didNotificationLaunchApp ?? false) &&
        d?.notificationResponse?.payload == alarmPayload;
  }
}
