import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../models/sleep_models.dart';

/// Ringkasan sesi tidur yang disinkronkan dari Smartwatch (Health Connect).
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
    required this.stages,
  });

  /// Konversi ke [SleepSession] agar langsung kompatibel dengan UI & Laporan Ninabumi.
  SleepSession toSleepSession() => SleepSession(
        id: 'hc_${startTime.millisecondsSinceEpoch}',
        start: startTime,
        end: endTime,
        sourceDevice: sourceDevice,
        syncedStages: stages,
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
/// Mi Fitness, Garmin, Fitbit, Google Fit) melalui Android Health Connect.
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
        if (Platform.isAndroid) HealthDataType.SLEEP_SESSION,
      ];

  Future<void> _ensureConfigured() async {
    if (!_isConfigured) {
      await _health.configure();
      _isConfigured = true;
    }
  }

  /// Cek ketersediaan & minta izin baca data tidur ke Android Health Connect.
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
              'Health Connect belum terpasang/aktif. Silakan instal atau aktifkan Health Connect di Play Store lalu coba lagi.',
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
            : 'Izin baca data tidur Health Connect ditolak oleh pengguna.',
      );
    } catch (e) {
      debugPrint('HealthSyncService permission error: $e');
      return (
        granted: false,
        message: 'Gagal mengakses Health Connect: $e',
      );
    }
  }

  /// Mengambil rekapan tidur (Deep, REM, Light, Awake) 48 jam terakhir dari smartwatch.
  Future<HealthSyncResult> fetchLatestSleepSession() async {
    final perm = await requestPermissions();
    if (!perm.granted) {
      return HealthSyncResult(success: false, message: perm.message);
    }

    try {
      final now = DateTime.now();
      final start = now.subtract(const Duration(hours: 48));

      final rawPoints = await _health.getHealthDataFromTypes(
        types: _sleepTypes,
        startTime: start,
        endTime: now,
      );

      final points = _health.removeDuplicates(rawPoints);
      if (points.isEmpty) {
        return const HealthSyncResult(
          success: false,
          message:
              'Belum ada data tidur 48 jam terakhir di Health Connect. Pastikan aplikasi smartwatch Anda (Samsung Health, Mi Fitness, Zepp, dll.) sudah terhubung ke Health Connect.',
        );
      }

      final stages = <SyncedStageBlock>[];
      int deepMin = 0, remMin = 0, lightMin = 0, awakeMin = 0;
      String sourceName = 'Smartwatch (Health Connect)';

      for (final p in points) {
        SleepStage? stage;
        switch (p.type) {
          case HealthDataType.SLEEP_DEEP:
            stage = SleepStage.deep;
            deepMin += p.dateTo.difference(p.dateFrom).inMinutes;
          case HealthDataType.SLEEP_REM:
            stage = SleepStage.rem;
            remMin += p.dateTo.difference(p.dateFrom).inMinutes;
          case HealthDataType.SLEEP_LIGHT:
            stage = SleepStage.light;
            lightMin += p.dateTo.difference(p.dateFrom).inMinutes;
          case HealthDataType.SLEEP_AWAKE:
            stage = SleepStage.awake;
            awakeMin += p.dateTo.difference(p.dateFrom).inMinutes;
          default:
            continue;
        }
        if (p.sourceName.isNotEmpty) sourceName = p.sourceName;
        stages.add(
          SyncedStageBlock(
            stage: stage,
            startTime: p.dateFrom,
            endTime: p.dateTo,
          ),
        );
      }

      if (stages.isEmpty) {
        return const HealthSyncResult(
          success: false,
          message:
              'Data sesi ditemukan, namun smartwatch belum menyediakan rincian fase tidur (REM/Deep/Light).',
        );
      }

      stages.sort((a, b) => a.startTime.compareTo(b.startTime));
      final sessionStart = stages.first.startTime;
      final sessionEnd = stages.last.endTime;
      final totalAsleep = deepMin + remMin + lightMin;
      final totalInBed = sessionEnd.difference(sessionStart).inMinutes;

      final efficiency = totalInBed > 0
          ? ((totalAsleep / totalInBed) * 100).clamp(0.0, 100.0)
          : 0.0;
      final latency = stages.first.stage == SleepStage.awake
          ? stages.first.durationMinutes
          : 0;
      final cycles = (totalAsleep / 90).round().clamp(1, 8);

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
        stages: stages,
      );

      return HealthSyncResult(
        success: true,
        message: 'Berhasil menyinkronkan data tidur dari $sourceName!',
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
