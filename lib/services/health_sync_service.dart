import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../models/sleep_models.dart';

/// Ringkasan sesi tidur murni yang disinkronkan dari Smartwatch (Health Connect).
class SyncedSleepSummary {
  final String sourceDevice;
  final DateTime startTime;
  final DateTime endTime;
  final int deepMinutes;
  final int remMinutes;
  final int lightMinutes;
  final int awakeMinutes;
  final double efficiencyPercent;
  final int latencyMinutes;
  final int cyclesCount;
  final int? avgHeartRateBpm;
  final int? minHeartRateBpm;
  final List<SyncedStageBlock> stages;

  const SyncedSleepSummary({
    required this.sourceDevice,
    required this.startTime,
    required this.endTime,
    required this.deepMinutes,
    required this.remMinutes,
    required this.lightMinutes,
    required this.awakeMinutes,
    required this.efficiencyPercent,
    required this.latencyMinutes,
    required this.cyclesCount,
    this.avgHeartRateBpm,
    this.minHeartRateBpm,
    required this.stages,
  });

  /// Konversi ke [SleepSession] murni Smartwatch.
  SleepSession toSleepSession() => SleepSession(
        id: 'hc_${startTime.millisecondsSinceEpoch}',
        start: startTime,
        end: endTime,
        sourceDevice: sourceDevice,
        syncedStages: stages,
        avgHeartRateBpm: avgHeartRateBpm,
        minHeartRateBpm: minHeartRateBpm,
        isManualEntry: false,
        tags: ['Smartwatch: $sourceDevice'],
        note: 'Disinkronkan otomatis dari $sourceDevice via Health Connect',
      );
}

/// Hasil permintaan sinkronisasi Health Connect agar UI bisa menampilkan pesan jelas.
class HealthSyncResult {
  final bool success;
  final String message;
  final SyncedSleepSummary? summary;

  const HealthSyncResult({
    required this.success,
    required this.message,
    this.summary,
  });
}

/// Service penghubung Smartwatch general (Samsung Health, Zepp/Amazfit,
/// Mi Fitness, Garmin, Fitbit, Google Fit, Huawei via Health Sync) melalui
/// Android Health Connect.
class HealthSyncService {
  HealthSyncService._();
  static final HealthSyncService instance = HealthSyncService._();

  final Health _health = Health();
  bool _isConfigured = false;

  List<HealthDataType> get _sleepTypes => [
        HealthDataType.SLEEP_DEEP,
        HealthDataType.SLEEP_REM,
        HealthDataType.SLEEP_LIGHT,
        HealthDataType.SLEEP_AWAKE,
        HealthDataType.SLEEP_ASLEEP,
        if (Platform.isAndroid) HealthDataType.SLEEP_SESSION,
        HealthDataType.HEART_RATE,
      ];

  Future<void> _ensureConfigured() async {
    if (!_isConfigured) {
      await _health.configure();
      _isConfigured = true;
    }
  }

