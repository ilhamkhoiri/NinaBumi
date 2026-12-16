import 'package:flutter_test/flutter_test.dart';
import 'package:ninabumi/core/demo_data.dart';
import 'package:ninabumi/core/sleep_analyzer.dart';
import 'package:ninabumi/core/smart_alarm_logic.dart';
import 'package:ninabumi/models/sleep_models.dart';

void main() {
  // =========================================================================
  // 1. PENGUJIAN PENJADWALAN ALARM PINTAR (SMART ALARM SCHEDULING)
  // =========================================================================
  group('Fokus Uji 1: Penjadwalan Alarm Pintar (SmartAlarmLogic)', () {
    test('nextAlarmTime memilih hari yang sama jika jam belum lewat', () {
      final now = DateTime(2026, 12, 16, 22, 30);
      final next = SmartAlarmLogic.nextAlarmTime(now, 23, 0);
      expect(next, DateTime(2026, 12, 16, 23, 0));
    });

    test('nextAlarmTime memilih esok hari jika jam sudah lewat (lintas tengah malam)', () {
      final now = DateTime(2026, 12, 16, 23, 15);
      final next = SmartAlarmLogic.nextAlarmTime(now, 7, 0);
      expect(next, DateTime(2026, 12, 17, 7, 0));
    });

    test('decide mengembalikan none di luar jendela bangun pintar', () {
      final target = DateTime(2026, 12, 17, 7, 0);
      final now = DateTime(2026, 12, 17, 6, 10); // 50 menit sebelum target (window 20m)
      final decision = SmartAlarmLogic.decide(
        now: now,
        target: target,
        windowMinutes: 20,
        recentActivity: const [3.5, 4.2, 3.0],
      );
      expect(decision, AlarmDecision.none);
    });

    test('decide menahan alarm saat di dalam jendela pintar namun pengguna masih tidur nyenyak', () {
      final target = DateTime(2026, 12, 17, 7, 0);
      final now = DateTime(2026, 12, 17, 6, 45); // di dalam window 20m
      final decision = SmartAlarmLogic.decide(
        now: now,
        target: target,
        windowMinutes: 20,
        recentActivity: const [0.1, 0.2, 0.15], // tidur nyenyak (deep sleep)
      );
      expect(decision, AlarmDecision.none);
    });

    test('decide memicu smartWake saat di dalam jendela pintar dan fase tidur ringan terdeteksi', () {
      final target = DateTime(2026, 12, 17, 7, 0);
      final now = DateTime(2026, 12, 17, 6, 48);
      final decision = SmartAlarmLogic.decide(
        now: now,
        target: target,
        windowMinutes: 20,
        recentActivity: const [1.8, 2.4, 2.1], // tidur ringan (mean >= 1.5)
      );
      expect(decision, AlarmDecision.smartWake);
    });

    test('decide selalu memicu hardWake tepat atau lewat waktu target (anti-terlewat)', () {
      final target = DateTime(2026, 12, 17, 7, 0);
      final decision = SmartAlarmLogic.decide(
        now: target,
        target: target,
        windowMinutes: 20,
        recentActivity: const [0.0, 0.0, 0.0], // walau sangat nyenyak
      );
      expect(decision, AlarmDecision.hardWake);
    });

    test('suggestedBedtimes menghitung mundur siklus 90 menit + 15 menit latensi tidur', () {
      final wake = DateTime(2026, 12, 17, 7, 0);
      final beds = SmartAlarmLogic.suggestedBedtimes(wake);
      expect(beds.length, 3);
      // 6 siklus = 540m + 15m = 555m (9j 15m sebelum 07:00 -> 21:45)
      expect(beds[0], DateTime(2026, 12, 16, 21, 45));
      // 5 siklus = 450m + 15m = 465m (7j 45m sebelum 07:00 -> 23:15)
      expect(beds[1], DateTime(2026, 12, 16, 23, 15));
    });
  });

  // =========================================================================
  // 2. PENGUJIAN KETAHANAN PEREKAMAN LATAR BELAKANG & SERIALISASI PERSISTEN
  // =========================================================================
  group('Fokus Uji 2: Perekaman Latar Belakang & Persistensi Data', () {
    test('SleepSample CSV round-trip tidak kehilangan presisi waktu maupun aktivitas', () {
      final t = DateTime(2026, 12, 16, 23, 42);
      final sample = SleepSample(t, 3.456);
      final line = sample.toLine();
      final parsed = SleepSample.fromLine(line);
      expect(parsed, isNotNull);
      expect(parsed!.time, t);
      expect(parsed.activity, closeTo(3.456, 0.001));
    });

    test('SleepSession menyimpan telemetri serviceRestarts, smartWakeTriggered, dan Jurnal', () {
      final session = SleepSession(
        id: 'sess_01',
        start: DateTime(2026, 12, 16, 23, 0),
        end: DateTime(2026, 12, 17, 6, 48),
        smartWakeTriggered: true,
        serviceRestarts: 2,
        qualityRating: 5,
        mood: MorningMood.energetic,
        energyLevel: 90,
        tags: ['Audio Hujan Rintik'],
        note: 'Tidur nyenyak walau ponsel sempat restart',
      );
      final restored = SleepSession.fromJson(session.toJson());
      expect(restored.id, 'sess_01');
      expect(restored.smartWakeTriggered, isTrue);
      expect(restored.serviceRestarts, 2);
      expect(restored.qualityRating, 5);
      expect(restored.mood, MorningMood.energetic);
      expect(restored.energyLevel, 90);
      expect(restored.tags, contains('Audio Hujan Rintik'));
    });

    test('SleepAnalyzer tetap akurat & menangani celah rekaman (gap) saat service di-restart OS', () {
      final start = DateTime(2026, 12, 16, 23, 0);
      final fullSamples = DemoDataGenerator.generate(
        start: start,
        minutes: 420,
        latency: 12,
        seed: 7,
      );
      // Simulasikan OS mematikan service selama 15 menit (menit ke-120 s/d 134 hilang)
      final gappedSamples = fullSamples
          .where((s) {
            final idx = s.time.difference(start).inMinutes;
            return idx < 120 || idx >= 135;
          })
          .toList();

      final report = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: 420)),
        samples: gappedSamples,
      );

      expect(report.timeInBedMinutes, 420);
      expect(report.recordedMinutes, 405); // 420 - 15 menit celah terdeteksi
      expect(report.coverage, closeTo(405 / 420 * 100, 0.1));
      expect(report.totalSleepMinutes, greaterThan(350));
      expect(report.stages.length, 420); // hipnogram tetap utuh tanpa crash
    });
  });

  // =========================================================================
  // 3. PENGUJIAN AKURASI LAPORAN METRIK ISTIRAHAT & 4 PILAR SKOR TIDUR
  // =========================================================================
  group('Fokus Uji 3: Akurasi Laporan Metrik Istirahat (SleepAnalyzer)', () {
    test('Kalkulasi durasi lintas tengah malam (23:15 -> 07:00 = 465 menit)', () {
      final sleep = DateTime(2026, 12, 16, 23, 15);
      final wake = DateTime(2026, 12, 16, 7, 0);
      final mins =
          SleepAnalyzer.calculateCrossMidnightDurationMinutes(sleep, wake);
      expect(mins, 465); // 7 jam 45 menit
    });

    test('Invariansi total menit: Awake + Light + Deep + REM == Time In Bed', () {
      final start = DateTime(2026, 12, 16, 22, 30);
      const duration = 480;
      final samples = DemoDataGenerator.generate(
        start: start,
        minutes: duration,
        latency: 15,
        wakeUps: const [200],
      );

      final r = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: duration)),
        samples: samples,
      );

      expect(r.timeInBedMinutes, duration);
      expect(
        r.awakeMinutes + r.lightMinutes + r.deepMinutes + r.remMinutes,
        r.timeInBedMinutes,
      );
      expect(
        r.lightMinutes + r.deepMinutes + r.remMinutes,
        r.totalSleepMinutes,
      );
      expect(r.sleepLatencyMinutes, inInclusiveRange(12, 20));
      expect(r.awakenings, greaterThanOrEqualTo(1));
      expect(r.deepMinutes, greaterThan(40));
      expect(r.remMinutes, greaterThan(30));
      expect(r.efficiency, closeTo(r.totalSleepMinutes / duration * 100, 0.01));
      expect(r.score, inInclusiveRange(70, 100));
    });

    test('Formula 4 Pilar PRD (40% Durasi, 25% Konsistensi, 20% Subjektif, 15% Gangguan)', () {
      final pillars = SleepAnalyzer.computePillars(
        totalSleepMinutes: 480, // 100% dari target 8 jam -> 100
        targetMinutes: 480,
        bedtimeDeviationMins: 10, // <= 15m -> 100
        subjectiveQualityRating: 5, // 5/5 -> 100
        awakenings: 0, // 0x -> 100
      );
      expect(pillars.durationScore, 100);
      expect(pillars.consistencyScore, 100);
      expect(pillars.subjectiveScore, 100);
      expect(pillars.disturbanceScore, 100);
      expect(pillars.weightedTotal, 100);

      // Uji tidur kurang & banyak gangguan
      final poor = SleepAnalyzer.computePillars(
        totalSleepMinutes: 240, // 4 jam -> 50
        targetMinutes: 480,
        bedtimeDeviationMins: 160, // jauh bergeser -> 35
        subjectiveQualityRating: 2, // 2/5 -> 40
        awakenings: 4, // 4x -> 40
      );
      // 50*0.4 + 35*0.25 + 40*0.2 + 40*0.15 = 20 + 8.75 + 8 + 6 = 42.75 -> 43
      expect(poor.weightedTotal, 43);
    });
  });
}
