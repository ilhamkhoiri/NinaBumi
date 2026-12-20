import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import 'notification_service.dart';
import 'storage.dart';

/// Entry point isolate foreground service.
@pragma('vm:entry-point')
void sleepTrackingCallback() {
  FlutterForegroundTask.setTaskHandler(SleepTaskHandler());
}

/// Ambang perubahan magnitudo percepatan (m/s²) yang dianggap gerakan.
const double kMovementNoiseFloor = 0.03;

/// TaskHandler yang berjalan di isolate terpisah selama sesi tidur.
///
/// * Membaca akselerometer terus-menerus, mengakumulasi indeks aktivitas.
/// * Setiap 60 detik menulis 1 sampel ke file (append + flush) sehingga
///   data tetap aman jika proses dimatikan sistem.
/// * Mengevaluasi smart alarm setiap menit.
/// * Jika service dihidupkan ulang oleh sistem / boot ([TaskStarter.system])
///   sesi aktif dilanjutkan dan jumlah restart dicatat.
class SleepTaskHandler extends TaskHandler {
  StreamSubscription<AccelerometerEvent>? _sub;
  String? _sessionId;
  DateTime? _sessionStart;
  double? _lastMag;
  double _acc = 0;
  int _eventCount = 0;
  DateTime _minuteStart = DateTime.now();
  final List<double> _recent = [];
  DateTime _lastLiveSend = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    await NotificationService.init();
    final session = await Storage.activeSession();
    if (session == null) {
      // Tidak ada sesi aktif (misal dihidupkan saat boot setelah sesi
      // selesai) -> hentikan service.
      await FlutterForegroundTask.stopService();
      return;
    }
    _sessionId = session.id;
    _sessionStart = session.start;
    if (starter == TaskStarter.system) {
      session.serviceRestarts += 1;
      await Storage.upsertSession(session);
    }
    // Pulihkan aktivitas beberapa menit terakhir untuk smart alarm.
    final samples = await Storage.loadSamples(session.id);
    _recent
      ..clear()
      ..addAll(samples.reversed.take(5).toList().reversed.map((e) => e.activity));

