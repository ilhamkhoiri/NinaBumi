import 'dart:math' as math;

import '../models/sleep_models.dart';

/// Konstanta ambang analisis aktigrafi.
class AnalyzerConfig {
  static const double awakeThreshold = 8.0;
  static const double deepThreshold = 0.6;
  static const double remUpperThreshold = 3.0;
  static const int minDeepRun = 10;
  static const int minRemRun = 5;
  static const int remEarliestAfterOnset = 70;
  static const int onsetRun = 10;
  static const int minAwakeningRun = 2;
  static const List<double> smoothingWeights = [1, 2, 4, 2, 1];
}

/// Klasifikasi asal sumber data tidur agar Sensor HP, Smartwatch, dan Jurnal
/// memiliki peran jujur & saling melengkapi tanpa data biometrik rekayasa.
enum SleepDataSourceType {
  /// Fusi saling melengkapi: Biometrik Smartwatch + Telemetri/Smart Alarm Sensor HP.
  hybrid,

  /// Murni biometrik Smartwatch (Health Connect: REM, Deep, Light, Awake, HR).
  smartwatch,

  /// Murni aktigrafi akselerometer Sensor HP di kasur.
  phoneSensor,

  /// Murni catatan Jurnal Manual (hanya durasi, konsistensi & kualitas subjektif,
  /// tanpa fabrikasi angka REM/Deep).
  manualDiary,
}

class StageSegment {
  final SleepStage stage;
  final int startMinute;
  final int length;
  const StageSegment(this.stage, this.startMinute, this.length);
  int get endMinute => startMinute + length;
}

/// Komponen 4 Pilar Kualitas Tidur sesuai PRD (Durasi 40%, Konsistensi 25%,
/// Kualitas Subjektif 20%, Minim Gangguan 15%).
class SleepScorePillars {
  final int durationScore; // 0-100 (Bobot 40%)
  final int consistencyScore; // 0-100 (Bobot 25%)
  final int subjectiveScore; // 0-100 (Bobot 20%)
  final int disturbanceScore; // 0-100 (Bobot 15%)
  final int bedtimeDeviationMinutes;

  const SleepScorePillars({
    required this.durationScore,
    required this.consistencyScore,
    required this.subjectiveScore,
    required this.disturbanceScore,
    this.bedtimeDeviationMinutes = 0,
  });

  int get weightedTotal => (durationScore * 0.40 +
          consistencyScore * 0.25 +
          subjectiveScore * 0.20 +
          disturbanceScore * 0.15)
      .round()
      .clamp(0, 100);
}

/// Hasil analisis sebuah sesi tidur / entri jurnal.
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
  final SleepScorePillars pillars;
  final SleepDataSourceType sourceType;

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
    required this.pillars,
    this.sourceType = SleepDataSourceType.phoneSensor,
  });

  bool get hasBiometricStages =>
      sourceType != SleepDataSourceType.manualDiary;

  double get coverage =>
      timeInBedMinutes == 0 ? 0 : recordedMinutes / timeInBedMinutes * 100;

  DateTime? get sleepOnsetTime => sleepOnsetMinute == null
      ? null
      : start.add(Duration(minutes: sleepOnsetMinute!));

  double pctOfSleep(int minutes) =>
      totalSleepMinutes == 0 ? 0 : minutes / totalSleepMinutes * 100;

  List<StageSegment> get segments => SleepAnalyzer.toSegments(stages);

  /// Label kategori skor sesuai PRD:
  /// 85-100 Excellent, 70-84 Good, 50-69 Fair, 0-49 Needs Attention.
  String get scoreLabel {
    if (score >= 85) return 'Excellent (Sangat Baik)';
    if (score >= 70) return 'Good (Baik)';
    if (score >= 50) return 'Fair (Cukup)';
    if (score > 0) return 'Needs Attention';
    return 'Belum Ada Data';
  }

  String get shortScoreLabel {
    if (score >= 85) return 'Sangat Baik';
    if (score >= 70) return 'Good (Baik)';
    if (score >= 50) return 'Cukup (Fair)';
    if (score > 0) return 'Perlu Perhatian';
    return 'Belum Ada';
  }
}

class SleepAnalyzer {
  /// Menghitung durasi tidur (menit) dengan aman termasuk lintas tengah malam.
  static int calculateCrossMidnightDurationMinutes(
      DateTime sleepTime, DateTime wakeTime) {
    if (!wakeTime.isBefore(sleepTime)) {
      return wakeTime.difference(sleepTime).inMinutes;
    }
    final adjustedWake = wakeTime.add(const Duration(days: 1));
    return adjustedWake.difference(sleepTime).inMinutes;
  }

  /// Menghitung deviasi menit sirkadian antara waktu tidur aktual dan target.
  static int bedtimeDeviationMinutes(
      DateTime actualStart, int targetHour, int targetMinute) {
    final actualMins = actualStart.hour * 60 + actualStart.minute;
    final targetMins = targetHour * 60 + targetMinute;
    var diff = (actualMins - targetMins).abs();
    if (diff > 720) diff = 1440 - diff;
    return diff;
  }

