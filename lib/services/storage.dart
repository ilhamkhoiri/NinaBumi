import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/sleep_models.dart';

/// Penyimpanan berbasis file JSON atomik. Dipakai bersama oleh isolate UI dan
/// isolate foreground service, sehingga data selalu dibaca langsung dari disk.
class Storage {
  Storage._();
  static Directory? _root;
  static Directory? _testOverride;

  /// Mengatur direktori penyimpanan khusus untuk pengujian terisolasi (Mobile Testing).
  static void overrideRootForTesting(Directory? testDir) {
    _testOverride = testDir;
    if (testDir != null) {
      if (!testDir.existsSync()) testDir.createSync(recursive: true);
      final samples = Directory('${testDir.path}/samples');
      if (!samples.existsSync()) samples.createSync(recursive: true);
    }
    _root = testDir;
  }

  static Future<Directory> root() async {
    if (_root != null) return _root!;
    if (_testOverride != null) {
      if (!_testOverride!.existsSync()) {
        _testOverride!.createSync(recursive: true);
      }
      final samples = Directory('${_testOverride!.path}/samples');
      if (!samples.existsSync()) samples.createSync(recursive: true);
      _root = _testOverride;
      return _root!;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/ninabumi');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final samples = Directory('${dir.path}/samples');
    if (!samples.existsSync()) samples.createSync(recursive: true);
    _root = dir;
    return dir;
  }

  static Future<File> _file(String name) async =>
      File('${(await root()).path}/$name');

  static Future<dynamic> _readJson(String name) async {
    final f = await _file(name);
    if (!f.existsSync()) return null;
    try {
      final txt = _testOverride != null
          ? f.readAsStringSync()
          : await f.readAsString();
      if (txt.trim().isEmpty) return null;
      return jsonDecode(txt);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeJson(String name, Object? data) async {
    final f = await _file(name);
    final payload = jsonEncode(data);
    if (_testOverride != null) {
      f.writeAsStringSync(payload, flush: true);
      return;
    }
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(payload, flush: true);
    await tmp.rename(f.path);
  }

  // ---------------- Profil Pengguna & Gamifikasi ----------------
  static Future<UserProfile> loadProfile() async {
    final j = await _readJson('profile.json');
    return j == null
        ? const UserProfile()
        : UserProfile.fromJson(Map<String, dynamic>.from(j));
  }

  static Future<void> saveProfile(UserProfile p) =>
      _writeJson('profile.json', p.toJson());

  // ---------------- Audio Favorit ----------------
  static Future<List<String>> loadFavoriteSounds() async {
    final j = await _readJson('favorite_sounds.json');
    if (j is! List) return ['rain'];
    return j.map((e) => e.toString()).toList();
  }

  static Future<void> saveFavoriteSounds(List<String> favs) =>
      _writeJson('favorite_sounds.json', favs);

  // ---------------- Alarm ----------------
  static Future<AlarmSettings> loadAlarm() async {
    final j = await _readJson('alarm.json');
    return j == null
        ? const AlarmSettings()
        : AlarmSettings.fromJson(Map<String, dynamic>.from(j));
  }

  static Future<void> saveAlarm(AlarmSettings s) =>
      _writeJson('alarm.json', s.toJson());

  static Future<void> saveAlarmState(AlarmState s) =>
      _writeJson('alarm_state.json', s.toJson());

  static Future<AlarmState> loadAlarmState() async {
    final j = await _readJson('alarm_state.json');
    return j == null
        ? const AlarmState()
        : AlarmState.fromJson(Map<String, dynamic>.from(j));
  }

  // ---------------- Sesi & Jurnal Tidur ----------------
  static Future<List<SleepSession>> loadSessions() async {
    final j = await _readJson('sessions.json');
    if (j is! List) return [];
    final list = j
        .map((e) => SleepSession.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    list.sort((a, b) => b.start.compareTo(a.start));
    return list;
  }

  static Future<void> _saveSessions(List<SleepSession> s) =>
      _writeJson('sessions.json', s.map((e) => e.toJson()).toList());

  static Future<void> upsertSession(SleepSession s) async {
    final list = await loadSessions();
    final idx = list.indexWhere((e) => e.id == s.id);
    if (idx >= 0) {
      list[idx] = s;
    } else {
      list.add(s);
    }
    await _saveSessions(list);
  }

  static Future<SleepSession?> getSession(String id) async {
    final list = await loadSessions();
    for (final s in list) {
      if (s.id == id) return s;
    }
    return null;
  }

  static Future<void> deleteSession(String id) async {
    final list = await loadSessions();
    list.removeWhere((e) => e.id == id);
    await _saveSessions(list);
    final f = await samplesFile(id);
    if (f.existsSync()) await f.delete();
  }

  /// Hapus seluruh sesi lokal & sampel sensor (digunakan saat logout akun
  /// agar data antar akun pengguna tetap terisolasi).
  static Future<void> clearSessions() async {
    final list = await loadSessions();
    for (final s in list) {
      final f = await samplesFile(s.id);
      if (f.existsSync()) {
        if (_testOverride != null) {
          f.deleteSync();
        } else {
          await f.delete();
        }
      }
    }
    await _saveSessions(const []);
  }

  /// Hapus hanya sesi pratinjau/simulasi (`isDemo == true`) saat pengguna
  /// beralih dari Mode Tamu ke akun Supabase terverifikasi.
  static Future<void> removeDemoSessions() async {
    final list = await loadSessions();
    final demos = list.where((e) => e.isDemo).toList();
    if (demos.isEmpty) return;
    for (final d in demos) {
      final f = await samplesFile(d.id);
      if (f.existsSync()) {
        if (_testOverride != null) {
          f.deleteSync();
        } else {
          await f.delete();
        }
      }
    }
    list.removeWhere((e) => e.isDemo);
    await _saveSessions(list);
  }

  static Future<void> clearAll() async {
    final dir = await root();
    if (dir.existsSync()) await dir.delete(recursive: true);
    _root = null;
    await root();
  }

  static Future<SleepSession?> activeSession() async {
    final list = await loadSessions();
    for (final s in list) {
      if (s.isActive) return s;
    }
    return null;
  }

  // ---------------- Sampel Sensor ----------------
  static Future<File> samplesFile(String sessionId) async =>
      File('${(await root()).path}/samples/$sessionId.csv');

  static Future<void> appendSample(String sessionId, SleepSample s) async {
    final f = await samplesFile(sessionId);
    await f.writeAsString(
      '${s.toLine()}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  static Future<void> writeSamples(
      String sessionId, List<SleepSample> samples) async {
    final f = await samplesFile(sessionId);
    final content = samples.map((e) => e.toLine()).join('\n');
    if (_testOverride != null) {
      f.writeAsStringSync(content, flush: true);
    } else {
      await f.writeAsString(content, flush: true);
    }
  }

  static Future<List<SleepSample>> loadSamples(String sessionId) async {
    final f = await samplesFile(sessionId);
    if (!f.existsSync()) return [];
    final lines =
        _testOverride != null ? f.readAsLinesSync() : await f.readAsLines();
    return lines.map(SleepSample.fromLine).whereType<SleepSample>().toList();
  }

  /// Ekspor seluruh Jurnal Tidur ke format CSV untuk dibagikan / diunduh.
  static Future<File> exportSessionsCsv(List<SleepSession> sessions) async {
    final dir = await root();
    final f = File('${dir.path}/ninabumi_jurnal_tidur.csv');
    final buf = StringBuffer();
    buf.writeln(
        'id,mulai_tidur,bangun_tidur,durasi_menit,kualitas_1_5,mood,energi_persen,terbangun,smart_wake,service_restarts,catatan');
    for (final s in sessions.where((e) => !e.isActive)) {
      final noteClean = (s.note ?? '').replaceAll('"', "'").replaceAll('\n', ' ');
      buf.writeln(
          '${s.id},${s.start.toIso8601String()},${s.end?.toIso8601String() ?? ''},${s.durationMinutes},${s.qualityRating ?? ''},${s.mood?.title ?? ''},${s.energyLevel ?? ''},${s.manualAwakenings ?? 0},${s.smartWakeTriggered},${s.serviceRestarts},"$noteClean"');
    }
    await f.writeAsString(buf.toString(), flush: true);
    return f;
  }
}
