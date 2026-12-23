/// Model data inti aplikasi Ninabumi (Nocturne Serenity & AI Sleep Care).
library;

/// Satu sampel aktivitas per menit hasil rekaman sensor gerak di latar belakang.
class SleepSample {
  final DateTime time;
  final double activity;

  const SleepSample(this.time, this.activity);

  String toLine() =>
      '${time.millisecondsSinceEpoch},${activity.toStringAsFixed(3)}';

  static SleepSample? fromLine(String line) {
    final parts = line.trim().split(',');
    if (parts.length < 2) return null;
    final ms = int.tryParse(parts[0]);
    final act = double.tryParse(parts[1]);
    if (ms == null || act == null) return null;
    return SleepSample(DateTime.fromMillisecondsSinceEpoch(ms), act);
  }
}

/// Tahapan tidur hasil estimasi aktigrafi.
enum SleepStage { awake, light, deep, rem }

extension SleepStageLabel on SleepStage {
  String get label => switch (this) {
        SleepStage.awake => 'Terjaga',
        SleepStage.light => 'Ringan',
        SleepStage.deep => 'Nyenyak',
        SleepStage.rem => 'REM',
      };
}

/// Jenis misi bangun pagi (Wake-Up Mission).
enum WakeMissionType { none, math, memory, steps }

extension WakeMissionInfo on WakeMissionType {
  String get title => switch (this) {
        WakeMissionType.none => 'Alarm Lembut',
        WakeMissionType.math => 'Matematika',
        WakeMissionType.memory => 'Pola Memori',
        WakeMissionType.steps => '20 Langkah',
      };

  String get subtitle => switch (this) {
        WakeMissionType.none => 'Tanpa tantangan',
        WakeMissionType.math => '3 Soal Santai',
        WakeMissionType.memory => '5 Urutan Warna',
        WakeMissionType.steps => 'Tinggalkan Kasur',
      };
}

/// Mood pagi hari untuk Sleep Diary.
enum MorningMood { energetic, calm, sleepy, tired, anxious }

extension MorningMoodInfo on MorningMood {
  String get title => switch (this) {
        MorningMood.energetic => 'Segar & Aktif',
        MorningMood.calm => 'Tenang',
        MorningMood.sleepy => 'Mengantuk',
        MorningMood.tired => 'Lelah',
        MorningMood.anxious => 'Cemas & Gelisah',
      };

  String get subtitle => switch (this) {
        MorningMood.energetic => 'Berenergi',
        MorningMood.calm => 'Rileks',
        MorningMood.sleepy => 'Butuh Kopi',
        MorningMood.tired => 'Badan Pegal',
        MorningMood.anxious => 'Pikiran Masih Ramai',
      };

  String get emoji => switch (this) {
        MorningMood.energetic => '⚡',
        MorningMood.calm => '😊',
        MorningMood.sleepy => '🥱',
        MorningMood.tired => '😣',
        MorningMood.anxious => '🌧️',
      };
}

/// Profil pengguna, preferensi sirkadian, dan gamifikasi (XP, Level, Streak).
class UserProfile {
  final String name;
  final String email;
  final bool isGuest;
  final bool onboardingCompleted;
  final int bedtimeHour;
  final int bedtimeMinute;
  final int wakeHour;
  final int wakeMinute;
  final int targetDurationMinutes;
  final List<String> wellnessGoals;
  final String userCategory;
  final String favoriteSound;
  final int defaultSleepTimerMinutes;
  final bool autoPlayAtBedtime;
  final bool windDownEnabled;
  final int windDownMinutes;
  final bool morningJournalReminder;
  final bool streakAlertEnabled;
  final int totalXp;
  final int currentStreak;
  final int longestStreak;
  final List<String> completedMissionsToday;
  final String? lastMissionDate;

  const UserProfile({
    this.name = 'Amanda Clarissa',
    this.email = 'amanda.clarissa@ninabumi.id',
    this.isGuest = false,
    this.onboardingCompleted = false,
    this.bedtimeHour = 23,
    this.bedtimeMinute = 0,
    this.wakeHour = 7,
    this.wakeMinute = 0,
    this.targetDurationMinutes = 480,
    this.wellnessGoals = const [
      'Membangun Waktu Tidur Konsisten',
      'Mudah Terlelap & Rileks',
    ],
    this.userCategory = 'Mahasiswa / Pelajar',
    this.favoriteSound = 'rain',
    this.defaultSleepTimerMinutes = 30,
    this.autoPlayAtBedtime = false,
    this.windDownEnabled = true,
    this.windDownMinutes = 45,
    this.morningJournalReminder = true,
    this.streakAlertEnabled = true,
    this.totalXp = 120,
    this.currentStreak = 1,
    this.longestStreak = 1,
    this.completedMissionsToday = const [],
    this.lastMissionDate,
  });

