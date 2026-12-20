import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'storage.dart';

/// Katalog Suara Lelap Ninabumi (disintesis 100% on-device dalam format WAV).
enum EarthSound { rain, ocean, wind, delta, fireplace, lullaby }

extension EarthSoundInfo on EarthSound {
  String get title => switch (this) {
        EarthSound.rain => 'Hujan Malam di Hutan Pinus',
        EarthSound.ocean => 'Ombak Tenang Pantai Selatan',
        EarthSound.wind => 'Angin Sejuk Pegunungan',
        EarthSound.delta => 'Deep Delta Sleep Waves',
        EarthSound.fireplace => 'Suara Perapian Kayu Hangat',
        EarthSound.lullaby => 'Senandung Nina Bobo Bumi',
      };

  String get subtitle => switch (this) {
        EarthSound.rain => 'Frekuensi Suara Alami • Relaksasi Mendalam',
        EarthSound.ocean => 'Ritme pasang surut sedatif alami',
        EarthSound.wind => 'Desir angin lembut di padang rumput',
        EarthSound.delta => 'Binaural 432Hz • Memperdalam Fase Deep Sleep',
        EarthSound.fireplace => 'Kenyamanan akustik kayu meredakan stres',
        EarthSound.lullaby => 'Melodi pentatonik lembut pengantar lelap',
      };

  String get category => switch (this) {
        EarthSound.rain || EarthSound.ocean => 'Hujan & Air',
        EarthSound.wind || EarthSound.fireplace => 'Suasana Alam',
        EarthSound.delta || EarthSound.lullaby => 'Binaural & Melodi',
      };

  String get tag => switch (this) {
        EarthSound.rain => 'Tidur Cepat',
        EarthSound.ocean => 'Suara Alam',
        EarthSound.wind => 'Rileks',
        EarthSound.delta => 'Deep Sleep',
        EarthSound.fireplace => 'Kenyamanan',
        EarthSound.lullaby => 'Nina Bobo',
      };

  double get rating => switch (this) {
        EarthSound.rain => 4.9,
        EarthSound.ocean => 4.8,
        EarthSound.wind => 4.7,
        EarthSound.delta => 4.9,
        EarthSound.fireplace => 4.7,
        EarthSound.lullaby => 5.0,
      };

  int get recommendedMinutes => switch (this) {
        EarthSound.rain => 45,
        EarthSound.ocean => 60,
        EarthSound.wind => 30,
        EarthSound.delta => 30,
        EarthSound.fireplace => 40,
        EarthSound.lullaby => 25,
      };
}

/// Pemutar suara relaksasi + timer tidur otomatis + daftar favorit.
class SoundService extends ChangeNotifier {
  SoundService._();
  static final SoundService instance = SoundService._();

  AudioPlayer? _lazyPlayer;
  AudioPlayer get _player => _lazyPlayer ??= AudioPlayer();
  EarthSound? playing;
  EarthSound selected = EarthSound.rain;
  bool loading = false;
  DateTime? stopAt;
  int? activeTimerMinutes;
  Timer? _timer;
  double volume = 0.7;
  List<String> favorites = ['rain'];

  Future<void> init() async {
    favorites = await Storage.loadFavoriteSounds();
    notifyListeners();
  }

  bool isFavorite(EarthSound s) => favorites.contains(s.name);

  Future<void> toggleFavorite(EarthSound s) async {
    if (favorites.contains(s.name)) {
      favorites.remove(s.name);
    } else {
      favorites.add(s.name);
    }
    await Storage.saveFavoriteSounds(favorites);
    notifyListeners();
  }

