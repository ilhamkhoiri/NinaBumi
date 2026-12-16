import 'dart:math' as math;

import '../models/sleep_models.dart';

/// Generator data tidur sintetis yang realistis (siklus ~90 menit).
/// Berguna untuk demo dan pengujian akurasi laporan tanpa harus tidur
/// semalaman.
class DemoDataGenerator {
  static List<SleepSample> generate({
    required DateTime start,
    required int minutes,
    int latency = 15,
    int seed = 42,
    List<int> wakeUps = const [],
  }) {
    final rnd = math.Random(seed);
    final out = <SleepSample>[];
    for (var i = 0; i < minutes; i++) {
      double act;
      if (i < latency) {
        act = 9 + rnd.nextDouble() * 8; // masih terjaga, gelisah
      } else if (wakeUps.any((w) => i >= w && i < w + 4)) {
        act = 12 + rnd.nextDouble() * 10; // terbangun singkat
      } else if (i >= minutes - 5) {
        act = 10 + rnd.nextDouble() * 10; // bangun pagi
      } else {
        final t = i - latency;
        final cyclePos = (t % 90) / 90.0;
        final cycleIdx = t ~/ 90;
        // Siklus awal lebih banyak nyenyak, siklus akhir lebih banyak REM.
        final deepShare = math.max(0.1, 0.45 - cycleIdx * 0.08);
        if (cyclePos < 0.15) {
          act = 1.5 + rnd.nextDouble() * 3.5; // ringan (transisi)
        } else if (cyclePos < 0.15 + deepShare) {
          act = rnd.nextDouble() * 0.4; // nyenyak
        } else if (cyclePos < 0.8) {
          act = 3.2 + rnd.nextDouble() * 3.5; // ringan
        } else {
          act = 0.8 + rnd.nextDouble() * 1.2; // REM (gerak mikro)
        }
      }
      out.add(SleepSample(start.add(Duration(minutes: i)), act));
    }
    return out;
  }
}
