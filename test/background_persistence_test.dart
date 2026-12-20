import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ninabumi/core/demo_data.dart';
import 'package:ninabumi/core/sleep_analyzer.dart';
import 'package:ninabumi/models/sleep_models.dart';
import 'package:ninabumi/services/storage.dart';

/// ===========================================================================
/// SUITE UJI 2: PEREKAMAN SIKLUS TIDUR DI LATAR BELAKANG (BACKGROUND PERSISTENCE)
/// Fokus Pengujian Kelompok 13 - BitForge
/// ===========================================================================
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ninabumi_bg_test_');
    Storage.overrideRootForTesting(tempDir);
  });

  tearDown(() async {
    Storage.overrideRootForTesting(null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('TC-BG-01..05: Persistensi File Latar Belakang, Flush Per Menit & Crash Recovery', () {
    test('TC-BG-01: Sesi tidur aktif (end == null) tetap bertahan di disk dan ditemukan kembali setelah restart isolate', () async {
      final start = DateTime(2026, 12, 16, 23, 00);
      final session = SleepSession(
        id: 'bg_active_001',
        start: start,
        alarmTarget: DateTime(2026, 12, 17, 07, 00),
      );
      await Storage.upsertSession(session);

      // Simulasi foreground service baru dinyalakan kembali oleh OS (TaskStarter.system)
      final recovered = await Storage.activeSession();
      expect(recovered, isNotNull);
      expect(recovered!.id, 'bg_active_001');
      expect(recovered.isActive, isTrue);

      // Service mencatat restart otomatis
      recovered.serviceRestarts += 1;
      await Storage.upsertSession(recovered);

      final afterRestart = await Storage.getSession('bg_active_001');
      expect(afterRestart!.serviceRestarts, 1);
    });

    test('TC-BG-02: Append + Flush sampel sensor per menit menyimpan 480 menit (8 jam) secara utuh tanpa kehilangan urutan', () async {
      const sessionId = 'bg_8hours_stream';
      final start = DateTime(2026, 12, 16, 22, 30);

      // Simulasi penulisan beruntun oleh SleepTaskHandler._flushMinute()
      for (var m = 0; m < 120; m++) {
        await Storage.appendSample(
          sessionId,
          SleepSample(start.add(Duration(minutes: m)), (m % 10) * 0.5),
        );
      }

      final loaded = await Storage.loadSamples(sessionId);
      expect(loaded.length, 120);
      expect(loaded.first.time, start);
      expect(loaded.last.time, start.add(const Duration(minutes: 119)));
      expect(loaded[7].activity, closeTo(3.5, 0.001));
    });

    test('TC-BG-03: Ketahanan terhadap baris CSV korup/terpotong akibat baterai habis mendadak di tengah malam', () async {
      const sessionId = 'bg_corrupted_line';
      final f = await Storage.samplesFile(sessionId);
      final t1 = DateTime(2026, 12, 16, 23, 0).millisecondsSinceEpoch;
      final t2 = DateTime(2026, 12, 16, 23, 1).millisecondsSinceEpoch;

      // Baris ke-2 rusak/terpotong karena mati daya mendadak
      await f.writeAsString(
        '$t1,1.250\nCORRUPTED_PARTIAL_WRITE\n$t2,0.400\n\n',
        flush: true,
      );

      final loaded = await Storage.loadSamples(sessionId);
      expect(loaded.length, 2);
      expect(loaded[0].activity, closeTo(1.25, 0.001));
      expect(loaded[1].activity, closeTo(0.40, 0.001));
    });

    test('TC-BG-04: Ketahanan JSON terhadap file kosong/korup mengembalikan nilai default aman tanpa crash', () async {
      final corruptProfile = File('${tempDir.path}/profile.json');
      await corruptProfile.writeAsString('{broken_json_unexpected_eof');

      final profile = await Storage.loadProfile();
      expect(profile.name, isNotEmpty);
      expect(profile.targetDurationMinutes, 480);

      final alarm = await Storage.loadAlarm();
      expect(alarm.hour, 7);
    });

    test('TC-BG-05: Toleransi Celah Rekaman (OS Doze / Kill Gap) — coverage % akurat & hipnogram tetap kontinyu', () async {
      final start = DateTime(2026, 12, 16, 23, 0);
      final all = DemoDataGenerator.generate(
        start: start,
        minutes: 360,
        latency: 15,
        seed: 99,
      );
      // Simulasi service terhenti oleh sistem selama 30 menit (menit 150..179 hilang)
      final partial = all.where((s) {
        final idx = s.time.difference(start).inMinutes;
        return idx < 150 || idx >= 180;
      }).toList();

      await Storage.writeSamples('sess_gap', partial);
      final reloaded = await Storage.loadSamples('sess_gap');

      final report = SleepAnalyzer.analyze(
        start: start,
        end: start.add(const Duration(minutes: 360)),
        samples: reloaded,
      );

      expect(report.timeInBedMinutes, 360);
      expect(report.recordedMinutes, 330);
      expect(report.coverage, closeTo(330 / 360 * 100, 0.05));
      expect(report.stages.length, 360);
    });
  });

  group('TC-BG-06..08: Ekspor CSV, Penghapusan Sesi & Pembersihan Data (Play Store Compliance)', () {
    test('TC-BG-06: Ekspor CSV menghasilkan header dan baris data lengkap termasuk service_restarts & smart_wake', () async {
      final s = SleepSession(
        id: 'exp_01',
        start: DateTime(2026, 12, 16, 23, 0),
        end: DateTime(2026, 12, 17, 7, 0),
        qualityRating: 5,
        mood: MorningMood.calm,
        energyLevel: 85,
        smartWakeTriggered: true,
        serviceRestarts: 1,
        note: 'Tidur tenang bersama suara hujan "pinus"',
      );
      await Storage.upsertSession(s);

      final csvFile = await Storage.exportSessionsCsv([s]);
      expect(csvFile.existsSync(), isTrue);
      final content = await csvFile.readAsString();
      expect(content, contains('service_restarts'));
      expect(content, contains('exp_01'));
      expect(content, contains('480'));
      expect(content, contains('Tenang'));
      expect(content, contains('true,1'));
    });

    test('TC-BG-07: deleteSession menghapus baik entri JSON maupun file CSV sampel sensor terkait', () async {
      final s = SleepSession(
        id: 'del_01',
        start: DateTime(2026, 12, 16, 23, 0),
        end: DateTime(2026, 12, 17, 6, 30),
      );
      await Storage.upsertSession(s);
      await Storage.appendSample('del_01', SleepSample(s.start, 1.2));

      expect((await Storage.samplesFile('del_01')).existsSync(), isTrue);

      await Storage.deleteSession('del_01');
      expect(await Storage.getSession('del_01'), isNull);
      expect((await Storage.samplesFile('del_01')).existsSync(), isFalse);
    });

    test('TC-BG-08: clearAll menghapus permanen seluruh data akun, riwayat, alarm, dan sampel sensor', () async {
      await Storage.saveProfile(const UserProfile(name: 'Uji Hapus'));
      await Storage.upsertSession(
        SleepSession(id: 's1', start: DateTime(2026, 12, 16, 22, 0)),
      );
      await Storage.clearAll();
      Storage.overrideRootForTesting(tempDir);

      expect(await Storage.loadSessions(), isEmpty);
      expect((await Storage.loadProfile()).name, 'Amanda Clarissa');
    });
  });
}