  Future<void> toggle(EarthSound s) async {
    selected = s;
    if (playing == s) {
      await stop();
      return;
    }
    loading = true;
    notifyListeners();
    try {
      final path = await _ensureFile(s);
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(volume);
      await _player.play(DeviceFileSource(path));
      playing = s;
    } catch (e) {
      debugPrint('Audio playback error: $e');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> setVolume(double v) async {
    volume = v.clamp(0.0, 1.0);
    await _player.setVolume(volume);
    notifyListeners();
  }

  void setTimer(int? minutes) {
    _timer?.cancel();
    activeTimerMinutes = minutes;
    if (minutes == null) {
      stopAt = null;
    } else {
      stopAt = DateTime.now().add(Duration(minutes: minutes));
      _timer = Timer(Duration(minutes: minutes), _fadeOutAndStop);
    }
    notifyListeners();
  }

  Future<void> _fadeOutAndStop() async {
    // Fade-out lembut selama 3 detik agar tidak mengejutkan pengguna (sesuai PRD 6.5)
    final orig = volume;
    for (var step = 5; step >= 1; step--) {
      if (playing == null) break;
      await _player.setVolume(orig * (step / 6));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    await stop();
    await _player.setVolume(orig);
  }

  Future<void> stop() async {
    _timer?.cancel();
    stopAt = null;
    activeTimerMinutes = null;
    if (_lazyPlayer != null) {
      await _lazyPlayer!.stop();
    }
    playing = null;
    notifyListeners();
  }

  Future<String> _ensureFile(EarthSound s) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ninabumi_${s.name}_v2.wav');
    if (!f.existsSync()) {
      final bytes = await compute(synthesize, s.index);
      await f.writeAsBytes(bytes, flush: true);
    }
    return f.path;
  }
}

const int _rate = 22050;
const int _seconds = 24;

Uint8List synthesize(int soundIndex) {
  final sound = EarthSound.values[soundIndex];
  final n = _rate * _seconds;
  final data = Float64List(n);
  final rnd = math.Random(soundIndex + 11);

  switch (sound) {
    case EarthSound.rain:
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
        final amp = 0.05 + rnd.nextDouble() * 0.11;
        for (var j = 0; j < 1500; j++) {
          data[pos + j] +=
              (rnd.nextDouble() * 2 - 1) * amp * math.exp(-j / 180);
        }
      }
    case EarthSound.ocean:
      double brown = 0;
      for (var i = 0; i < n; i++) {
        brown = (brown + (rnd.nextDouble() * 2 - 1) * 0.02) * 0.998;
        final t = i / _rate;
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
    case EarthSound.delta:
      // Binaural / monaural beat ~2.5 Hz (Delta wave) di atas carrier hangat 174Hz & 216Hz
      for (var i = 0; i < n; i++) {
        final t = i / _rate;
        final swell = 0.75 + 0.25 * math.sin(2 * math.pi * t / 12);
        final c1 = math.sin(2 * math.pi * 144.0 * t);
        final c2 = math.sin(2 * math.pi * 146.5 * t); // 2.5 Hz delta pulse
        final harm = math.sin(2 * math.pi * 216.0 * t) * 0.35;
        data[i] = (c1 * 0.45 + c2 * 0.45 + harm) * swell * 0.5;
      }
    case EarthSound.fireplace:
      // Dengung bara hangat + letupan kayu lembut
      double brown = 0;
      for (var i = 0; i < n; i++) {
        brown = (brown + (rnd.nextDouble() * 2 - 1) * 0.018) * 0.996;
        data[i] = brown * 1.6;
      }
      for (var k = 0; k < _seconds * 14; k++) {
        final pos = rnd.nextInt(n - 900);
        final amp = 0.12 + rnd.nextDouble() * 0.25;
        for (var j = 0; j < 700; j++) {
          data[pos + j] +=
              (rnd.nextDouble() * 2 - 1) * amp * math.exp(-j / 75);
        }
      }
    case EarthSound.lullaby:
      const notes = [
        67, 64, 67, 64, 67, 69, 67, 65, 64, 62, 60, 62,
        64, 62, 60, 62, 64, 67, 64, 62, 60, 60, 60, 60,
      ];
      const beat = 1.0;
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
      for (var i = 0; i < n; i++) {
        final t = i / _rate;
        data[i] += math.sin(2 * math.pi * 130.81 * t) * 0.03 +
            math.sin(2 * math.pi * 196.0 * t) * 0.02;
      }
  }

  var peak = 0.0;
  for (final v in data) {
    peak = math.max(peak, v.abs());
  }
  final gain = peak == 0 ? 1.0 : 0.85 / peak;
  const fade = 2500;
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