    _minuteStart = DateTime.now();
    _sub = accelerometerEventStream(samplingPeriod: SensorInterval.normalInterval)
        .listen(_onAccel, onError: (e) => debugPrint('sensor error $e'));
  }

  void _onAccel(AccelerometerEvent e) {
    final mag = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    final prev = _lastMag;
    _lastMag = mag;
    _eventCount++;
    if (prev == null) return;
    final d = (mag - prev).abs();
    if (d > kMovementNoiseFloor) _acc += d - kMovementNoiseFloor;

    final now = DateTime.now();
    if (now.difference(_lastLiveSend).inMilliseconds > 1000) {
      _lastLiveSend = now;
      FlutterForegroundTask.sendDataToMain({
        'type': 'live',
        'activity': _acc,
        'events': _eventCount,
      });
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _flushMinute();
  }

  Future<void> _flushMinute() async {
    final id = _sessionId;
    if (id == null) return;
    final sample = SleepSample(_minuteStart, _acc);
    _acc = 0;
    _eventCount = 0;
    _minuteStart = DateTime.now();
    await Storage.appendSample(id, sample);
    _recent.add(sample.activity);
    if (_recent.length > 10) _recent.removeAt(0);

    FlutterForegroundTask.sendDataToMain({
      'type': 'minute',
      'time': sample.time.millisecondsSinceEpoch,
      'activity': sample.activity,
    });

    await _checkAlarm();
    await _updateNotification();
  }

  Future<void> _checkAlarm() async {
    final settings = await Storage.loadAlarm();
    final state = await Storage.loadAlarmState();
    if (!settings.enabled || state.nextTarget == null) return;
    if (state.ringing || state.alreadyFired) return;

    final now = DateTime.now();
    final decision = SmartAlarmLogic.decide(
      now: now,
      target: state.nextTarget!,
      windowMinutes: state.isSnooze ? 0 : settings.smartWindowMinutes,
      recentActivity: List.of(_recent),
    );
    if (decision == AlarmDecision.none) return;

    final smart = decision == AlarmDecision.smartWake;
    await Storage.saveAlarmState(state.fired(smart: smart, at: now));
    final session = await Storage.getSession(_sessionId!);
    if (session != null && session.alarmFiredAt == null) {
      session
        ..alarmFiredAt = now
        ..smartWakeTriggered = smart;
      await Storage.upsertSession(session);
    }
    await NotificationService.cancelAlarms();
    await NotificationService.ringNow(smart: smart);
    FlutterForegroundTask.launchApp('/alarm');
    FlutterForegroundTask.sendDataToMain({'type': 'alarm', 'smart': smart});
  }

  Future<void> _updateNotification() async {
    final start = _sessionStart;
    if (start == null) return;
    final mins = DateTime.now().difference(start).inMinutes;
    final state = await Storage.loadAlarmState();
    final alarmTxt = state.nextTarget == null
        ? ''
        : ' · Alarm ${state.nextTarget!.hour.toString().padLeft(2, '0')}:${state.nextTarget!.minute.toString().padLeft(2, '0')}';
    FlutterForegroundTask.updateService(
      notificationTitle: '🌙 Ninabumi sedang menjaga tidurmu',
      notificationText: 'Merekam ${mins ~/ 60}j ${mins % 60}m$alarmTxt',
    );
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id == 'open') FlutterForegroundTask.launchApp('/');
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp('/');
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _sub?.cancel();
    _sub = null;
    // Simpan menit terakhir yang belum lengkap.
    final id = _sessionId;
    if (id != null && DateTime.now().difference(_minuteStart).inSeconds >= 10) {
      await Storage.appendSample(id, SleepSample(_minuteStart, _acc));
    }
  }
}

/// API sisi UI untuk mengelola service perekaman tidur.
class SleepTrackingController {
  static void initService() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ninabumi_tracking',
        channelName: 'Perekaman Tidur',
        channelDescription:
            'Ditampilkan selama Ninabumi merekam siklus tidurmu di latar belakang.',
        onlyAlertOnce: true,
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(60000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: false,
        allowAutoRestart: true,
        stopWithTask: false,
      ),
    );
  }

  static Future<void> requestPermissions() async {
    try {
      final perm = await FlutterForegroundTask.checkNotificationPermission();
      if (perm != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
    } catch (_) {}
  }

  static Future<bool> get isRunning async {
    try {
      return await FlutterForegroundTask.isRunningService;
    } catch (_) {
      return false;
    }
  }

  /// Mulai sesi tidur baru + jalankan foreground service.
  static Future<SleepSession> start() async {
    final existing = await Storage.activeSession();
    final settings = await Storage.loadAlarm();
    final state = await Storage.loadAlarmState();
    final session = existing ??
        SleepSession(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          start: DateTime.now(),
          alarmTarget: settings.enabled ? state.nextTarget : null,
        );
    await Storage.upsertSession(session);

    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.restartService();
    } else {
      await FlutterForegroundTask.startService(
        serviceId: 713,
        serviceTypes: [ForegroundServiceTypes.health],
        notificationTitle: '🌙 Ninabumi sedang menjaga tidurmu',
        notificationText: 'Merekam siklus tidur…',
        notificationButtons: const [
          NotificationButton(id: 'open', text: 'Buka'),
        ],
        notificationInitialRoute: '/',
        callback: sleepTrackingCallback,
      );
    }
    return session;
  }

  /// Hentikan sesi aktif. Mengembalikan sesi yang selesai.
  static Future<SleepSession?> stop() async {
    await FlutterForegroundTask.stopService();
    // Beri waktu onDestroy menulis menit terakhir.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final session = await Storage.activeSession();
    if (session == null) return null;
    session.end = DateTime.now();
    await Storage.upsertSession(session);
    return session;
  }
}
