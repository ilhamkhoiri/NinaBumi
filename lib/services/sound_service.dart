import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Jenis suara alam yang disintesis langsung di perangkat (tanpa aset).
enum EarthSound { rain, ocean, wind, lullaby }

extension EarthSoundInfo on EarthSound {
  String get title => switch (this) {
        EarthSound.rain => 'Hujan Rimba',
        EarthSound.ocean => 'Ombak Pantai',
        EarthSound.wind => 'Angin Bukit',
        EarthSound.lullaby => 'Senandung Bumi',
      };
  String get subtitle => switch (this) {
        EarthSound.rain => 'Rintik hujan di dedaunan hutan',
        EarthSound.ocean => 'Debur ombak yang pelan dan teratur',
        EarthSound.wind => 'Semilir angin di padang rumput',
        EarthSound.lullaby => 'Nada pengantar tidur ala nina bobo',
      };
}

/// Pemutar suara relaksasi + timer tidur.
class SoundService extends ChangeNotifier {
  SoundService._();
  static final SoundService instance = SoundService._();

  final AudioPlayer _player = AudioPlayer();
  EarthSound? playing;
  bool loading = false;
  DateTime? stopAt;
  Timer? _timer;
  double volume = 0.7;

  Future<void> toggle(EarthSound s) async {
    if (playing == s) {
      await stop();
      return;
    }
    loading = true;
    notifyListeners();
    final path = await _ensureFile(s);
    await _player.stop();
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.setVolume(volume);
    await _player.play(DeviceFileSource(path));
    playing = s;
    loading = false;
    notifyListeners();
  }

  Future<void> setVolume(double v) async {
    volume = v;
    await _player.setVolume(v);
    notifyListeners();
  }

  void setTimer(int? minutes) {
    _timer?.cancel();
    if (minutes == null) {
      stopAt = null;
    } else {
      stopAt = DateTime.now().add(Duration(minutes: minutes));
      _timer = Timer(Duration(minutes: minutes), stop);
    }
    notifyListeners();
  }

  Future<void> stop() async {
    _timer?.cancel();
    stopAt = null;
    await _player.stop();
    playing = null;
    notifyListeners();
  }

  Future<String> _ensureFile(EarthSound s) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ninabumi_${s.name}_v1.wav');
    if (!f.existsSync()) {
      final bytes = await compute(synthesize, s.index);
      await f.writeAsBytes(bytes, flush: true);
    }
    return f.path;
  }
}

const int _rate = 22050;
const int _seconds = 24;

/// Sintesis audio (dijalankan di isolate terpisah via compute).
Uint8List synthesize(int soundIndex) {
  final sound = EarthSound.values[soundIndex];
  final n = _rate * _seconds;
  final data = Float64List(n);
  final rnd = math.Random(soundIndex + 1);
  switch (sound) {
    case EarthSound.rain:
      // Pink noise (Paul Kellet) + tetesan acak.
      double b0 = 0, b1 = 0, b2 = 0;
      for (var i = 0; i < n; i++) {
        final w = rnd.nextDouble() * 2 - 1;
        b0 = 0.99765 * b0 + w * 0.0990460;
        b1 = 0.96300 * b1 + w * 0.2965164;
        b2 = 0.57000 * b2 + w * 1.0526913;
        data[i] = (b0 + b1 + b2 + w * 0.1848) * 0.18;
      }
      for (var k = 0; k < _seconds * 25; k++) {
        final pos = rnd.nextInt(n - 2000);
        final amp = 0.05 + rnd.nextDouble() * 0.12;
        for (var j = 0; j < 1500; j++) {
          data[pos + j] += (rnd.nextDouble() * 2 - 1) * amp * math.exp(-j / 180);
        }
      }
    case EarthSound.ocean:
      double brown = 0;
      for (var i = 0; i < n; i++) {
        brown = (brown + (rnd.nextDouble() * 2 - 1) * 0.02) * 0.998;
        final t = i / _rate;
        // Gelombang setiap 8 detik (24 detik habis dibagi -> loop mulus).
        final wave = math.pow(math.sin(math.pi * t / 8), 2).toDouble();
        data[i] = brown * (0.25 + 0.75 * wave) * 3.2;
      }
    case EarthSound.wind:
      double brown = 0, lp = 0;
      for (var i = 0; i < n; i++) {
        brown = (brown + (rnd.nextDouble() * 2 - 1) * 0.02) * 0.997;
        final t = i / _rate;
        final gust = 0.55 +
            0.3 * math.sin(2 * math.pi * t / 12) +
            0.15 * math.sin(2 * math.pi * t / 6 + 1);
        final white = rnd.nextDouble() * 2 - 1;
        lp += (white - lp) * (0.02 + 0.03 * gust);
        data[i] = (brown * 2.2 + lp * 0.9) * gust;
      }
    case EarthSound.lullaby:
      // Pentatonik C mayor, tempo pelan, 3/4 seperti lagu nina bobo.
      const notes = [
        67, 64, 67, 64, 67, 69, 67, 65, 64, 62, 60, 62, //
        64, 62, 60, 62, 64, 67, 64, 62, 60, 60, 60, 60,
      ];
      const beat = 1.0; // detik per nada
      for (var k = 0; k < notes.length; k++) {
        final f = 440 * math.pow(2, (notes[k] - 69) / 12);
        final start = (k * beat * _rate).round();
        final len = (beat * 1.8 * _rate).round();
        for (var j = 0; j < len && start + j < n; j++) {
          final t = j / _rate;
          final env = math.min(1, t / 0.06) * math.exp(-t * 2.2);
          final s = math.sin(2 * math.pi * f * t) * 0.6 +
              math.sin(2 * math.pi * f * 2 * t) * 0.12 +
              math.sin(2 * math.pi * f * 0.5 * t) * 0.18;
          data[start + j] += s * env * 0.35;
        }
      }
      // Dengungan latar lembut (drone C).
      for (var i = 0; i < n; i++) {
        final t = i / _rate;
        data[i] += math.sin(2 * math.pi * 130.81 * t) * 0.03 +
            math.sin(2 * math.pi * 196.0 * t) * 0.02;
      }
  }
  // Normalisasi + fade ujung singkat agar loop tidak "klik".
  var peak = 0.0;
  for (final v in data) {
    peak = math.max(peak, v.abs());
  }
  final gain = peak == 0 ? 1.0 : 0.85 / peak;
  const fade = 2000;
  final pcm = Int16List(n);
  for (var i = 0; i < n; i++) {
    var v = data[i] * gain;
    if (i < fade) v *= i / fade;
    if (i > n - fade) v *= (n - i) / fade;
    pcm[i] = (v.clamp(-1.0, 1.0) * 32767).round();
  }
  return _wav(pcm);
}

Uint8List _wav(Int16List pcm) {
  final dataLen = pcm.length * 2;
  final b = BytesBuilder();
  final h = ByteData(44);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      h.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  h.setUint32(4, 36 + dataLen, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, _rate, Endian.little);
  h.setUint32(28, _rate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  str(36, 'data');
  h.setUint32(40, dataLen, Endian.little);
  b.add(h.buffer.asUint8List());
  b.add(pcm.buffer.asUint8List());
  return b.toBytes();
}
