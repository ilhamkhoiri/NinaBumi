import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../core/demo_data.dart';
import '../core/sleep_analyzer.dart';
import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import 'notification_service.dart';
import 'sleep_tracking_service.dart';
import 'sound_service.dart';
import 'storage.dart';

/// State global aplikasi Ninabumi (UI isolate).
class AppController extends ChangeNotifier {
  AppController._();
  static final AppController instance = AppController._();

  UserProfile profile = const UserProfile();
  AlarmSettings alarm = const AlarmSettings();
  AlarmState alarmState = const AlarmState();
  List<SleepSession> sessions = [];
  SleepSession? active;
  bool serviceRunning = false;

  /// Data live dari foreground service.
  double liveActivity = 0;
  final List<double> liveMinutes = [];

  /// Dipanggil saat alarm harus ditampilkan (di-set oleh app shell).
  VoidCallback? onAlarmRinging;

  Timer? _ticker;
  final Map<String, SleepReport> _reportCache = {};

  Future<void> init() async {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    await SoundService.instance.init();
    await refresh();
    _ensureAlarmTargetScheduled();
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => checkAlarm());
  }

  Future<void> _ensureAlarmTargetScheduled() async {
    if (alarm.enabled && alarmState.nextTarget == null) {
      final target =
          SmartAlarmLogic.nextAlarmTime(DateTime.now(), alarm.hour, alarm.minute);
      await _scheduleTarget(target, snooze: false);
    }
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
    profile = await Storage.loadProfile();
    _resetDailyMissionsIfNewDay();
    alarm = await Storage.loadAlarm();
    alarmState = await Storage.loadAlarmState();
    sessions = await Storage.loadSessions();
    active = sessions.where((s) => s.isActive).firstOrNull;
    serviceRunning = await SleepTrackingController.isRunning;
    if (active != null && liveMinutes.isEmpty) {
      final samples = await Storage.loadSamples(active!.id);
      liveMinutes.addAll(
        samples.reversed.take(120).toList().reversed.map((e) => e.activity),
      );
    }
    notifyListeners();
  }

  String _todayKey([DateTime? d]) {
    final t = d ?? DateTime.now();
    return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }

  void _resetDailyMissionsIfNewDay() {
    final today = _todayKey();
    if (profile.lastMissionDate != today &&
        profile.completedMissionsToday.isNotEmpty) {
      profile = profile.copyWith(
        completedMissionsToday: const [],
        lastMissionDate: today,
      );
      Storage.saveProfile(profile);
    }
  }

  // ---------------- Profil, Onboarding & Gamifikasi ----------------

  Future<void> updateProfile(UserProfile next) async {
    profile = next;
    await Storage.saveProfile(profile);
    _reportCache.clear();
    notifyListeners();
  }

  Future<void> completeOnboarding({
    required String name,
    String? email,
    bool isGuest = false,
    required List<String> goals,
    required String category,
    required int bedtimeHour,
    required int bedtimeMinute,
    required int wakeHour,
    required int wakeMinute,
    required String favoriteSound,
    required WakeMissionType missionType,
    required bool windDownEnabled,
    required bool smartWakeEnabled,
  }) async {
    final bedDt = DateTime(2026, 1, 1, bedtimeHour, bedtimeMinute);
    final wakeDt = DateTime(2026, 1, 1, wakeHour, wakeMinute);
    final targetMins =
        SleepAnalyzer.calculateCrossMidnightDurationMinutes(bedDt, wakeDt);

    profile = profile.copyWith(
      name: name.trim().isEmpty ? 'Sahabat Bumi' : name.trim(),
      email: email ?? profile.email,
      isGuest: isGuest,
      onboardingCompleted: true,
      wellnessGoals: goals,
      userCategory: category,
      bedtimeHour: bedtimeHour,
      bedtimeMinute: bedtimeMinute,
      wakeHour: wakeHour,
      wakeMinute: wakeMinute,
      targetDurationMinutes: targetMins.clamp(240, 720),
      favoriteSound: favoriteSound,
      windDownEnabled: windDownEnabled,
      totalXp: profile.totalXp + 100,
      currentStreak: math.max(1, profile.currentStreak),
      longestStreak: math.max(1, profile.longestStreak),
    );
    await Storage.saveProfile(profile);

    await saveAlarm(
      alarm.copyWith(
        enabled: true,
        hour: wakeHour,
        minute: wakeMinute,
        smartWindowMinutes: smartWakeEnabled ? 20 : 0,
        missionType: missionType,
      ),
    );
    notifyListeners();
  }

  /// Tandai misi harian selesai & berikan XP tanpa duplikasi (PRD Acceptance Criteria).
  Future<int> completeMission(String missionId, {int xpReward = 15}) async {
    final today = _todayKey();
    final list = profile.lastMissionDate == today
        ? List<String>.from(profile.completedMissionsToday)
        : <String>[];
    if (list.contains(missionId)) return 0;

    list.add(missionId);
    profile = profile.copyWith(
      completedMissionsToday: list,
      lastMissionDate: today,
      totalXp: profile.totalXp + xpReward,
    );
    await Storage.saveProfile(profile);
    notifyListeners();
    return xpReward;
  }

  Future<void> awardXp(int xp, {bool incrementStreak = false}) async {
    var streak = profile.currentStreak;
    var longest = profile.longestStreak;
    if (incrementStreak) {
      streak += 1;
      if (streak > longest) longest = streak;
    }
    profile = profile.copyWith(
      totalXp: profile.totalXp + xp,
      currentStreak: streak,
      longestStreak: longest,
    );
    await Storage.saveProfile(profile);
    notifyListeners();
  }

  bool isMissionDoneToday(String missionId) {
    if (profile.lastMissionDate != _todayKey()) return false;
    return profile.completedMissionsToday.contains(missionId);
  }

  // ---------------- Alarm ----------------

  Future<void> saveAlarm(AlarmSettings s) async {
    alarm = s;
    await Storage.saveAlarm(s);
    // Sinkronkan jam bangun profil
    final bedDt = DateTime(2026, 1, 1, profile.bedtimeHour, profile.bedtimeMinute);
    final wakeDt = DateTime(2026, 1, 1, s.hour, s.minute);
    final targetMins =
        SleepAnalyzer.calculateCrossMidnightDurationMinutes(bedDt, wakeDt);
    profile = profile.copyWith(
      wakeHour: s.hour,
      wakeMinute: s.minute,
      targetDurationMinutes: targetMins.clamp(240, 720),
    );
    await Storage.saveProfile(profile);

    if (s.enabled) {
      final target =
          SmartAlarmLogic.nextAlarmTime(DateTime.now(), s.hour, s.minute);
      await _scheduleTarget(target, snooze: false);
    } else {
      await NotificationService.cancelAlarms();
      alarmState = const AlarmState();
      await Storage.saveAlarmState(alarmState);
    }
    if (active != null) {
      active!.alarmTarget = s.enabled ? alarmState.nextTarget : null;
      await Storage.upsertSession(active!);
    }
    notifyListeners();
  }

  Future<void> _scheduleTarget(DateTime target,
      {required bool snooze, int snoozeCount = 0}) async {
    alarmState = AlarmState(
      nextTarget: target,
      isSnooze: snooze,
      snoozeCount: snoozeCount,
      lastFiredTarget: alarmState.lastFiredTarget,
    );
    await Storage.saveAlarmState(alarmState);
    await NotificationService.scheduleAlarm(target);
  }

  /// Picu simulasi alarm sekarang (untuk tombol "Uji Suara & Coba Misi Bangun").
  Future<void> triggerTestMissionNow() async {
    final now = DateTime.now();
    alarmState = AlarmState(
      nextTarget: now,
      ringing: true,
      smart: true,
      firedAt: now,
      lastFiredTarget: now,
    );
    await Storage.saveAlarmState(alarmState);
    onAlarmRinging?.call();
    notifyListeners();
  }

  Future<void> checkAlarm() async {
    alarmState = await Storage.loadAlarmState();
    final now = DateTime.now();
    if (!alarmState.ringing &&
        alarm.enabled &&
        alarmState.nextTarget != null &&
        !alarmState.alreadyFired &&
        !now.isBefore(alarmState.nextTarget!)) {
      alarmState = alarmState.fired(smart: false, at: now);
      await Storage.saveAlarmState(alarmState);
    }
    if (alarmState.ringing) {
      onAlarmRinging?.call();
    }
    notifyListeners();
  }

  bool get canSnooze => alarmState.snoozeCount < alarm.maxSnoozeCount;

  Future<void> snooze() async {
    await NotificationService.cancelAlarms();
    final target = DateTime.now().add(Duration(minutes: alarm.snoozeMinutes));
    alarmState = AlarmState(
      nextTarget: target,
      isSnooze: true,
      snoozeCount: alarmState.snoozeCount + 1,
    );
    await Storage.saveAlarmState(alarmState);
    await NotificationService.scheduleAlarm(target);
    notifyListeners();
  }

  Future<SleepSession?> dismissAlarm({bool fromMission = false}) async {
    await NotificationService.cancelAlarms();
    final fired = alarmState;
    if (alarm.enabled) {
      final next = SmartAlarmLogic.nextAlarmTime(
        DateTime.now().add(const Duration(minutes: 1)),
        alarm.hour,
        alarm.minute,
      );
      alarmState = AlarmState(
        nextTarget: next,
        lastFiredTarget: fired.lastFiredTarget,
      );
      await Storage.saveAlarmState(alarmState);
      await NotificationService.scheduleAlarm(next);
    } else {
      alarmState = const AlarmState();
      await Storage.saveAlarmState(alarmState);
    }

    if (fromMission) {
      await awardXp(25, incrementStreak: !fired.isSnooze);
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

  // ---------------- Perekaman Latar Belakang (Background Service) ----------------

  Future<void> startTracking() async {
    liveMinutes.clear();
    active = await SleepTrackingController.start();
    serviceRunning = true;
    // Cek misi tidur sebelum target (+30m toleransi)
    final now = DateTime.now();
    final dev = SleepAnalyzer.bedtimeDeviationMinutes(
        now, profile.bedtimeHour, profile.bedtimeMinute);
    if (dev <= 45) {
      await completeMission('sleep_on_time', xpReward: 10);
    }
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

  // ---------------- Jurnal Tidur & Laporan ----------------

  Future<SleepReport> reportFor(SleepSession s) async {
    if (!s.isActive && _reportCache.containsKey(s.id)) {
      return _reportCache[s.id]!;
    }
    final samples = await Storage.loadSamples(s.id);
    final r = SleepAnalyzer.analyze(
      start: s.start,
      end: s.end ?? DateTime.now(),
      samples: samples,
      sessionMeta: s,
      profile: profile,
    );
    if (!s.isActive) _reportCache[s.id] = r;
    return r;
  }

  Future<SleepSession> saveManualDiaryEntry({
    String? existingId,
    required DateTime sleepTime,
    required DateTime wakeTime,
    required int qualityRating,
    required MorningMood mood,
    required int energyLevel,
    required int awakenings,
    required List<String> tags,
    required String note,
  }) async {
    DateTime actualEnd = wakeTime;
    if (!actualEnd.isAfter(sleepTime)) {
      actualEnd = actualEnd.add(const Duration(days: 1));
    }

    SleepSession session;
    final existing =
        existingId == null ? null : await Storage.getSession(existingId);
    if (existing != null) {
      session = existing
        ..start = sleepTime
        ..end = actualEnd
        ..qualityRating = qualityRating
        ..mood = mood
        ..moodRating = qualityRating
        ..energyLevel = energyLevel
        ..manualAwakenings = awakenings
        ..tags = tags
        ..note = note.trim().isEmpty ? null : note.trim();
      _reportCache.remove(existing.id);
    } else {
      session = SleepSession(
        id: 'diary_${DateTime.now().millisecondsSinceEpoch}',
        start: sleepTime,
        end: actualEnd,
        qualityRating: qualityRating,
        mood: mood,
        moodRating: qualityRating,
        energyLevel: energyLevel,
        manualAwakenings: awakenings,
        tags: tags,
        note: note.trim().isEmpty ? null : note.trim(),
        isManualEntry: true,
      );
    }

    await Storage.upsertSession(session);
    final gained = await completeMission('morning_diary', xpReward: 20);
    if (gained > 0) {
      await awardXp(0, incrementStreak: true);
    }
    await refresh();
    return session;
  }

  Future<void> saveJournal(SleepSession s, int mood, String note) async {
    s
      ..moodRating = mood
      ..qualityRating = mood
      ..note = note.trim().isEmpty ? null : note.trim();
    _reportCache.remove(s.id);
    await Storage.upsertSession(s);
    await completeMission('morning_diary', xpReward: 10);
    await refresh();
  }

  Future<void> deleteSession(SleepSession s) async {
    _reportCache.remove(s.id);
    await Storage.deleteSession(s.id);
    await refresh();
  }

  Future<File> exportCsv() => Storage.exportSessionsCsv(sessions);

  /// Buat 7 malam data contoh realistis untuk demo & pengujian laporan.
  Future<void> generateDemo() async {
    final now = DateTime.now();
    const demoNotes = [
      'Tidur pulas setelah latihan pernapasan 4-7-8.',
      'Suasana malam cukup hening dengan suara hujan pinus.',
      'Tubuh terasa ringan, bangun tepat di fase tidur ringan.',
      'Kopi jam 5 sore membuat sedikit terlambat mengantuk.',
      'Membaca buku 15 menit sebelum tidur, ruangan sejuk 22°C.',
      'Mendengarkan Deru Ombak Pantai Selatan, nyenyak penuh.',
      'Bangun segar tanpa alarm tunda, siap kuliah pagi.',
    ];
    const demoTags = [
      ['Audio Hujan Rintik', 'Suhu kamar dingin'],
      ['Deru Ombak', 'Membaca Buku'],
      ['Binaural 432Hz', 'Kamar Gelap Total'],
      ['Kafein Sore', 'Suara bising'],
      ['Audio Hujan Rintik', 'Bebas Gadget'],
      ['Senandung Bumi', 'Suhu kamar dingin'],
      ['Latihan Napas 4-7-8', 'Kamar Gelap Total'],
    ];

    for (var d = 7; d >= 1; d--) {
      final day = DateTime(now.year, now.month, now.day - d);
      final isFridayLag = d == 3;
      final start = isFridayLag
          ? day.add(const Duration(hours: 24, minutes: 35))
          : day.add(Duration(hours: 22, minutes: 40 + (d * 9) % 35));
      final minutes = isFridayLag ? 365 : 435 + (d * 19) % 60;
      final latency = isFridayLag ? 28 : 9 + (d * 5) % 14;
      final wake = isFridayLag
          ? [140, 260]
          : (d.isEven ? [210 + d * 4] : <int>[]);
      final samples = DemoDataGenerator.generate(
        start: start,
        minutes: minutes,
        latency: latency,
        seed: d + 10,
        wakeUps: wake,
      );
      final idx = (7 - d) % demoNotes.length;
      final s = SleepSession(
        id: 'demo_${start.millisecondsSinceEpoch}',
        start: start,
        end: start.add(Duration(minutes: minutes)),
        isDemo: true,
        smartWakeTriggered: !isFridayLag && d.isOdd,
        qualityRating: isFridayLag ? 3 : (4 + (d % 2)),
        mood: isFridayLag
            ? MorningMood.tired
            : (d.isEven ? MorningMood.energetic : MorningMood.calm),
        moodRating: isFridayLag ? 3 : (4 + (d % 2)),
        energyLevel: isFridayLag ? 55 : 80 + (d * 3) % 16,
        manualAwakenings: wake.length,
        tags: demoTags[idx],
        note: demoNotes[idx],
      );
      await Storage.writeSamples(s.id, samples);
      await Storage.upsertSession(s);
    }
    profile = profile.copyWith(
      currentStreak: math.max(7, profile.currentStreak),
      longestStreak: math.max(14, profile.longestStreak),
      totalXp: math.max(1240, profile.totalXp),
    );
    await Storage.saveProfile(profile);
    _reportCache.clear();
    await refresh();
  }

  Future<void> clearAll() async {
    if (active != null) await stopTracking();
    await NotificationService.cancelAlarms();
    await Storage.clearAll();
    _reportCache.clear();
    await refresh();
  }

  List<SleepSession> get completed =>
      sessions.where((s) => !s.isActive).toList();
}
