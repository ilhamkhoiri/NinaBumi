import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/sleep_models.dart';

/// Penyimpanan berbasis file JSON. Dipakai bersama oleh isolate UI dan
/// isolate foreground service, sehingga data selalu dibaca langsung dari
/// disk (tanpa cache) agar konsisten antar-isolate.
class Storage {
  Storage._();
  static Directory? _root;

  static Future<Directory> root() async {
    if (_root != null) return _root!;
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
      final txt = await f.readAsString();
      if (txt.trim().isEmpty) return null;
      return jsonDecode(txt);
    } catch (_) {
      return null;
    }
  }

  /// Tulis atomik (tulis ke .tmp lalu rename) agar tidak korup bila
  /// proses dimatikan sistem di tengah penulisan.
  static Future<void> _writeJson(String name, Object? data) async {
    final f = await _file(name);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(f.path);
  }

  // ---------------- Alarm ----------------
  static Future<AlarmSettings> loadAlarm() async {
    final j = await _readJson('alarm.json');
    return j == null
        ? const AlarmSettings()
        : AlarmSettings.fromJson(Map<String, dynamic>.from(j));
  }

  static Future<void> saveAlarm(AlarmSettings s) =>
      _writeJson('alarm.json', s.toJson());

  // ---------------- Sesi ----------------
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

  static Future<void> clearAll() async {
    final dir = await root();
    if (dir.existsSync()) await dir.delete(recursive: true);
    _root = null;
    await root();
  }

  /// Sesi yang sedang berjalan (belum ada waktu selesai).
  static Future<SleepSession?> activeSession() async {
    final list = await loadSessions();
    for (final s in list) {
      if (s.isActive) return s;
    }
    return null;
  }

  // ---------------- Sampel ----------------
  static Future<File> samplesFile(String sessionId) async =>
      File('${(await root()).path}/samples/$sessionId.csv');

  static Future<void> appendSample(String sessionId, SleepSample s) async {
    final f = await samplesFile(sessionId);
    await f.writeAsString('${s.toLine()}\n',
        mode: FileMode.append, flush: true);
  }

  static Future<void> writeSamples(
      String sessionId, List<SleepSample> samples) async {
    final f = await samplesFile(sessionId);
    await f.writeAsString(samples.map((e) => e.toLine()).join('\n'),
        flush: true);
  }

  static Future<List<SleepSample>> loadSamples(String sessionId) async {
    final f = await samplesFile(sessionId);
    if (!f.existsSync()) return [];
    final lines = await f.readAsLines();
    return lines
        .map(SleepSample.fromLine)
        .whereType<SleepSample>()
        .toList();
  }

  // ---------------- Status alarm ----------------
  /// Status runtime alarm (target berikutnya, sedang berbunyi, dsb).
  /// Ditulis oleh UI maupun service, sehingga selalu dibaca dari disk.
  static Future<void> saveAlarmState(AlarmState s) =>
      _writeJson('alarm_state.json', s.toJson());

  static Future<AlarmState> loadAlarmState() async {
    final j = await _readJson('alarm_state.json');
    return j == null
        ? const AlarmState()
        : AlarmState.fromJson(Map<String, dynamic>.from(j));
  }
}
