import 'dart:math' as math;

import '../models/sleep_models.dart';

/// Konstanta ambang analisis. Dibuat publik agar mudah diuji & dikalibrasi.
class AnalyzerConfig {
  /// Indeks aktivitas (setelah smoothing) >= nilai ini dianggap TERJAGA.
  static const double awakeThreshold = 8.0;

  /// Indeks aktivitas <= nilai ini adalah kandidat tidur NYENYAK.
  static const double deepThreshold = 0.6;

  /// Batas atas aktivitas untuk kandidat REM (tidur ringan dengan gerak mikro).
  static const double remUpperThreshold = 3.0;

  /// Minimal menit beruntun untuk dianggap tidur nyenyak.
  static const int minDeepRun = 10;

  /// Minimal menit beruntun untuk dianggap REM.
  static const int minRemRun = 5;

  /// REM baru mungkin muncul setelah sekian menit sejak mulai tertidur.
  static const int remEarliestAfterOnset = 70;

  /// Onset tidur = awal dari N menit beruntun yang tidak terjaga.
  static const int onsetRun = 10;

  /// Terbangun dihitung jika periode terjaga >= N menit.
  static const int minAwakeningRun = 2;

  static const List<double> smoothingWeights = [1, 2, 4, 2, 1];
}

/// Segmen tahapan beruntun untuk hipnogram.
class StageSegment {
  final SleepStage stage;
  final int startMinute;
  final int length;
  const StageSegment(this.stage, this.startMinute, this.length);
  int get endMinute => startMinute + length;
}

/// Hasil analisis sebuah sesi tidur.
class SleepReport {
  final DateTime start;
  final DateTime end;
  final List<SleepStage> stages;
  final int timeInBedMinutes;
  final int recordedMinutes;
  final int? sleepOnsetMinute;
  final int sleepLatencyMinutes;
  final int totalSleepMinutes;
  final int wasoMinutes;
  final int awakenings;
  final int awakeMinutes;
  final int lightMinutes;
  final int deepMinutes;
  final int remMinutes;
  final double efficiency;
  final int score;
  final int estimatedCycles;

  const SleepReport({
    required this.start,
    required this.end,
    required this.stages,
    required this.timeInBedMinutes,
    required this.recordedMinutes,
    required this.sleepOnsetMinute,
    required this.sleepLatencyMinutes,
    required this.totalSleepMinutes,
    required this.wasoMinutes,
    required this.awakenings,
    required this.awakeMinutes,
    required this.lightMinutes,
    required this.deepMinutes,
    required this.remMinutes,
    required this.efficiency,
    required this.score,
    required this.estimatedCycles,
  });

  /// Persentase menit yang benar-benar terekam sensor (indikator
  /// ketahanan service latar belakang).
  double get coverage =>
      timeInBedMinutes == 0 ? 0 : recordedMinutes / timeInBedMinutes * 100;

  DateTime? get sleepOnsetTime => sleepOnsetMinute == null
      ? null
      : start.add(Duration(minutes: sleepOnsetMinute!));

  double pctOfSleep(int minutes) =>
      totalSleepMinutes == 0 ? 0 : minutes / totalSleepMinutes * 100;

  List<StageSegment> get segments => SleepAnalyzer.toSegments(stages);

  String get scoreLabel {
    if (score >= 85) return 'Sangat Nyenyak';
    if (score >= 70) return 'Nyenyak';
    if (score >= 50) return 'Cukup';
    if (score > 0) return 'Kurang';
    return 'Belum Ada Tidur';
  }
}

