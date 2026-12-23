import 'package:flutter_test/flutter_test.dart';
import 'package:ninabumi/core/demo_data.dart';
import 'package:ninabumi/core/sleep_analyzer.dart';
import 'package:ninabumi/models/sleep_models.dart';

/// ===========================================================================
/// SUITE UJI 3: AKURASI LAPORAN METRIK ISTIRAHAT (SLEEP METRICS ACCURACY)
/// Fokus Pengujian Kelompok 13 - BitForge
/// ===========================================================================
void main() {
  group('TC-METRIC-01..05: Akurasi Durasi Lintas Tengah Malam & Smoothing Aktigrafi', () {
    test('TC-METRIC-01: Durasi tidur di malam yang sama & lintas tengah malam terhitung presisi ke menit', () {
      // Lintas tengah malam: 22:45 -> 06:15 = 450 menit (7j 30m)
      expect(
        SleepAnalyzer.calculateCrossMidnightDurationMinutes(
          DateTime(2026, 12, 16, 22, 45),
          DateTime(2026, 12, 16, 06, 15),
        ),
        450,
      );
      // Tidur dini hari: 01:10 -> 07:40 = 390 menit (6j 30m)
      expect(
        SleepAnalyzer.calculateCrossMidnightDurationMinutes(
          DateTime(2026, 12, 17, 01, 10),
          DateTime(2026, 12, 17, 07, 40),
        ),
        390,
      );
    });

    test('TC-METRIC-02: Deviasi sirkadian menangani batas 00:00 dengan benar (misal target 23:50 vs aktual 00:10 = 20m)', () {
      final dev = SleepAnalyzer.bedtimeDeviationMinutes(
        DateTime(2026, 12, 17, 00, 10),
        23,
        50,
      );
      expect(dev, 20);
    });

    test('TC-METRIC-03: Weighted 5-point smoothing (1-2-4-2-1) meredam spike noise 1 menit tunggal', () {
      final raw = <double?>[0.2, 0.2, 10.0, 0.2, 0.2];
      final smoothed = SleepAnalyzer.smoothActivity(raw);
      // (1*0.2 + 2*0.2 + 4*10.0 + 2*0.2 + 1*0.2) / 10 = 41.2 / 10 = 4.12 (< awakeThreshold 8.0)
      expect(smoothed[2], closeTo(4.12, 0.001));
      expect(smoothed[2]! < AnalyzerConfig.awakeThreshold, isTrue);
    });

    test('TC-METRIC-04: Deteksi Sleep Onset Latency (SOL) membutuhkan minimal 10 menit beruntun tidak terjaga', () {
      final start = DateTime(2026, 12, 16, 23, 0);
      final samples = <SleepSample>[];
      // 18 menit pertama gelisah (aktivitas 12.0 >= 8.0), lalu 120 menit tidur tenang (aktivitas 0.3)
      for (var i = 0; i < 138; i++) {
        samples.add(
          SleepSample(start.add(Duration(minutes: i)), i < 18 ? 12.0 : 0.3),
        );
      }
      final r = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: 138)),
        samples: samples,
      );
      // Karena smoothing 5-titik, transisi tenang dimulai tepat sekitar menit ke-18..19
      expect(r.sleepLatencyMinutes, inInclusiveRange(17, 20));
      expect(r.sleepOnsetTime, isNotNull);
    });

    test('TC-METRIC-05: Kandidat Deep Sleep < 10 menit didemosikan ke Light Sleep; REM hanya muncul >= 70m pasca-onset', () {
      final start = DateTime(2026, 12, 16, 23, 0);
      final samples = <SleepSample>[];
      for (var i = 0; i < 160; i++) {
        double act;
        if (i < 10) {
          act = 12.0; // terjaga awal (onset sekitar menit 10)
        } else if (i >= 25 && i < 30) {
          act = 0.1; // hanya 5 menit aktivitas sangat rendah (< minDeepRun 10) -> harus Light
        } else if (i >= 40 && i < 55) {
          act = 1.5; // menit ke-30 pasca-onset (< 70m) -> belum boleh REM
        } else if (i >= 95 && i < 110) {
          act = 1.4; // menit ke-85 pasca-onset (>= 70m, >= 5m) -> harus terdeteksi REM
        } else {
          act = 4.5; // tidur ringan biasa
        }
        samples.add(SleepSample(start.add(Duration(minutes: i)), act));
      }

      final r = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: 160)),
        samples: samples,
      );

      // Menit 42..52 masih sebelum 70m dari onset -> harus Light, bukan REM
      expect(r.stages[45], SleepStage.light);
      // Menit 100 (>= 70m setelah onset) -> terdeteksi sebagai REM
      expect(r.stages[100], SleepStage.rem);
      expect(r.remMinutes, greaterThanOrEqualTo(10));
    });
  });

  group('TC-METRIC-06..10: Akurasi WASO, Efisiensi, Invariansi Tahap & 4 Pilar Skor PRD', () {
    test('TC-METRIC-06: Deteksi Awakenings & WASO (Wake After Sleep Onset) menghitung jeda terbangun tengah malam', () {
      final start = DateTime(2026, 12, 16, 22, 30);
      final samples = <SleepSample>[];
      for (var i = 0; i < 240; i++) {
        double act = 2.0; // tidur
        if (i < 10) act = 11.0; // sebelum tertidur
        if (i >= 90 && i < 96) act = 15.0; // terbangun ke-1 (6 menit)
        if (i >= 170 && i < 175) act = 14.0; // terbangun ke-2 (5 menit)
        samples.add(SleepSample(start.add(Duration(minutes: i)), act));
      }

      final r = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: 240)),
        samples: samples,
      );

      expect(r.awakenings, 2);
      expect(r.wasoMinutes, inInclusiveRange(8, 15));
    });

    test('TC-METRIC-07: Invariansi matematis metrik pada 7 skenario malam berbeda (tidak pernah melebihi 100% atau negatif)', () {
      final base = DateTime(2026, 12, 10, 22, 0);
      for (var seed = 1; seed <= 7; seed++) {
        final mins = 300 + seed * 35;
        final samples = DemoDataGenerator.generate(
          start: base,
          minutes: mins,
          latency: 8 + seed * 3,
          seed: seed,
          wakeUps: seed.isEven ? [140, 250] : [180],
        );
        final r = SleepAnalyzer.analyze(
          start: base,
          end: base.add(Duration(minutes: mins)),
          samples: samples,
        );

        expect(r.timeInBedMinutes, mins);
        expect(
          r.awakeMinutes + r.lightMinutes + r.deepMinutes + r.remMinutes,
          mins,
        );
        expect(
          r.lightMinutes + r.deepMinutes + r.remMinutes,
          r.totalSleepMinutes,
        );
        expect(r.efficiency, inInclusiveRange(0.0, 100.0));
        expect(r.coverage, closeTo(100.0, 0.01));
        expect(r.score, inInclusiveRange(0, 100));
        // Jumlah panjang segmen hipnogram harus sama persis dengan total menit
        final segSum = r.segments.fold<int>(0, (a, b) => a + b.length);
        expect(segSum, mins);
      }
    });

    test('TC-METRIC-08: Entri Jurnal Tidur Manual murni (tanpa sensor/smartwatch) menghitung Skor 4 Pilar tanpa mengarang angka REM & Deep buatan', () {
      final start = DateTime(2026, 12, 16, 23, 0);
      final end = DateTime(2026, 12, 17, 7, 0); // 480 menit
      final manualSession = SleepSession(
        id: 'manual_01',
        start: start,
        end: end,
        isManualEntry: true,
        qualityRating: 4,
        manualAwakenings: 1,
        mood: MorningMood.energetic,
      );

      final r = SleepAnalyzer.analyze(
        start: start,
        end: end,
        samples: const [],
        sessionMeta: manualSession,
        profile: const UserProfile(bedtimeHour: 23, bedtimeMinute: 0),
      );

      expect(r.sourceType, SleepDataSourceType.manualDiary);
      expect(r.timeInBedMinutes, 480);
      expect(r.awakenings, 1);
      expect(r.totalSleepMinutes, 480 - 6); // 474m
      // Tidak mengarang REM & Deep palsu bila tidak ada Sensor HP / Smartwatch
      expect(r.deepMinutes, 0);
      expect(r.remMinutes, 0);
      expect(r.score, greaterThanOrEqualTo(85));
      expect(r.scoreLabel, contains('Excellent'));
    });

    test('TC-METRIC-09: Kategori label skor sesuai batas PRD (Excellent 85+, Good 70-84, Fair 50-69, Needs Attention <50)', () {
      SleepReport dummyWithScore(int s) => SleepReport(
            start: DateTime(2026, 1, 1),
            end: DateTime(2026, 1, 1, 8),
            stages: const [],
            timeInBedMinutes: 480,
            recordedMinutes: 480,
            sleepOnsetMinute: 10,
            sleepLatencyMinutes: 10,
            totalSleepMinutes: 450,
            wasoMinutes: 0,
            awakenings: 0,
            awakeMinutes: 30,
            lightMinutes: 220,
            deepMinutes: 120,
            remMinutes: 110,
            efficiency: 93.75,
            score: s,
            estimatedCycles: 5,
            pillars: const SleepScorePillars(
              durationScore: 90,
              consistencyScore: 90,
              subjectiveScore: 90,
              disturbanceScore: 90,
            ),
          );

      expect(dummyWithScore(90).scoreLabel, 'Excellent (Sangat Baik)');
      expect(dummyWithScore(78).scoreLabel, 'Good (Baik)');
      expect(dummyWithScore(62).scoreLabel, 'Fair (Cukup)');
      expect(dummyWithScore(40).scoreLabel, 'Needs Attention');
      expect(dummyWithScore(0).scoreLabel, 'Belum Ada Data');
    });

    test('TC-METRIC-10: Sesi kosong / 0 menit ditangani dengan aman tanpa pembagian nol (NaN/Infinity)', () {
      final t = DateTime(2026, 12, 16, 23, 0);
      final r = SleepAnalyzer.analyze(start: t, end: t, samples: const []);
      expect(r.timeInBedMinutes, 0);
      expect(r.totalSleepMinutes, 0);
      expect(r.efficiency, 0.0);
      expect(r.coverage, 0.0);
      expect(r.pctOfSleep(0), 0.0);
      expect(r.score, 0);
    });

    test(
        'TC-METRIC-11: Data sinkronisasi Smartwatch (Health Connect SyncedStageBlock) menghasilkan durasi Deep/REM/Light/Awake & efisiensi presisi',
        () {
      final start = DateTime(2026, 12, 16, 22, 45);
      final end = DateTime(2026, 12, 17, 6, 45); // 480 menit (8 jam)
      final syncedSession = SleepSession(
        id: 'hc_smartwatch_01',
        start: start,
        end: end,
        sourceDevice: 'Samsung Health (Health Connect)',
        syncedStages: [
          // 15m awake latency
          SyncedStageBlock(
            stage: SleepStage.awake,
            startTime: start,
            endTime: start.add(const Duration(minutes: 15)),
          ),
          // 105m light
          SyncedStageBlock(
            stage: SleepStage.light,
            startTime: start.add(const Duration(minutes: 15)),
            endTime: start.add(const Duration(minutes: 120)),
          ),
          // 120m deep
          SyncedStageBlock(
            stage: SleepStage.deep,
            startTime: start.add(const Duration(minutes: 120)),
            endTime: start.add(const Duration(minutes: 240)),
          ),
          // 110m REM
          SyncedStageBlock(
            stage: SleepStage.rem,
            startTime: start.add(const Duration(minutes: 240)),
            endTime: start.add(const Duration(minutes: 350)),
          ),
          // 10m WASO (terbangun tengah malam)
          SyncedStageBlock(
            stage: SleepStage.awake,
            startTime: start.add(const Duration(minutes: 350)),
            endTime: start.add(const Duration(minutes: 360)),
          ),
          // 120m light
          SyncedStageBlock(
            stage: SleepStage.light,
            startTime: start.add(const Duration(minutes: 360)),
            endTime: end,
          ),
        ],
      );

      final r = SleepAnalyzer.analyze(
        start: start,
        end: end,
        samples: const [],
        sessionMeta: syncedSession,
        profile: const UserProfile(bedtimeHour: 22, bedtimeMinute: 45),
      );

      expect(r.timeInBedMinutes, 480);
      expect(r.sleepLatencyMinutes, 15);
      expect(r.wasoMinutes, 10);
      expect(r.awakenings, 1);
      expect(r.awakeMinutes, 25);
      expect(r.deepMinutes, 120);
      expect(r.remMinutes, 110);
      expect(r.lightMinutes, 225);
      expect(r.totalSleepMinutes, 455);
      expect(r.efficiency, closeTo(455 / 480 * 100, 0.05));
      expect(r.score, greaterThanOrEqualTo(85));
      expect(r.sourceType, SleepDataSourceType.smartwatch);
    });

    test(
        'TC-METRIC-12: Mode Fusi Hybrid (Sensor HP + Smartwatch) mempertahankan cakupan rekaman Sensor HP sekaligus memakai tahapan REM/Deep Smartwatch',
        () {
      final start = DateTime(2026, 12, 16, 23, 0);
      final end = DateTime(2026, 12, 17, 6, 0); // 420 menit
      // Sensor HP merekam 400 dari 420 menit di latar belakang + memicu Smart Wake
      final phoneSamples = List.generate(
        400,
        (i) => SleepSample(start.add(Duration(minutes: i)), 1.2),
      );
      final hybridSession = SleepSession(
        id: 'hybrid_01',
        start: start,
        end: end,
        sourceDevice: 'Mi Fitness + Sensor HP',
        smartWakeTriggered: true,
        avgHeartRateBpm: 58,
        minHeartRateBpm: 51,
        syncedStages: [
          SyncedStageBlock(
            stage: SleepStage.awake,
            startTime: start,
            endTime: start.add(const Duration(minutes: 10)),
          ),
          SyncedStageBlock(
            stage: SleepStage.deep,
            startTime: start.add(const Duration(minutes: 10)),
            endTime: start.add(const Duration(minutes: 110)),
          ),
          SyncedStageBlock(
            stage: SleepStage.rem,
            startTime: start.add(const Duration(minutes: 110)),
            endTime: start.add(const Duration(minutes: 200)),
          ),
          SyncedStageBlock(
            stage: SleepStage.light,
            startTime: start.add(const Duration(minutes: 200)),
            endTime: end,
          ),
        ],
      );

      final r = SleepAnalyzer.analyze(
        start: start,
        end: end,
        samples: phoneSamples,
        sessionMeta: hybridSession,
      );

      expect(r.sourceType, SleepDataSourceType.hybrid);
      expect(r.recordedMinutes, 400); // Cakupan latar belakang Sensor HP tetap utuh!
      expect(r.deepMinutes, 100); // Fase Deep murni dari Smartwatch!
      expect(r.remMinutes, 90); // Fase REM murni dari Smartwatch!
      expect(r.lightMinutes, 220);
      expect(r.awakeMinutes, 10);
    });
  });
}
