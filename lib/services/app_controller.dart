import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/demo_data.dart';
import '../core/sleep_analyzer.dart';
import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import 'health_sync_service.dart';
import 'notification_service.dart';
import 'sleep_tracking_service.dart';
import 'sound_service.dart';
import 'storage.dart';
import 'supabase_service.dart';

/// State global aplikasi Ninabumi (UI isolate).
/// Menggabungkan penyimpanan lokal (offline-first & foreground service),
/// Supabase Cloud (Auth Verifikasi Email + Database per akun), dan
/// Android Health Connect (Sinkronisasi Smartwatch).
class AppController extends ChangeNotifier {
  AppController._();
  static final AppController instance = AppController._();

  UserProfile profile = const UserProfile();
  AlarmSettings alarm = const AlarmSettings();
  AlarmState alarmState = const AlarmState();
  List<SleepSession> sessions = [];
  SleepSession? active;
  bool serviceRunning = false;
  bool syncingSmartwatch = false;
  bool syncingCloud = false;
  DateTime? lastSmartwatchSync;
  String? lastSyncDevice;

  /// Data live dari foreground service.
  double liveActivity = 0;
  final List<double> liveMinutes = [];

  /// Dipanggil saat alarm harus ditampilkan (di-set oleh app shell).
  VoidCallback? onAlarmRinging;

  Timer? _ticker;
  StreamSubscription<AuthState>? _authSub;
  final Map<String, SleepReport> _reportCache = {};

  bool get isAuthenticated => SupabaseService.instance.isLoggedIn;
  bool get isGuest => !isAuthenticated && profile.isGuest;
  bool get canAccessApp =>
      isAuthenticated || profile.isGuest || profile.onboardingCompleted;

  Future<void> init() async {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    await SoundService.instance.init();
    await refresh();

    // Pantau perubahan status login (termasuk deep link verifikasi email dari Gmail)
    _authSub?.cancel();
    _authSub = SupabaseService.instance.authStateChanges?.listen((event) async {
      if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.tokenRefreshed ||
          event.event == AuthChangeEvent.userUpdated) {
        await SupabaseService.instance.clearGuestMode();
        await syncFromCloud();
      } else if (event.event == AuthChangeEvent.signedOut) {
        await refresh();
      }
    });

    if (isAuthenticated) {
      await syncFromCloud();
    } else if (await SupabaseService.instance.isGuestMode()) {
      if (!profile.isGuest || !profile.onboardingCompleted) {
        profile = profile.copyWith(
          name: 'Tamu Ninabumi',
          email: 'mode.tamu@ninabumi.id',
          isGuest: true,
          onboardingCompleted: true,
        );
        await Storage.saveProfile(profile);
        notifyListeners();
      }
    }