/// Analisis tidur berbasis aktigrafi (gerakan) dari sensor akselerometer.
///
/// Algoritma (deterministik, dapat diuji):
/// 1. Bangun grid per menit dari [start] s/d [end]; menit tanpa data = celah.
/// 2. Haluskan aktivitas dengan bobot 1-2-4-2-1 (mengabaikan celah).
/// 3. Klasifikasi: >= awakeThreshold -> terjaga; <= deepThreshold -> kandidat
///    nyenyak; selainnya -> ringan. Celah mewarisi tahap sebelumnya.
/// 4. Onset = awal 10 menit beruntun tidak terjaga; menit sebelumnya terjaga.
/// 5. Kandidat nyenyak < 10 menit beruntun menjadi ringan.
/// 6. Ringan dengan aktivitas < remUpperThreshold, >= 70 menit setelah onset
///    dan >= 5 menit beruntun -> REM.
class SleepAnalyzer {
  static SleepReport analyze({
    required DateTime start,
    required DateTime end,
    required List<SleepSample> samples,
  }) {
    final startFloor = _floorMinute(start);
    final total = math.max(0, end.difference(startFloor).inMinutes);

    // 1. Grid aktivitas per menit.
    final raw = List<double?>.filled(total, null);
    for (final s in samples) {
      final idx = _floorMinute(s.time).difference(startFloor).inMinutes;
      if (idx >= 0 && idx < total) {
        raw[idx] = (raw[idx] ?? 0) + s.activity;
      }
    }
    final recorded = raw.where((e) => e != null).length;

    // 2. Smoothing.
    final smooth = smoothActivity(raw);

    // 3. Klasifikasi awal.
    final stages = List<SleepStage>.filled(total, SleepStage.awake);
    SleepStage prev = SleepStage.awake;
    for (var i = 0; i < total; i++) {
      final v = smooth[i];
      SleepStage st;
      if (v == null) {
        st = prev;
      } else if (v >= AnalyzerConfig.awakeThreshold) {
        st = SleepStage.awake;
      } else if (v <= AnalyzerConfig.deepThreshold) {
        st = SleepStage.deep;
      } else {
        st = SleepStage.light;
      }
      stages[i] = st;
      prev = st;
    }

    // 4. Onset tidur.
    int? onset;
    var run = 0;
    for (var i = 0; i < total; i++) {
      if (stages[i] != SleepStage.awake) {
        run++;
        if (run >= AnalyzerConfig.onsetRun) {
          onset = i - AnalyzerConfig.onsetRun + 1;
          break;
        }
      } else {
        run = 0;
      }
    }
    final onsetIdx = onset ?? total;
    for (var i = 0; i < onsetIdx; i++) {
      stages[i] = SleepStage.awake;
    }

    // 5. Nyenyak harus beruntun minimal minDeepRun.
    _demoteShortRuns(stages, SleepStage.deep, AnalyzerConfig.minDeepRun,
        SleepStage.light);

    // 6. REM.
    if (onset != null) {
      final remCandidate = List<bool>.filled(total, false);
      for (var i = onset + AnalyzerConfig.remEarliestAfterOnset;
          i < total;
          i++) {
        final v = smooth[i];
        remCandidate[i] = stages[i] == SleepStage.light &&
            v != null &&
            v < AnalyzerConfig.remUpperThreshold;
      }
      var i = 0;
      while (i < total) {
        if (!remCandidate[i]) {
          i++;
          continue;
        }
        var j = i;
        while (j < total && remCandidate[j]) {
          j++;
        }
        if (j - i >= AnalyzerConfig.minRemRun) {
          for (var k = i; k < j; k++) {
            stages[k] = SleepStage.rem;
          }
        }
        i = j;
      }
    }

    // 7. Metrik.
    var finalWake = 0; // indeks setelah menit tidur terakhir
    for (var i = total - 1; i >= 0; i--) {
      if (stages[i] != SleepStage.awake) {
        finalWake = i + 1;
        break;
      }
    }

    var awake = 0, light = 0, deep = 0, rem = 0;
    for (final st in stages) {
      switch (st) {
        case SleepStage.awake:
          awake++;
        case SleepStage.light:
          light++;
        case SleepStage.deep:
          deep++;
        case SleepStage.rem:
          rem++;
      }
    }
    final tst = light + deep + rem;

    var waso = 0;
    var awakenings = 0;
    if (onset != null) {
      var awakeRun = 0;
      for (var i = onset; i < finalWake; i++) {
        if (stages[i] == SleepStage.awake) {
          waso++;
          awakeRun++;
        } else {
          if (awakeRun >= AnalyzerConfig.minAwakeningRun) awakenings++;
          awakeRun = 0;
        }
      }
    }

    final efficiency = total == 0 ? 0.0 : tst / total * 100;
    final latency = onset ?? total;

    final score = computeScore(
      totalSleepMinutes: tst,
      efficiency: efficiency,
      deepPct: tst == 0 ? 0 : deep / tst * 100,
      remPct: tst == 0 ? 0 : rem / tst * 100,
      latencyMinutes: latency,
      awakenings: awakenings,
    );

    return SleepReport(
      start: startFloor,
      end: end,
      stages: stages,
      timeInBedMinutes: total,
      recordedMinutes: recorded,
      sleepOnsetMinute: onset,
      sleepLatencyMinutes: latency,
      totalSleepMinutes: tst,
      wasoMinutes: waso,
      awakenings: awakenings,
      awakeMinutes: awake,
      lightMinutes: light,
      deepMinutes: deep,
      remMinutes: rem,
      efficiency: efficiency,
      score: score,
      estimatedCycles: tst ~/ 90,
    );
  }

