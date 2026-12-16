import 'package:flutter_test/flutter_test.dart';
import 'package:ninabumi/core/smart_alarm_logic.dart';
import 'package:ninabumi/models/sleep_models.dart';

/// ===========================================================================
/// SUITE UJI 1: PENJADWALAN ALARM PINTAR (SMART ALARM SCHEDULING)
/// Fokus Pengujian Kelompok 13 - BitForge
/// ===========================================================================
void main() {
  group('TC-ALARM-01..05: Kalkulasi Waktu Alarm Berikutnya & Siklus Sirkadian', () {
    test('TC-ALARM-01: Alarm di hari yang sama bila waktu target belum terlewati', () {
      final now = DateTime(2026, 12, 16, 05, 15);
      final target = SmartAlarmLogic.nextAlarmTime(now, 07, 00);
      expect(target, DateTime(2026, 12, 16, 07, 00));
    });

    test('TC-ALARM-02: Alarm bergeser ke esok hari bila waktu target sudah lewat (lintas tengah malam)', () {
      final now = DateTime(2026, 12, 16, 22, 45);
      final target = SmartAlarmLogic.nextAlarmTime(now, 06, 30);
      expect(target, DateTime(2026, 12, 17, 06, 30));
    });

    test('TC-ALARM-03: Boundary test saat waktu sekarang tepat sama dengan jam alarm -> dijadwalkan besok', () {
      final now = DateTime(2026, 12, 16, 07, 00);
      final target = SmartAlarmLogic.nextAlarmTime(now, 07, 00);
      expect(target, DateTime(2026, 12, 17, 07, 00));
    });

    test('TC-ALARM-04: Kalkulasi windowStart untuk jendela 0, 20, 30, dan 45 menit', () {
      final target = DateTime(2026, 12, 17, 07, 00);
      expect(SmartAlarmLogic.windowStart(target, 0), DateTime(2026, 12, 17, 07, 00));
      expect(SmartAlarmLogic.windowStart(target, 20), DateTime(2026, 12, 17, 06, 40));
      expect(SmartAlarmLogic.windowStart(target, 30), DateTime(2026, 12, 17, 06, 30));
      expect(SmartAlarmLogic.windowStart(target, 45), DateTime(2026, 12, 17, 06, 15));
    });

    test('TC-ALARM-05: Rekomendasi jam tidur ideal berdasarkan 6, 5, dan 4 siklus 90 menit (+15m latensi)', () {
      final wake = DateTime(2026, 12, 17, 07, 00);
      final beds = SmartAlarmLogic.suggestedBedtimes(wake);
      expect(beds, [
        DateTime(2026, 12, 16, 21, 45), // 6 siklus (9j 15m)
        DateTime(2026, 12, 16, 23, 15), // 5 siklus (7j 45m)
        DateTime(2026, 12, 17, 00, 45), // 4 siklus (6j 15m)
      ]);
    });
  });

  group('TC-ALARM-06..12: Keputusan Pemicu Smart Wake vs Hard Wake', () {
    final target = DateTime(2026, 12, 17, 07, 00);

    test('TC-ALARM-06: Tidak berbunyi (none) sebelum masuk jendela bangun pintar meskipun ada gerakan besar', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 39), // 1 menit sebelum window 20m (06:40)
        target: target,
        windowMinutes: 20,
        recentActivity: const [12.0, 15.0, 10.0],
      );
      expect(decision, AlarmDecision.none);
    });

    test('TC-ALARM-07: Menahan alarm (none) di dalam jendela pintar saat fase Tidur Nyenyak (Deep Sleep)', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 45),
        target: target,
        windowMinutes: 20,
        recentActivity: const [0.1, 0.2, 0.3], // rata-rata 0.2 < 1.5
      );
      expect(decision, AlarmDecision.none);
    });

    test('TC-ALARM-08: Memicu smartWake tepat di awal jendela saat rata-rata gerakan >= ambang tidur ringan (1.5)', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 40),
        target: target,
        windowMinutes: 20,
        recentActivity: const [1.5, 1.6, 1.5],
      );
      expect(decision, AlarmDecision.smartWake);
    });

    test('TC-ALARM-09: Memicu smartWake saat terjadi lonjakan gerakan mendadak (movementSpike >= 8.0)', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 50),
        target: target,
        windowMinutes: 20,
        recentActivity: const [0.1, 0.1, 8.2], // mean < 3, tetapi ada spike berbalik badan
      );
      expect(decision, AlarmDecision.smartWake);
    });

    test('TC-ALARM-10: Tidak memicu smartWake bila sampel sensor kurang dari 2 menit (cegah false positive awal)', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 50),
        target: target,
        windowMinutes: 20,
        recentActivity: const [5.0],
      );
      expect(decision, AlarmDecision.none);
    });

    test('TC-ALARM-11: Saat windowMinutes = 0 (alarm biasa / snooze), smartWake dinonaktifkan hingga jam target', () {
      final decision = SmartAlarmLogic.decide(
        now: DateTime(2026, 12, 17, 06, 59),
        target: target,
        windowMinutes: 0,
        recentActivity: const [9.0, 9.0, 9.0],
      );
      expect(decision, AlarmDecision.none);
    });

    test('TC-ALARM-12: Jaminan Hard Wake tepat atau setelah jam target walaupun pengguna masih tidur sangat nyenyak', () {
      final exact = SmartAlarmLogic.decide(
        now: target,
        target: target,
        windowMinutes: 20,
        recentActivity: const [0.0, 0.0, 0.0],
      );
      final late1m = SmartAlarmLogic.decide(
        now: target.add(const Duration(minutes: 1)),
        target: target,
        windowMinutes: 20,
        recentActivity: const [],
      );
      expect(exact, AlarmDecision.hardWake);
      expect(late1m, AlarmDecision.hardWake);
    });
  });

  group('TC-ALARM-13..15: State Anti-Double-Fire, Snooze & Wake-Up Mission', () {
    test('TC-ALARM-13: AlarmState.alreadyFired mencegah alarm berbunyi dua kali pada target yang sama', () {
      final target = DateTime(2026, 12, 17, 07, 00);
      const initial = AlarmState(nextTarget: null);
      expect(initial.alreadyFired, isFalse);

      final scheduled = AlarmState(nextTarget: target);
      expect(scheduled.alreadyFired, isFalse);

      final fired = scheduled.fired(
        smart: true,
        at: DateTime(2026, 12, 17, 06, 47),
      );
      expect(fired.ringing, isTrue);
      expect(fired.smart, isTrue);
      expect(fired.alreadyFired, isTrue);

      // Serialisasi JSON mempertahankan status anti-double-fire
      final restored = AlarmState.fromJson(fired.toJson());
      expect(restored.alreadyFired, isTrue);
      expect(restored.ringing, isTrue);
      expect(restored.smart, isTrue);
    });

    test('TC-ALARM-14: Pengaturan AlarmSettings menyimpan seluruh tipe WakeMissionType & batas Snooze', () {
      for (final mission in WakeMissionType.values) {
        final cfg = AlarmSettings(
          enabled: true,
          hour: 6,
          minute: 30,
          repeatDays: const [1, 2, 3, 4, 5],
          smartWindowMinutes: 30,
          missionType: mission,
          snoozeMinutes: 10,
          maxSnoozeCount: 2,
        );
        final parsed = AlarmSettings.fromJson(cfg.toJson());
        expect(parsed.missionType, mission);
        expect(parsed.smartWindowMinutes, 30);
        expect(parsed.snoozeMinutes, 10);
        expect(parsed.maxSnoozeCount, 2);
        expect(parsed.repeatDays, [1, 2, 3, 4, 5]);
      }
    });

    test('TC-ALARM-15: sleepOpportunity menghitung sisa kesempatan waktu tidur dengan benar', () {
      const cfg = AlarmSettings(hour: 7, minute: 0);
      final opp = SmartAlarmLogic.sleepOpportunity(
        DateTime(2026, 12, 16, 23, 0),
        cfg,
      );
      expect(opp.inHours, 8);
      expect(opp.inMinutes, 480);
    });
  });
}