  /// Menghitung 4 pilar kualitas tidur sesuai PRD.
  static SleepScorePillars computePillars({
    required int totalSleepMinutes,
    int targetMinutes = 480,
    int bedtimeDeviationMins = 15,
    int? subjectiveQualityRating, // 1..5
    required int awakenings,
    double? sensorEfficiency,
  }) {
    if (totalSleepMinutes <= 0) {
      return const SleepScorePillars(
        durationScore: 0,
        consistencyScore: 0,
        subjectiveScore: 0,
        disturbanceScore: 0,
      );
    }

    // 1. Durasi Tidur (40%): optimal di sekitar target (default 480m = 8j).
    double durRatio = totalSleepMinutes / math.max(360, targetMinutes);
    int durationScore;
    if (durRatio <= 1.05) {
      durationScore = (durRatio.clamp(0.0, 1.0) * 100).round();
    } else {
      // Penalti lembut bila tidur berlebihan (> 9.5 jam)
      final over = totalSleepMinutes - (targetMinutes * 1.15);
      durationScore =
          over <= 0 ? 100 : (100 - over / 3).round().clamp(60, 100);
    }

    // 2. Konsistensi Jadwal (25%): deviasi <= 15m -> 100, >= 150m -> 35.
    int consistencyScore;
    if (bedtimeDeviationMins <= 15) {
      consistencyScore = 100;
    } else if (bedtimeDeviationMins >= 150) {
      consistencyScore = 35;
    } else {
      consistencyScore =
          (100 - (bedtimeDeviationMins - 15) * 65 / 135).round().clamp(35, 100);
    }

    // 3. Kualitas Subjektif (20%): dari rating 1-5, atau estimasi efisiensi.
    int subjectiveScore;
    if (subjectiveQualityRating != null && subjectiveQualityRating > 0) {
      subjectiveScore = (subjectiveQualityRating.clamp(1, 5) * 20);
    } else if (sensorEfficiency != null) {
      subjectiveScore = (sensorEfficiency.clamp(40, 96)).round();
    } else {
      subjectiveScore = 80;
    }

    // 4. Minim Gangguan (15%): 0 terbangun = 100, berkurang 15 tiap gangguan.
    final disturbanceScore = (100 - awakenings * 15).clamp(25, 100);

    return SleepScorePillars(
      durationScore: durationScore,
      consistencyScore: consistencyScore,
      subjectiveScore: subjectiveScore,
      disturbanceScore: disturbanceScore,
      bedtimeDeviationMinutes: bedtimeDeviationMins,
    );
  }