    _ensureAlarmTargetScheduled();
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => checkAlarm());
  }

  Future<void> _ensureAlarmTargetScheduled() async {
    if (alarm.enabled && alarmState.nextTarget == null) {
      final target = SmartAlarmLogic.nextAlarmTime(
          DateTime.now(), alarm.hour, alarm.minute);
      await _scheduleTarget(target, snooze: false);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _authSub?.cancel();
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

  // ---------------- Auth, Mode Tamu & Sinkronisasi Supabase ----------------

  Future<void> enterGuestMode() async {
    await SupabaseService.instance.enterGuestMode();
    profile = profile.copyWith(
      name: 'Tamu Ninabumi',
      email: 'mode.tamu@ninabumi.id',
      isGuest: true,
      onboardingCompleted: true,
    );
    await Storage.saveProfile(profile);
    // Sediakan data pratinjau agar tamu bisa melihat contoh arsitektur tidur
    if (completed.isEmpty) {
      await generateDemo();
    } else {
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await SoundService.instance.stop();
    await SupabaseService.instance.signOut();
    await Storage.clearSessions();
    sessions = [];
    active = null;
    lastSmartwatchSync = null;
    lastSyncDevice = null;
    profile = const UserProfile(
      isGuest: false,
      onboardingCompleted: false,
    );
    await Storage.saveProfile(profile);
    _reportCache.clear();
    notifyListeners();
  }

  /// Tarik profil & riwayat tidur milik akun user dari Supabase Cloud,
  /// serta bersihkan data dummy Mode Tamu agar akun user 100% murni.
  Future<void> syncFromCloud() async {
    if (!isAuthenticated) return;
    syncingCloud = true;
    notifyListeners();
    try {
      await SupabaseService.instance.clearGuestMode();
      await Storage.removeDemoSessions();

      final cloudProfile = await SupabaseService.instance.fetchProfile(profile);
      if (cloudProfile != null) {
        profile = cloudProfile;
        await Storage.saveProfile(profile);
        await SupabaseService.instance.syncProfile(profile);
      }

      final cloudSessions =
          await SupabaseService.instance.fetchUserSleepSessions();
      final cloudIds = cloudSessions.map((e) => e.id).toSet();

      // Unggah sesi asli lokal (non-demo, sudah selesai) yang belum ada di cloud
      final localReal = (await Storage.loadSessions())
          .where((s) => !s.isDemo && !s.isActive && !cloudIds.contains(s.id))
          .toList();
      for (final ls in localReal) {
        final rep = await reportFor(ls);
        await SupabaseService.instance.upsertSleepSession(ls, rep);
      }

      for (final cs in cloudSessions) {
        await Storage.upsertSession(cs);
      }
      _reportCache.clear();
      await refresh();
    } finally {
      syncingCloud = false;
      notifyListeners();
    }
  }

  /// Cari sesi tidur non-demo yang beririsan waktunya (>= 30 menit) di malam yang sama,
  /// agar data Sensor HP, Smartwatch, dan Jurnal Pagi saling melengkapi (Fusi Hybrid).
  Future<SleepSession?> _findOverlappingSession(
      DateTime start, DateTime end) async {
    final all = await Storage.loadSessions();
    for (final s in all) {
      if (s.isActive || s.isDemo || s.end == null) continue;
      final overlapStart = start.isAfter(s.start) ? start : s.start;
      final overlapEnd = end.isBefore(s.end!) ? end : s.end!;
      final overlapMins = overlapEnd.difference(overlapStart).inMinutes;
      if (overlapMins >= 30) return s;
    }
    return null;
  }

  /// Sinkronkan data tidur murni (REM, Deep, Light, Awake + HR) dari Smartwatch
  /// via Android Health Connect. Jika malam itu pengguna juga merekam dengan
  /// Sensor HP atau mengisi Jurnal Pagi, keduanya digabungkan (Fusi Hybrid).
  Future<HealthSyncResult> syncSmartwatch() async {
    if (isGuest) {
      return const HealthSyncResult(
        success: false,
        message:
            'Sinkronisasi Smartwatch memerlukan akun email terverifikasi agar data tersimpan ke akun pribadi Anda.',
      );
    }
    syncingSmartwatch = true;
    notifyListeners();
    try {
      final res = await HealthSyncService.instance.fetchLatestSleepSession();
      if (res.success && res.summary != null) {
        final sum = res.summary!;
        final matched =
            await _findOverlappingSession(sum.startTime, sum.endTime);

        SleepSession targetSession;
        String fusionNote = res.message;
        if (matched != null) {
          final wasSensor = !matched.isManualEntry;
          final mergedTags = <String>{
            ...matched.tags,
            'Smartwatch: ${sum.sourceDevice}',
            if (wasSensor) 'Fusi Sensor HP + Smartwatch',
          }.toList();

          targetSession = matched
            ..start = sum.startTime
            ..end = sum.endTime
            ..syncedStages = sum.stages
            ..avgHeartRateBpm = sum.avgHeartRateBpm ?? matched.avgHeartRateBpm
            ..minHeartRateBpm = sum.minHeartRateBpm ?? matched.minHeartRateBpm
            ..isManualEntry = false
            ..sourceDevice = wasSensor
                ? '${sum.sourceDevice} + Sensor HP'
                : '${sum.sourceDevice} + Jurnal Pagi'
            ..tags = mergedTags;

          fusionNote = wasSensor
              ? 'Fusi Hybrid berhasil! Tahap REM/Deep dari ${sum.sourceDevice} digabungkan dengan rekaman Sensor HP & Smart Alarm Anda.'
              : 'Tahap REM/Deep dari ${sum.sourceDevice} berhasil melengkapi catatan Jurnal Pagi Anda!';
        } else {
          targetSession = sum.toSleepSession();
        }

        await Storage.upsertSession(targetSession);
        _reportCache.remove(targetSession.id);
        final report = await reportFor(targetSession);
        await SupabaseService.instance
            .upsertSleepSession(targetSession, report);
        lastSmartwatchSync = DateTime.now();
        lastSyncDevice = sum.sourceDevice;
        await refresh();
        return HealthSyncResult(
          success: true,
          message: fusionNote,
          summary: sum,
        );
      }
      return res;
    } finally {
      syncingSmartwatch = false;
      notifyListeners();
    }
  }

  // ---------------- Profil, Onboarding & Gamifikasi ----------------

  Future<void> updateProfile(UserProfile next) async {
    profile = next;
    await Storage.saveProfile(profile);
    _reportCache.clear();
    if (isAuthenticated) {
      await SupabaseService.instance.syncProfile(profile);
    }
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

    if (isGuest) {
      await SupabaseService.instance.enterGuestMode();
    }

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
    if (isAuthenticated) {
      await SupabaseService.instance.syncProfile(profile);
    }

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
    if (isAuthenticated) {
      await SupabaseService.instance.syncProfile(profile);
    }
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
    if (isAuthenticated) {
      await SupabaseService.instance.syncProfile(profile);
    }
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
    final bedDt =
        DateTime(2026, 1, 1, profile.bedtimeHour, profile.bedtimeMinute);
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
    if (s != null) {
      _reportCache.remove(s.id);
      if (isAuthenticated) {
        final r = await reportFor(s);
        await SupabaseService.instance.upsertSleepSession(s, r);
      }
    }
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
    final existing = existingId != null
        ? await Storage.getSession(existingId)
        : await _findOverlappingSession(sleepTime, actualEnd);
    if (existing != null) {
      // Jika malam tersebut sudah ada rekaman Sensor HP / Smartwatch, lengkapi
      // catatan subjektif (mood, rating, energi, note) tanpa menghapus data sensor!
      final keepSensorWindow = !existing.isManualEntry;
      session = existing
        ..start = keepSensorWindow ? existing.start : sleepTime
        ..end = keepSensorWindow ? (existing.end ?? actualEnd) : actualEnd
        ..qualityRating = qualityRating
        ..mood = mood
        ..moodRating = qualityRating
        ..energyLevel = energyLevel
        ..manualAwakenings = awakenings
        ..tags = <String>{...existing.tags, ...tags}.toList()
        ..note = note.trim().isEmpty ? existing.note : note.trim();
      _reportCache.remove(existing.id);
    } else {
      session = SleepSession(
        id: 'diary_${DateTime.now().millisecondsSinceEpoch}',
        start: sleepTime,
        end: actualEnd,
        sourceDevice: 'Jurnal Tidur Manual',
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
    if (isAuthenticated) {
      final report = await reportFor(session);
      await SupabaseService.instance.upsertSleepSession(session, report);
    }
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
    if (isAuthenticated) {
      final report = await reportFor(s);
      await SupabaseService.instance.upsertSleepSession(s, report);
    }
    await completeMission('morning_diary', xpReward: 10);
    await refresh();
  }

  Future<void> deleteSession(SleepSession s) async {
    _reportCache.remove(s.id);
    await Storage.deleteSession(s.id);
    if (isAuthenticated) {
      await SupabaseService.instance.deleteSleepSession(s.id);
    }
    await refresh();
  }

  Future<File> exportCsv() => Storage.exportSessionsCsv(sessions);

  /// Buat 7 malam data contoh realistis untuk demo / Mode Tamu.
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
        sourceDevice: 'Pratinjau Simulasi',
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
    await SupabaseService.instance.signOut();
    await Storage.clearAll();
    _reportCache.clear();
    await refresh();
  }

  List<SleepSession> get completed =>
      sessions.where((s) => !s.isActive).toList();
}
