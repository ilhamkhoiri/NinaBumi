import '../models/sleep_models.dart';

enum AlarmDecision { none, smartWake, hardWake }

/// Logika alarm pintar (murni / tanpa dependensi platform agar mudah diuji).
class SmartAlarmLogic {
  /// Rata-rata aktivitas beberapa menit terakhir >= nilai ini menandakan
  /// tidur ringan / mulai bergerak -> waktu terbaik untuk dibangunkan.
  static const double lightSleepActivity = 1.5;

  /// Gerakan besar dalam satu menit (misal berbalik badan).
  static const double movementSpike = 8.0;

  /// Jumlah menit terakhir yang dievaluasi.
  static const int lookbackMinutes = 3;

  /// Waktu alarm berikutnya dari jam [hour]:[minute] relatif terhadap [now].
  static DateTime nextAlarmTime(DateTime now, int hour, int minute) {
    var t = DateTime(now.year, now.month, now.day, hour, minute);
    if (!t.isAfter(now)) {
      t = DateTime(now.year, now.month, now.day + 1, hour, minute);
    }
    return t;
  }

  static DateTime windowStart(DateTime target, int windowMinutes) =>
      target.subtract(Duration(minutes: windowMinutes));

  /// Menentukan apakah alarm harus berbunyi sekarang.
  ///
  /// * [hardWake] bila [now] >= [target] (alarm tidak pernah terlewat).
  /// * [smartWake] bila berada dalam jendela pintar dan aktivitas terbaru
  ///   menunjukkan fase tidur ringan.
  static AlarmDecision decide({
    required DateTime now,
    required DateTime target,
    required int windowMinutes,
    required List<double> recentActivity,
  }) {
    if (!now.isBefore(target)) return AlarmDecision.hardWake;
    if (windowMinutes <= 0) return AlarmDecision.none;
    if (now.isBefore(windowStart(target, windowMinutes))) {
      return AlarmDecision.none;
    }
    if (recentActivity.length < 2) return AlarmDecision.none;
    final last = recentActivity.length > lookbackMinutes
        ? recentActivity.sublist(recentActivity.length - lookbackMinutes)
        : recentActivity;
    final mean = last.reduce((a, b) => a + b) / last.length;
    final spike = last.any((v) => v >= movementSpike);
    if (mean >= lightSleepActivity || spike) return AlarmDecision.smartWake;
    return AlarmDecision.none;
  }

  /// Durasi tidur jika tidur sekarang hingga alarm berikutnya.
  static Duration sleepOpportunity(DateTime now, AlarmSettings s) =>
      nextAlarmTime(now, s.hour, s.minute).difference(now);

  /// Rekomendasi jam tidur berdasarkan siklus 90 menit + 15 menit tertidur.
  static List<DateTime> suggestedBedtimes(DateTime wake) => [6, 5, 4]
      .map((c) => wake.subtract(Duration(minutes: c * 90 + 15)))
      .toList();
}