  /// Cek ketersediaan & minta izin baca data tidur + detak jantung ke Health Connect.
  Future<({bool granted, String message})> requestPermissions() async {
    if (!Platform.isAndroid) {
      return (
        granted: false,
        message: 'Health Connect hanya tersedia di perangkat Android.',
      );
    }

    try {
      await _ensureConfigured();
      final status = await _health.getHealthConnectSdkStatus();
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        await _health.installHealthConnect();
        return (
          granted: false,
          message:
              'Health Connect belum terpasang atau belum aktif. Instal/aktifkan Google Health Connect dari Play Store, serta pastikan Kunci Layar (PIN/Pola) aktif untuk enkripsi perangkat.',
        );
      }

      final permissions =
          List.filled(_sleepTypes.length, HealthDataAccess.READ);
      final hasPerm = await _health.hasPermissions(
        _sleepTypes,
        permissions: permissions,
      );
      if (hasPerm == true) {
        return (granted: true, message: 'Izin Health Connect aktif.');
      }

      final ok = await _health.requestAuthorization(
        _sleepTypes,
        permissions: permissions,
      );
      return (
        granted: ok,
        message: ok
            ? 'Izin Health Connect berhasil diberikan.'
            : 'Izin Health Connect belum diberikan. Jika muncul pesan "Enkripsi perangkat", aktifkan Kunci Layar (PIN/Pola) di Pengaturan Keamanan HP Android Anda terlebih dahulu.',
      );
    } catch (e) {
      debugPrint('HealthSyncService permission error: $e');
      final errText = e.toString().toLowerCase();
      if (errText.contains('encrypt') || errText.contains('security')) {
        return (
          granted: false,
          message:
              'Health Connect mewajibkan enkripsi perangkat. Aktifkan Kunci Layar (PIN/Pola/Sandi) di Pengaturan Keamanan HP Android Anda (jangan gunakan emulator tanpa enkripsi seperti LDPlayer).',
        );
      }
      return (
        granted: false,
        message:
            'Gagal mengakses Health Connect ($e). Pastikan Kunci Layar (PIN/Pola) aktif di perangkat Android Anda.',
      );
    }
  }

  /// Mengambil 1 sesi rekapan tidur terbaru yang utuh dalam 72 jam terakhir
  /// dari Smartwatch (REM, Deep, Light, Awake + Detak Jantung Tidur).
  Future<HealthSyncResult> fetchLatestSleepSession() async {
    final perm = await requestPermissions();
    if (!perm.granted) {
      return HealthSyncResult(success: false, message: perm.message);
    }

    try {
      final now = DateTime.now();
      final lookbackStart = now.subtract(const Duration(hours: 72));

      final rawPoints = await _health.getHealthDataFromTypes(
        types: _sleepTypes,
        startTime: lookbackStart,
        endTime: now,
      );

      final points = _health.removeDuplicates(rawPoints);
      if (points.isEmpty) {
        return const HealthSyncResult(
          success: false,
          message:
              'Belum ada data tidur 72 jam terakhir di Health Connect. Pastikan aplikasi pendamping smartwatch Anda (Samsung Health, Mi Fitness, Zepp, Fitbit, Garmin) sudah mengaktifkan sinkronisasi ke Health Connect.',
        );
      }

      final granularStages = <SyncedStageBlock>[];
      final fallbackAsleep = <SyncedStageBlock>[];
      final hrPoints = <HealthDataPoint>[];
      String sourceName = 'Smartwatch (Health Connect)';

      for (final p in points) {
        if (p.type == HealthDataType.HEART_RATE) {
          hrPoints.add(p);
          continue;
        }
        SleepStage? stage;
        var isFallback = false;
        switch (p.type) {
          case HealthDataType.SLEEP_DEEP:
            stage = SleepStage.deep;
          case HealthDataType.SLEEP_REM:
            stage = SleepStage.rem;
          case HealthDataType.SLEEP_LIGHT:
            stage = SleepStage.light;
          case HealthDataType.SLEEP_AWAKE:
            stage = SleepStage.awake;
          case HealthDataType.SLEEP_ASLEEP:
          case HealthDataType.SLEEP_SESSION:
            stage = SleepStage.light;
            isFallback = true;
          default:
            continue;
        }
        if (p.dateTo.isAfter(p.dateFrom)) {
          if (p.sourceName.isNotEmpty) sourceName = p.sourceName;
          final block = SyncedStageBlock(
            stage: stage,
            startTime: p.dateFrom.toLocal(),
            endTime: p.dateTo.toLocal(),
          );
          if (isFallback) {
            fallbackAsleep.add(block);
          } else {
            granularStages.add(block);
          }
        }
      }

      final candidateBlocks =
          granularStages.isNotEmpty ? granularStages : fallbackAsleep;
      if (candidateBlocks.isEmpty) {
        return const HealthSyncResult(
          success: false,
          message:
              'Data sesi ditemukan, namun smartwatch belum menuliskan durasi tidur yang valid ke Health Connect.',
        );
      }

      // Urutkan & kelompokkan menjadi sesi tidur terpisah jika jeda > 3 jam,
      // lalu ambil 1 sesi tidur TERBARU (mencegah penggabungan 2 malam berbeda!).
      candidateBlocks.sort((a, b) => a.startTime.compareTo(b.startTime));
      final clusters = <List<SyncedStageBlock>>[
        [candidateBlocks.first]
      ];
      DateTime clusterMaxEnd = candidateBlocks.first.endTime;

      for (var i = 1; i < candidateBlocks.length; i++) {
        final b = candidateBlocks[i];
        if (b.startTime.difference(clusterMaxEnd).inMinutes > 180) {
          clusters.add([b]);
          clusterMaxEnd = b.endTime;
        } else {
          clusters.last.add(b);
          if (b.endTime.isAfter(clusterMaxEnd)) clusterMaxEnd = b.endTime;
        }
      }

      final latestStages = clusters.last;
      int deepMin = 0, remMin = 0, lightMin = 0, awakeMin = 0;
      for (final s in latestStages) {
        final mins = s.durationMinutes;
        switch (s.stage) {
          case SleepStage.deep:
            deepMin += mins;
          case SleepStage.rem:
            remMin += mins;
          case SleepStage.light:
            lightMin += mins;
          case SleepStage.awake:
            awakeMin += mins;
        }
      }

      final sessionStart = latestStages.first.startTime;
      final sessionEnd = latestStages
          .map((e) => e.endTime)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      final totalAsleep = deepMin + remMin + lightMin;
      final totalInBed = math.max(1, sessionEnd.difference(sessionStart).inMinutes);

      // Hitung rata-rata & minimum Detak Jantung selama rentang sesi tidur tersebut
      int? avgHr;
      int? minHr;
      final sessionHrValues = <double>[];
      for (final hp in hrPoints) {
        final t = hp.dateFrom.toLocal();
        if (!t.isBefore(sessionStart) && !t.isAfter(sessionEnd)) {
          final val = hp.value;
          if (val is NumericHealthValue) {
            final bpm = val.numericValue.toDouble();
            if (bpm >= 30 && bpm <= 220) sessionHrValues.add(bpm);
          }
        }
      }
      if (sessionHrValues.isNotEmpty) {
        final sum = sessionHrValues.reduce((a, b) => a + b);
        avgHr = (sum / sessionHrValues.length).round();
        minHr = sessionHrValues.reduce(math.min).round();
      }

      final efficiency = ((totalAsleep / totalInBed) * 100).clamp(0.0, 100.0);
      final latency = latestStages.first.stage == SleepStage.awake
          ? latestStages.first.durationMinutes
          : 0;
      final cycles = totalAsleep == 0 ? 0 : (totalAsleep / 90).round().clamp(1, 8);

      final summary = SyncedSleepSummary(
        sourceDevice: sourceName,
        startTime: sessionStart,
        endTime: sessionEnd,
        deepMinutes: deepMin,
        remMinutes: remMin,
        lightMinutes: lightMin,
        awakeMinutes: awakeMin,
        efficiencyPercent: double.parse(efficiency.toStringAsFixed(1)),
        latencyMinutes: latency,
        cyclesCount: cycles,
        avgHeartRateBpm: avgHr,
        minHeartRateBpm: minHr,
        stages: latestStages,
      );

      return HealthSyncResult(
        success: true,
        message: 'Berhasil menyinkronkan data tidur murni dari $sourceName!',
        summary: summary,
      );
    } catch (e) {
      debugPrint('HealthSyncService fetch error: $e');
      return HealthSyncResult(
        success: false,
        message: 'Gagal membaca data Health Connect: $e',
      );
    }
  }
}
