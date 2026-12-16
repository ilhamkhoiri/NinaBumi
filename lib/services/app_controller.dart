import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../core/demo_data.dart';
import '../core/sleep_analyzer.dart';
import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import 'notification_service.dart';
import 'sleep_tracking_service.dart';
import 'storage.dart';

/// State global aplikasi (UI isolate).
class AppController extends ChangeNotifier {
  AppController._();
  static final AppController instance = AppController._();

  AlarmSettings alarm = const AlarmSettings();
  AlarmState alarmState = const AlarmState();
  List<SleepSession> sessions = [];
  SleepSession? active;
  bool serviceRunning = false;

  /// Data live dari service.
  double liveActivity = 0;
  final List<double> liveMinutes = [];

  /// Dipanggil saat alarm harus ditampilkan (di-set oleh app shell).
  VoidCallback? onAlarmRinging;

  Timer? _ticker;
  final Map<String, SleepReport> _reportCache = {};

  Future<void> init() async {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    await refresh();
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => checkAlarm());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    super.dispose();
  }

  void _onTaskData(Object data) {
    if (data is! Map) return;
    switch (data['type']) {
      case 'live':
        liveActivity = (data['activity'] as num).toDouble();
        notifyListeners();
      case 'minute':
        liveMinutes.add((data['activity'] as num).toDouble());
        if (liveMinutes.length > 120) liveMinutes.removeAt(0);
        liveActivity = 0;
        notifyListeners();
      case 'alarm':
        checkAlarm();
    }
  }

  Future<void> refresh() async {
    alarm = await Storage.loadAlarm();
    alarmState = await Storage.loadAlarmState();
    sessions = await Storage.loadSessions();
    active = sessions.where((s) => s.isActive).firstOrNull;
    serviceRunning = await SleepTrackingController.isRunning;
    if (active != null && liveMinutes.isEmpty) {
      final samples = await Storage.loadSamples(active!.id);
      liveMinutes.addAll(samples.reversed.take(120).toList().reversed.map((e) => e.activity));
    }
    notifyListeners();
  }

  // ---------------- Alarm ----------------

  Future<void> saveAlarm(AlarmSettings s) async {
    alarm = s;
    await Storage.saveAlarm(s);
    if (s.enabled) {
      final target = SmartAlarmLogic.nextAlarmTime(DateTime.now(), s.hour, s.minute);
      await _scheduleTarget(target, snooze: false);
    } else {
      await NotificationService.cancelAlarms();
      alarmState = const AlarmState();
      await Storage.saveAlarmState(alarmState);
    }
    // Perbarui target alarm pada sesi aktif.
    if (active != null) {
      active!.alarmTarget = s.enabled ? alarmState.nextTarget : null;
      await Storage.upsertSession(active!);
    }
    notifyListeners();
  }

  Future<void> _scheduleTarget(DateTime target, {required bool snooze}) async {
    alarmState = AlarmState(
      nextTarget: target,
      isSnooze: snooze,
      lastFiredTarget: alarmState.lastFiredTarget,
    );
    await Storage.saveAlarmState(alarmState);
    await NotificationService.scheduleAlarm(target);
  }

  /// Periksa apakah alarm sedang/seharusnya berbunyi.
  Future<void> checkAlarm() async {
    alarmState = await Storage.loadAlarmState();
    final now = DateTime.now();
    if (!alarmState.ringing &&
        alarm.enabled &&
        alarmState.nextTarget != null &&
        !alarmState.alreadyFired &&
        !now.isBefore(alarmState.nextTarget!)) {
      // Fallback di sisi UI: alarm keras jika service tidak berjalan.
      alarmState = alarmState.fired(smart: false, at: now);
      await Storage.saveAlarmState(alarmState);
    }
    if (alarmState.ringing) {
      onAlarmRinging?.call();
    }
    notifyListeners();
  }

  Future<void> snooze() async {
    await NotificationService.cancelAlarms();
    final target = DateTime.now().add(Duration(minutes: alarm.snoozeMinutes));
    alarmState = AlarmState(nextTarget: target, isSnooze: true);
    await Storage.saveAlarmState(alarmState);
    await NotificationService.scheduleAlarm(target);
    notifyListeners();
  }

  /// Matikan alarm. Mengembalikan sesi yang selesai (jika sedang merekam).
  Future<SleepSession?> dismissAlarm() async {
    await NotificationService.cancelAlarms();
    final fired = alarmState;
    if (alarm.enabled) {
      final next = SmartAlarmLogic.nextAlarmTime(
          DateTime.now().add(const Duration(minutes: 1)), alarm.hour, alarm.minute);
      alarmState = AlarmState(nextTarget: next, lastFiredTarget: fired.lastFiredTarget);
      await Storage.saveAlarmState(alarmState);
      await NotificationService.scheduleAlarm(next);
    } else {
      alarmState = const AlarmState();
      await Storage.saveAlarmState(alarmState);
    }
    SleepSession? done;
    if (active != null) {
      if (active!.alarmFiredAt == null) {
        active!
          ..alarmFiredAt = fired.firedAt ?? DateTime.now()
          ..smartWakeTriggered = fired.smart;
        await Storage.upsertSession(active!);
      }
      done = await stopTracking();
    }
    await refresh();
    return done;
  }

  // ---------------- Tracking ----------------

  Future<void> startTracking() async {
    liveMinutes.clear();
    active = await SleepTrackingController.start();
    serviceRunning = true;
    await refresh();
  }

  Future<SleepSession?> stopTracking() async {
    final s = await SleepTrackingController.stop();
    active = null;
    serviceRunning = false;
    liveMinutes.clear();
    if (s != null) _reportCache.remove(s.id);
    await refresh();
    return s;
  }

  // ---------------- Laporan ----------------

  Future<SleepReport> reportFor(SleepSession s) async {
    if (!s.isActive && _reportCache.containsKey(s.id)) return _reportCache[s.id]!;
    final samples = await Storage.loadSamples(s.id);
    final r = SleepAnalyzer.analyze(
      start: s.start,
      end: s.end ?? DateTime.now(),
      samples: samples,
    );
    if (!s.isActive) _reportCache[s.id] = r;
    return r;
  }

  Future<void> saveJournal(SleepSession s, int mood, String note) async {
    s
      ..moodRating = mood
      ..note = note.trim().isEmpty ? null : note.trim();
    await Storage.upsertSession(s);
    await refresh();
  }

  Future<void> deleteSession(SleepSession s) async {
    _reportCache.remove(s.id);
    await Storage.deleteSession(s.id);
    await refresh();
  }

  /// Buat 7 malam data contoh untuk demo / pengujian laporan.
  Future<void> generateDemo() async {
    final now = DateTime.now();
    for (var d = 7; d >= 1; d--) {
      final day = DateTime(now.year, now.month, now.day - d);
      final start = day.add(Duration(hours: 22, minutes: 10 + d * 7 % 50));
      final minutes = 360 + (d * 37) % 150;
      final latency = 8 + (d * 11) % 30;
      final wake = d.isEven ? [180 + d * 5] : <int>[];
      final samples = DemoDataGenerator.generate(
          start: start, minutes: minutes, latency: latency, seed: d, wakeUps: wake);
      final s = SleepSession(
        id: 'demo_${start.millisecondsSinceEpoch}',
        start: start,
        end: start.add(Duration(minutes: minutes)),
        isDemo: true,
        moodRating: 2 + d % 4,
      );
      await Storage.writeSamples(s.id, samples);
      await Storage.upsertSession(s);
    }
    await refresh();
  }

  Future<void> clearAll() async {
    if (active != null) await stopTracking();
    await NotificationService.cancelAlarms();
    await Storage.clearAll();
    _reportCache.clear();
    await refresh();
  }

  List<SleepSession> get completed => sessions.where((s) => !s.isActive).toList();
}