  /// Skor tidur 0-100:
  /// durasi 35 + efisiensi 25 + nyenyak 15 + REM 10 + latensi 10 + kontinuitas 5.
  static int computeScore({
    required int totalSleepMinutes,
    required double efficiency,
    required double deepPct,
    required double remPct,
    required int latencyMinutes,
    required int awakenings,
  }) {
    if (totalSleepMinutes <= 0) return 0;
    double duration;
    if (totalSleepMinutes < 420) {
      duration = 35 * totalSleepMinutes / 420;
    } else if (totalSleepMinutes <= 540) {
      duration = 35;
    } else {
      duration = math.max(0, 35 - (totalSleepMinutes - 540) / 6);
    }
    final eff = efficiency >= 85 ? 25.0 : 25 * efficiency / 85;
    final deepPts = math.min(15.0, deepPct);
    final remPts = math.min(10.0, remPct / 2);
    double lat;
    if (latencyMinutes <= 15) {
      lat = 10;
    } else if (latencyMinutes >= 60) {
      lat = 0;
    } else {
      lat = 10 * (60 - latencyMinutes) / 45;
    }
    final cont = math.max(0, 5 - awakenings).toDouble();
    final total = duration + eff + deepPts + remPts + lat + cont;
    return total.round().clamp(0, 100);
  }

  static List<double?> smoothActivity(List<double?> raw) {
    const w = AnalyzerConfig.smoothingWeights;
    final half = w.length ~/ 2;
    final out = List<double?>.filled(raw.length, null);
    for (var i = 0; i < raw.length; i++) {
      if (raw[i] == null) continue;
      var sum = 0.0, wsum = 0.0;
      for (var k = -half; k <= half; k++) {
        final j = i + k;
        if (j < 0 || j >= raw.length) continue;
        final v = raw[j];
        if (v == null) continue;
        sum += v * w[k + half];
        wsum += w[k + half];
      }
      out[i] = wsum == 0 ? null : sum / wsum;
    }
    return out;
  }

  static void _demoteShortRuns(List<SleepStage> stages, SleepStage target,
      int minRun, SleepStage replacement) {
    var i = 0;
    while (i < stages.length) {
      if (stages[i] != target) {
        i++;
        continue;
      }
      var j = i;
      while (j < stages.length && stages[j] == target) {
        j++;
      }
      if (j - i < minRun) {
        for (var k = i; k < j; k++) {
          stages[k] = replacement;
        }
      }
      i = j;
    }
  }

  static List<StageSegment> toSegments(List<SleepStage> stages) {
    final out = <StageSegment>[];
    var i = 0;
    while (i < stages.length) {
      var j = i;
      while (j < stages.length && stages[j] == stages[i]) {
        j++;
      }
      out.add(StageSegment(stages[i], i, j - i));
      i = j;
    }
    return out;
  }

  static DateTime _floorMinute(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);
}