  /// Analisis lengkap sesi tidur (mendukung rekaman sensor aktigrafi maupun
  /// entri Jurnal Tidur manual tanpa sampel sensor).
  static SleepReport analyze({
    required DateTime start,
    required DateTime end,
    required List<SleepSample> samples,
    SleepSession? sessionMeta,
    UserProfile? profile,
  }) {
    final startFloor = _floorMinute(start);
    final total = math.max(0, end.difference(startFloor).inMinutes);
    final targetMins = profile?.targetDurationMinutes ?? 480;
    final deviation = bedtimeDeviationMinutes(
      startFloor,
      profile?.bedtimeHour ?? 23,
      profile?.bedtimeMinute ?? 0,
    );

    // Mode Smartwatch / Fusi Hybrid (Health Connect + opsional Sensor HP):
    // Gunakan blok tahapan tidur biometrik asli dari Smartwatch, sambil tetap
    // menghitung cakupan rekaman latar belakang jika Sensor HP juga aktif!
    if (sessionMeta != null && sessionMeta.syncedStages.isNotEmpty && total > 0) {
      int sensorRecorded = 0;
      if (samples.isNotEmpty) {
        final seen = List<bool>.filled(total, false);
        for (final s in samples) {
          final idx = _floorMinute(s.time).difference(startFloor).inMinutes;
          if (idx >= 0 && idx < total) seen[idx] = true;
        }
        sensorRecorded = seen.where((e) => e).length;
      }
      final isHybrid = samples.isNotEmpty ||
          sessionMeta.smartWakeTriggered ||
          sessionMeta.sourceDevice.contains('+ Sensor HP');

      final stages = List<SleepStage>.filled(total, SleepStage.light);
      for (final block in sessionMeta.syncedStages) {
        final sIdx =
            _floorMinute(block.startTime).difference(startFloor).inMinutes;
        final eIdx =
            _floorMinute(block.endTime).difference(startFloor).inMinutes;
        for (var i = math.max(0, sIdx); i < math.min(total, eIdx); i++) {
          stages[i] = block.stage;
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
      int? onset;
      for (var i = 0; i < total; i++) {
        if (stages[i] != SleepStage.awake) {
          onset = i;
          break;
        }
      }
      var awakenings = 0;
      var waso = 0;
      if (onset != null) {
        var inAwake = false;
        for (var i = onset; i < total; i++) {
          if (stages[i] == SleepStage.awake) {
            waso++;
            if (!inAwake) {
              awakenings++;
              inAwake = true;
            }
          } else {
            inAwake = false;
          }
        }
      }
      final latency = onset ?? 0;
      final eff = total == 0 ? 0.0 : tst / total * 100;
      final pillars = computePillars(
        totalSleepMinutes: tst,
        targetMinutes: targetMins,
        bedtimeDeviationMins: deviation,
        subjectiveQualityRating: sessionMeta.qualityRating,
        awakenings: awakenings,
        sensorEfficiency: eff,
      );
      return SleepReport(
        start: startFloor,
        end: end,
        stages: stages,
        timeInBedMinutes: total,
        recordedMinutes: sensorRecorded > 0 ? sensorRecorded : total,
        sleepOnsetMinute: onset,
        sleepLatencyMinutes: latency,
        totalSleepMinutes: tst,
        wasoMinutes: waso,
        awakenings: awakenings,
        awakeMinutes: awake,
        lightMinutes: light,
        deepMinutes: deep,
        remMinutes: rem,
        efficiency: eff,
        score: pillars.weightedTotal,
        estimatedCycles: tst == 0 ? 0 : math.max(1, (tst / 90).round()),
        pillars: pillars,
        sourceType:
            isHybrid ? SleepDataSourceType.hybrid : SleepDataSourceType.smartwatch,
      );
    }

    // Mode Entri Jurnal Manual Murni (tanpa sampel Sensor HP & tanpa Smartwatch):
    // Jujur secara ilmiah: TIDAK mengarang angka REM & Deep buatan!
    // Menghitung durasi tidur, konsistensi sirkadian, gangguan, dan Skor 4 Pilar.
    if (samples.isEmpty && (sessionMeta?.isManualEntry ?? false) && total > 0) {
      final manualAwake = (sessionMeta?.manualAwakenings ?? 0);
      final waso = manualAwake * 6;
      final tst = math.max(0, total - waso);
      final awake = total - tst;
      final eff = total == 0 ? 0.0 : tst / total * 100;

      // Tanpa sensor, garis waktu hanya menandai waktu tidur umum (light) & terbangun
      final stages = List<SleepStage>.filled(total, SleepStage.light);
      for (var i = 0; i < math.min(awake, total); i++) {
        stages[i] = SleepStage.awake;
      }

      final pillars = computePillars(
        totalSleepMinutes: tst,
        targetMinutes: targetMins,
        bedtimeDeviationMins: deviation,
        subjectiveQualityRating: sessionMeta?.qualityRating,
        awakenings: manualAwake,
        sensorEfficiency: eff,
      );

      return SleepReport(
        start: startFloor,
        end: end,
        stages: stages,
        timeInBedMinutes: total,
        recordedMinutes: 0,
        sleepOnsetMinute: tst > 0 ? 0 : null,
        sleepLatencyMinutes: 0,
        totalSleepMinutes: tst,
        wasoMinutes: waso,
        awakenings: manualAwake,
        awakeMinutes: awake,
        lightMinutes: tst,
        deepMinutes: 0,
        remMinutes: 0,
        efficiency: eff,
        score: pillars.weightedTotal,
        estimatedCycles: 0,
        pillars: pillars,
        sourceType: SleepDataSourceType.manualDiary,
      );
    }

    // Mode Aktigrafi Sensor:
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
    _demoteShortRuns(
      stages,
      SleepStage.deep,
      AnalyzerConfig.minDeepRun,
      SleepStage.light,
    );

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
    var finalWake = 0;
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

    final score = sessionMeta?.qualityRating != null
        ? computePillars(
            totalSleepMinutes: tst,
            targetMinutes: targetMins,
            bedtimeDeviationMins: deviation,
            subjectiveQualityRating: sessionMeta?.qualityRating,
            awakenings: awakenings,
            sensorEfficiency: efficiency,
          ).weightedTotal
        : computeScore(
            totalSleepMinutes: tst,
            efficiency: efficiency,
            deepPct: tst == 0 ? 0 : deep / tst * 100,
            remPct: tst == 0 ? 0 : rem / tst * 100,
            latencyMinutes: latency,
            awakenings: awakenings,
          );

    final pillars = computePillars(
      totalSleepMinutes: tst,
      targetMinutes: targetMins,
      bedtimeDeviationMins: deviation,
      subjectiveQualityRating: sessionMeta?.qualityRating,
      awakenings: awakenings,
      sensorEfficiency: efficiency,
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
      pillars: pillars,
    );
  }

  /// Skor aktigrafi murni 0-100.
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

  static void _demoteShortRuns(
    List<SleepStage> stages,
    SleepStage target,
    int minRun,
    SleepStage replacement,
  ) {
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