  int get level => (totalXp ~/ 250) + 1;
  int get xpInCurrentLevel => totalXp % 250;
  int get xpForNextLevel => 250;

  String get levelTitle {
    final lv = level;
    if (lv <= 2) return 'Penjelajah Malam';
    if (lv <= 4) return 'Penjaga Malam';
    if (lv <= 7) return 'Harmoni Bumi';
    return 'Maestro Sirkadian';
  }

  UserProfile copyWith({
    String? name,
    String? email,
    bool? isGuest,
    bool? onboardingCompleted,
    int? bedtimeHour,
    int? bedtimeMinute,
    int? wakeHour,
    int? wakeMinute,
    int? targetDurationMinutes,
    List<String>? wellnessGoals,
    String? userCategory,
    String? favoriteSound,
    int? defaultSleepTimerMinutes,
    bool? autoPlayAtBedtime,
    bool? windDownEnabled,
    int? windDownMinutes,
    bool? morningJournalReminder,
    bool? streakAlertEnabled,
    int? totalXp,
    int? currentStreak,
    int? longestStreak,
    List<String>? completedMissionsToday,
    String? lastMissionDate,
  }) =>
      UserProfile(
        name: name ?? this.name,
        email: email ?? this.email,
        isGuest: isGuest ?? this.isGuest,
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
        bedtimeHour: bedtimeHour ?? this.bedtimeHour,
        bedtimeMinute: bedtimeMinute ?? this.bedtimeMinute,
        wakeHour: wakeHour ?? this.wakeHour,
        wakeMinute: wakeMinute ?? this.wakeMinute,
        targetDurationMinutes:
            targetDurationMinutes ?? this.targetDurationMinutes,
        wellnessGoals: wellnessGoals ?? this.wellnessGoals,
        userCategory: userCategory ?? this.userCategory,
        favoriteSound: favoriteSound ?? this.favoriteSound,
        defaultSleepTimerMinutes:
            defaultSleepTimerMinutes ?? this.defaultSleepTimerMinutes,
        autoPlayAtBedtime: autoPlayAtBedtime ?? this.autoPlayAtBedtime,
        windDownEnabled: windDownEnabled ?? this.windDownEnabled,
        windDownMinutes: windDownMinutes ?? this.windDownMinutes,
        morningJournalReminder:
            morningJournalReminder ?? this.morningJournalReminder,
        streakAlertEnabled: streakAlertEnabled ?? this.streakAlertEnabled,
        totalXp: totalXp ?? this.totalXp,
        currentStreak: currentStreak ?? this.currentStreak,
        longestStreak: longestStreak ?? this.longestStreak,
        completedMissionsToday:
            completedMissionsToday ?? this.completedMissionsToday,
        lastMissionDate: lastMissionDate ?? this.lastMissionDate,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'isGuest': isGuest,
        'onboardingCompleted': onboardingCompleted,
        'bedtimeHour': bedtimeHour,
        'bedtimeMinute': bedtimeMinute,
        'wakeHour': wakeHour,
        'wakeMinute': wakeMinute,
        'targetDurationMinutes': targetDurationMinutes,
        'wellnessGoals': wellnessGoals,
        'userCategory': userCategory,
        'favoriteSound': favoriteSound,
        'defaultSleepTimerMinutes': defaultSleepTimerMinutes,
        'autoPlayAtBedtime': autoPlayAtBedtime,
        'windDownEnabled': windDownEnabled,
        'windDownMinutes': windDownMinutes,
        'morningJournalReminder': morningJournalReminder,
        'streakAlertEnabled': streakAlertEnabled,
        'totalXp': totalXp,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'completedMissionsToday': completedMissionsToday,
        'lastMissionDate': lastMissionDate,
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        name: (j['name'] as String?) ?? 'Amanda Clarissa',
        email: (j['email'] as String?) ?? 'amanda.clarissa@ninabumi.id',
        isGuest: (j['isGuest'] as bool?) ?? false,
        onboardingCompleted: (j['onboardingCompleted'] as bool?) ?? false,
        bedtimeHour: (j['bedtimeHour'] as int?) ?? 23,
        bedtimeMinute: (j['bedtimeMinute'] as int?) ?? 0,
        wakeHour: (j['wakeHour'] as int?) ?? 7,
        wakeMinute: (j['wakeMinute'] as int?) ?? 0,
        targetDurationMinutes: (j['targetDurationMinutes'] as int?) ?? 480,
        wellnessGoals: (j['wellnessGoals'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [
              'Membangun Waktu Tidur Konsisten',
              'Mudah Terlelap & Rileks',
            ],
        userCategory: (j['userCategory'] as String?) ?? 'Mahasiswa / Pelajar',
        favoriteSound: (j['favoriteSound'] as String?) ?? 'rain',
        defaultSleepTimerMinutes: (j['defaultSleepTimerMinutes'] as int?) ?? 30,
        autoPlayAtBedtime: (j['autoPlayAtBedtime'] as bool?) ?? false,
        windDownEnabled: (j['windDownEnabled'] as bool?) ?? true,
        windDownMinutes: (j['windDownMinutes'] as int?) ?? 45,
        morningJournalReminder: (j['morningJournalReminder'] as bool?) ?? true,
        streakAlertEnabled: (j['streakAlertEnabled'] as bool?) ?? true,
        totalXp: (j['totalXp'] as int?) ?? 120,
        currentStreak: (j['currentStreak'] as int?) ?? 1,
        longestStreak: (j['longestStreak'] as int?) ?? 1,
        completedMissionsToday: (j['completedMissionsToday'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        lastMissionDate: j['lastMissionDate'] as String?,
      );
}

/// Blok tahapan tidur asli dari Smartwatch (Health Connect / Supabase).
class SyncedStageBlock {
  final SleepStage stage;
  final DateTime startTime;
  final DateTime endTime;

  const SyncedStageBlock({
    required this.stage,
    required this.startTime,
    required this.endTime,
  });

  int get durationMinutes =>
      endTime.difference(startTime).inMinutes.clamp(0, 1440);

  Map<String, dynamic> toJson() => {
        'stage': stage.name,
        'startTime': startTime.millisecondsSinceEpoch,
        'endTime': endTime.millisecondsSinceEpoch,
      };

  static SleepStage parseStage(String name) => switch (name.toLowerCase()) {
        'deep' => SleepStage.deep,
        'rem' => SleepStage.rem,
        'light' => SleepStage.light,
        _ => SleepStage.awake,
      };

  factory SyncedStageBlock.fromJson(Map<String, dynamic> j) => SyncedStageBlock(
        stage: parseStage((j['stage'] as String?) ?? 'light'),
        startTime: DateTime.fromMillisecondsSinceEpoch(j['startTime'] as int),
        endTime: DateTime.fromMillisecondsSinceEpoch(j['endTime'] as int),
      );
}

/// Metadata sebuah sesi tidur / entri Jurnal Tidur.
class SleepSession {
  final String id;
  DateTime start;
  DateTime? end;

  DateTime? alarmTarget;
  DateTime? alarmFiredAt;
  bool smartWakeTriggered;

  /// Berapa kali service latar dipulihkan oleh sistem / reboot.
  int serviceRestarts;

  /// Penilaian kualitas subjektif (1-5 bintang) dari Jurnal Tidur.
  int? qualityRating;

  /// Mood pagi hari.
  MorningMood? mood;

  /// kompatibilitas penilaian mood 1-5
  int? moodRating;

  /// Tingkat energi pagi (0-100%).
  int? energyLevel;

  /// Jumlah terbangun manual di jurnal (jika entri manual).
  int? manualAwakenings;

  /// Tag faktor/penyebab (mis. "Audio Hujan Rintik", "Suhu kamar dingin").
  List<String> tags;

  String? note;

  /// Sumber perangkat (mis. "Samsung Health", "Mi Fitness", "Ninabumi Sensor").
  String sourceDevice;

  /// Blok tahapan tidur asli dari Smartwatch / Health Connect (opsional).
  List<SyncedStageBlock> syncedStages;

  /// Detak jantung tidur rata-rata & minimum (bpm) dari Smartwatch via Health Connect.
  int? avgHeartRateBpm;
  int? minHeartRateBpm;

  /// Apakah entri berasal dari input jurnal manual (tanpa sensor) atau demo.
  bool isManualEntry;
  bool isDemo;

  SleepSession({
    required this.id,
    required this.start,
    this.end,
    this.alarmTarget,
    this.alarmFiredAt,
    this.smartWakeTriggered = false,
    this.serviceRestarts = 0,
    this.qualityRating,
    this.mood,
    this.moodRating,
    this.energyLevel,
    this.manualAwakenings,
    List<String>? tags,
    this.note,
    this.sourceDevice = 'Ninabumi Sensor',
    List<SyncedStageBlock>? syncedStages,
    this.avgHeartRateBpm,
    this.minHeartRateBpm,
    this.isManualEntry = false,
    this.isDemo = false,
  })  : tags = tags ?? [],
        syncedStages = syncedStages ?? [];

  bool get isActive => end == null;
  bool get isFromSmartwatch => syncedStages.isNotEmpty;

  int get durationMinutes =>
      end == null ? 0 : end!.difference(start).inMinutes.clamp(0, 1440);

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.millisecondsSinceEpoch,
        'end': end?.millisecondsSinceEpoch,
        'alarmTarget': alarmTarget?.millisecondsSinceEpoch,
        'alarmFiredAt': alarmFiredAt?.millisecondsSinceEpoch,
        'smartWakeTriggered': smartWakeTriggered,
        'serviceRestarts': serviceRestarts,
        'qualityRating': qualityRating,
        'mood': mood?.name,
        'moodRating': moodRating,
        'energyLevel': energyLevel,
        'manualAwakenings': manualAwakenings,
        'tags': tags,
        'note': note,
        'sourceDevice': sourceDevice,
        'syncedStages': syncedStages.map((e) => e.toJson()).toList(),
        'avgHeartRateBpm': avgHeartRateBpm,
        'minHeartRateBpm': minHeartRateBpm,
        'isManualEntry': isManualEntry,
        'isDemo': isDemo,
      };

  static DateTime? _dt(dynamic v) =>
      v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

  static MorningMood? _parseMood(String? name) {
    if (name == null) return null;
    for (final m in MorningMood.values) {
      if (m.name == name) return m;
    }
    return null;
  }

  factory SleepSession.fromJson(Map<String, dynamic> j) => SleepSession(
        id: j['id'] as String,
        start: _dt(j['start'])!,
        end: _dt(j['end']),
        alarmTarget: _dt(j['alarmTarget']),
        alarmFiredAt: _dt(j['alarmFiredAt']),
        smartWakeTriggered: (j['smartWakeTriggered'] as bool?) ?? false,
        serviceRestarts: (j['serviceRestarts'] as int?) ?? 0,
        qualityRating: j['qualityRating'] as int?,
        mood: _parseMood(j['mood'] as String?),
        moodRating: j['moodRating'] as int?,
        energyLevel: j['energyLevel'] as int?,
        manualAwakenings: j['manualAwakenings'] as int?,
        tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
        note: j['note'] as String?,
        sourceDevice: (j['sourceDevice'] as String?) ?? 'Ninabumi Sensor',
        syncedStages: (j['syncedStages'] as List?)
                ?.map((e) =>
                    SyncedStageBlock.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [],
        avgHeartRateBpm: j['avgHeartRateBpm'] as int?,
        minHeartRateBpm: j['minHeartRateBpm'] as int?,
        isManualEntry: (j['isManualEntry'] as bool?) ?? false,
        isDemo: (j['isDemo'] as bool?) ?? false,
      );
}

/// Status runtime alarm.
class AlarmState {
  final DateTime? nextTarget;
  final bool isSnooze;
  final int snoozeCount;
  final bool ringing;
  final bool smart;
  final DateTime? firedAt;
  final DateTime? lastFiredTarget;

  const AlarmState({
    this.nextTarget,
    this.isSnooze = false,
    this.snoozeCount = 0,
    this.ringing = false,
    this.smart = false,
    this.firedAt,
    this.lastFiredTarget,
  });

  bool get alreadyFired =>
      nextTarget != null && lastFiredTarget == nextTarget;

  AlarmState fired({required bool smart, required DateTime at}) => AlarmState(
        nextTarget: nextTarget,
        isSnooze: isSnooze,
        snoozeCount: snoozeCount,
        ringing: true,
        smart: smart,
        firedAt: at,
        lastFiredTarget: nextTarget,
      );

  Map<String, dynamic> toJson() => {
        'nextTarget': nextTarget?.millisecondsSinceEpoch,
        'isSnooze': isSnooze,
        'snoozeCount': snoozeCount,
        'ringing': ringing,
        'smart': smart,
        'firedAt': firedAt?.millisecondsSinceEpoch,
        'lastFiredTarget': lastFiredTarget?.millisecondsSinceEpoch,
      };

  factory AlarmState.fromJson(Map<String, dynamic> j) => AlarmState(
        nextTarget: SleepSession._dt(j['nextTarget']),
        isSnooze: (j['isSnooze'] as bool?) ?? false,
        snoozeCount: (j['snoozeCount'] as int?) ?? 0,
        ringing: (j['ringing'] as bool?) ?? false,
        smart: (j['smart'] as bool?) ?? false,
        firedAt: SleepSession._dt(j['firedAt']),
        lastFiredTarget: SleepSession._dt(j['lastFiredTarget']),
      );
}

/// Pengaturan alarm pintar & Wake-Up Mission.
class AlarmSettings {
  final bool enabled;
  final int hour;
  final int minute;

  /// Hari aktif (1 = Senin .. 7 = Minggu).
  final List<int> repeatDays;

  /// Jendela bangun pintar (menit sebelum target). 0 = alarm biasa.
  final int smartWindowMinutes;

  /// Jenis misi bangun pagi (Matematika / Pola Memori / 20 Langkah / Tanpa).
  final WakeMissionType missionType;

  /// Suara alarm.
  final String alarmSoundTitle;
  final double peakVolume;
  final bool vibration;
  final int snoozeMinutes;
  final int maxSnoozeCount;

  const AlarmSettings({
    this.enabled = true,
    this.hour = 7,
    this.minute = 0,
    this.repeatDays = const [1, 2, 3, 4, 5],
    this.smartWindowMinutes = 20,
    this.missionType = WakeMissionType.math,
    this.alarmSoundTitle = 'Fajar Lembut di Hutan',
    this.peakVolume = 0.8,
    this.vibration = true,
    this.snoozeMinutes = 5,
    this.maxSnoozeCount = 2,
  });

  bool get mathMission => missionType == WakeMissionType.math;

  AlarmSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    List<int>? repeatDays,
    int? smartWindowMinutes,
    WakeMissionType? missionType,
    String? alarmSoundTitle,
    double? peakVolume,
    bool? vibration,
    int? snoozeMinutes,
    int? maxSnoozeCount,
  }) =>
      AlarmSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        repeatDays: repeatDays ?? this.repeatDays,
        smartWindowMinutes: smartWindowMinutes ?? this.smartWindowMinutes,
        missionType: missionType ?? this.missionType,
        alarmSoundTitle: alarmSoundTitle ?? this.alarmSoundTitle,
        peakVolume: peakVolume ?? this.peakVolume,
        vibration: vibration ?? this.vibration,
        snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
        maxSnoozeCount: maxSnoozeCount ?? this.maxSnoozeCount,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
        'repeatDays': repeatDays,
        'smartWindowMinutes': smartWindowMinutes,
        'missionType': missionType.name,
        'alarmSoundTitle': alarmSoundTitle,
        'peakVolume': peakVolume,
        'vibration': vibration,
        'snoozeMinutes': snoozeMinutes,
        'maxSnoozeCount': maxSnoozeCount,
      };

  static WakeMissionType _parseMission(String? name, bool? legacyMath) {
    if (name != null) {
      for (final m in WakeMissionType.values) {
        if (m.name == name) return m;
      }
    }
    if (legacyMath == false) return WakeMissionType.none;
    return WakeMissionType.math;
  }

  factory AlarmSettings.fromJson(Map<String, dynamic> j) => AlarmSettings(
        enabled: (j['enabled'] as bool?) ?? true,
        hour: (j['hour'] as int?) ?? 7,
        minute: (j['minute'] as int?) ?? 0,
        repeatDays:
            (j['repeatDays'] as List?)?.map((e) => e as int).toList() ??
                const [1, 2, 3, 4, 5],
        smartWindowMinutes: (j['smartWindowMinutes'] as int?) ?? 20,
        missionType: _parseMission(
            j['missionType'] as String?, j['mathMission'] as bool?),
        alarmSoundTitle:
            (j['alarmSoundTitle'] as String?) ?? 'Fajar Lembut di Hutan',
        peakVolume: ((j['peakVolume'] as num?) ?? 0.8).toDouble(),
        vibration: (j['vibration'] as bool?) ?? true,
        snoozeMinutes: (j['snoozeMinutes'] as int?) ?? 5,
        maxSnoozeCount: (j['maxSnoozeCount'] as int?) ?? 2,
      );
}
