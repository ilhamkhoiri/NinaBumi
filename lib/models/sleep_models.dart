/// Model data inti aplikasi Ninabumi.
library;

/// Satu sampel aktivitas per menit hasil rekaman sensor gerak.
class SleepSample {
  /// Waktu sampel (awal menit).
  final DateTime time;

  /// Indeks aktivitas (jumlah perubahan percepatan di atas ambang).
  final double activity;

  const SleepSample(this.time, this.activity);

  String toLine() => '${time.millisecondsSinceEpoch},${activity.toStringAsFixed(3)}';

  static SleepSample? fromLine(String line) {
    final parts = line.trim().split(',');
    if (parts.length < 2) return null;
    final ms = int.tryParse(parts[0]);
    final act = double.tryParse(parts[1]);
    if (ms == null || act == null) return null;
    return SleepSample(DateTime.fromMillisecondsSinceEpoch(ms), act);
  }
}

/// Tahapan tidur hasil estimasi.
enum SleepStage { awake, light, deep, rem }

extension SleepStageLabel on SleepStage {
  String get label => switch (this) {
        SleepStage.awake => 'Terjaga',
        SleepStage.light => 'Ringan',
        SleepStage.deep => 'Nyenyak',
        SleepStage.rem => 'REM',
      };
}

/// Metadata sebuah sesi tidur.
class SleepSession {
  final String id;
  final DateTime start;
  DateTime? end;

  /// Target alarm (jika ada) saat sesi dimulai.
  DateTime? alarmTarget;

  /// Waktu alarm benar-benar berbunyi.
  DateTime? alarmFiredAt;

  /// Apakah alarm dipicu lebih awal oleh smart alarm (fase tidur ringan).
  bool smartWakeTriggered;

  /// Berapa kali service latar dimulai ulang (oleh sistem / boot).
  int serviceRestarts;

  /// Penilaian mood pagi (1-5) dari Jurnal Pagi.
  int? moodRating;
  String? note;

  /// Apakah sesi berasal dari generator data contoh.
  bool isDemo;

  SleepSession({
    required this.id,
    required this.start,
    this.end,
    this.alarmTarget,
    this.alarmFiredAt,
    this.smartWakeTriggered = false,
    this.serviceRestarts = 0,
    this.moodRating,
    this.note,
    this.isDemo = false,
  });

  bool get isActive => end == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.millisecondsSinceEpoch,
        'end': end?.millisecondsSinceEpoch,
        'alarmTarget': alarmTarget?.millisecondsSinceEpoch,
        'alarmFiredAt': alarmFiredAt?.millisecondsSinceEpoch,
        'smartWakeTriggered': smartWakeTriggered,
        'serviceRestarts': serviceRestarts,
        'moodRating': moodRating,
        'note': note,
        'isDemo': isDemo,
      };

  static DateTime? _dt(dynamic v) =>
      v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

  factory SleepSession.fromJson(Map<String, dynamic> j) => SleepSession(
        id: j['id'] as String,
        start: _dt(j['start'])!,
        end: _dt(j['end']),
        alarmTarget: _dt(j['alarmTarget']),
        alarmFiredAt: _dt(j['alarmFiredAt']),
        smartWakeTriggered: (j['smartWakeTriggered'] as bool?) ?? false,
        serviceRestarts: (j['serviceRestarts'] as int?) ?? 0,
        moodRating: j['moodRating'] as int?,
        note: j['note'] as String?,
        isDemo: (j['isDemo'] as bool?) ?? false,
      );
}

/// Status runtime alarm.
class AlarmState {
  /// Waktu alarm berikutnya yang sudah dijadwalkan.
  final DateTime? nextTarget;

  /// True jika [nextTarget] berasal dari tunda (snooze) -> tanpa jendela pintar.
  final bool isSnooze;

  /// Alarm sedang berbunyi.
  final bool ringing;
  final bool smart;
  final DateTime? firedAt;

  /// Target terakhir yang sudah dibunyikan (mencegah bunyi ganda).
  final DateTime? lastFiredTarget;

  const AlarmState({
    this.nextTarget,
    this.isSnooze = false,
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
        ringing: true,
        smart: smart,
        firedAt: at,
        lastFiredTarget: nextTarget,
      );

  Map<String, dynamic> toJson() => {
        'nextTarget': nextTarget?.millisecondsSinceEpoch,
        'isSnooze': isSnooze,
        'ringing': ringing,
        'smart': smart,
        'firedAt': firedAt?.millisecondsSinceEpoch,
        'lastFiredTarget': lastFiredTarget?.millisecondsSinceEpoch,
      };

  factory AlarmState.fromJson(Map<String, dynamic> j) => AlarmState(
        nextTarget: SleepSession._dt(j['nextTarget']),
        isSnooze: (j['isSnooze'] as bool?) ?? false,
        ringing: (j['ringing'] as bool?) ?? false,
        smart: (j['smart'] as bool?) ?? false,
        firedAt: SleepSession._dt(j['firedAt']),
        lastFiredTarget: SleepSession._dt(j['lastFiredTarget']),
      );
}

/// Pengaturan alarm pintar.
class AlarmSettings {
  final bool enabled;
  final int hour;
  final int minute;

  /// Jendela bangun pintar (menit sebelum target). 0 = alarm biasa.
  final int smartWindowMinutes;

  /// Misi bangun: soal matematika harus dijawab untuk mematikan alarm.
  final bool mathMission;
  final int snoozeMinutes;

  const AlarmSettings({
    this.enabled = false,
    this.hour = 6,
    this.minute = 0,
    this.smartWindowMinutes = 30,
    this.mathMission = true,
    this.snoozeMinutes = 5,
  });

  AlarmSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    int? smartWindowMinutes,
    bool? mathMission,
    int? snoozeMinutes,
  }) =>
      AlarmSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        smartWindowMinutes: smartWindowMinutes ?? this.smartWindowMinutes,
        mathMission: mathMission ?? this.mathMission,
        snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
        'smartWindowMinutes': smartWindowMinutes,
        'mathMission': mathMission,
        'snoozeMinutes': snoozeMinutes,
      };

  factory AlarmSettings.fromJson(Map<String, dynamic> j) => AlarmSettings(
        enabled: (j['enabled'] as bool?) ?? false,
        hour: (j['hour'] as int?) ?? 6,
        minute: (j['minute'] as int?) ?? 0,
        smartWindowMinutes: (j['smartWindowMinutes'] as int?) ?? 30,
        mathMission: (j['mathMission'] as bool?) ?? true,
        snoozeMinutes: (j['snoozeMinutes'] as int?) ?? 5,
      );
}
