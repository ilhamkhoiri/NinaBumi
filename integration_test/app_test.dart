import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ninabumi/main.dart' as app;

/// ===========================================================================
/// SUITE UJI 5: END-TO-END DEVICE INTEGRATION TEST (ANDROID EMULATOR / FISIK)
/// Cara menjalankan di perangkat Android yang terhubung via ADB:
///   flutter test integration_test/app_test.dart
/// ===========================================================================
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'E2E-01: Alur Lengkap Pengguna Ninabumi di Perangkat Android (Onboarding -> Beranda -> Demo 7 Malam -> Insights -> Alarm)',
      (tester) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 1. Jika masih di layar Onboarding, masuk dengan Mode Tamu
    final guestBtn = find.byKey(const Key('btn_guest_mode'));
    if (guestBtn.evaluate().isNotEmpty) {
      await tester.ensureVisible(guestBtn);
      await tester.tap(guestBtn);
      await tester.pumpAndSettle();
    }

    // 2. Pastikan Beranda tampil
    expect(find.text('Pintasan Malam'), findsOneWidget);

    // 3. Muat data contoh 7 hari jika belum ada catatan
    final demoBtn = find.byKey(const Key('btn_home_demo'));
    if (demoBtn.evaluate().isNotEmpty) {
      await tester.ensureVisible(demoBtn);
      await tester.tap(demoBtn);
      await tester.pumpAndSettle();
    }

    // 4. Verifikasi kartu Skor Tidur Semalam muncul di Beranda
    expect(find.byKey(const Key('card_last_night')), findsOneWidget);

    // 5. Buka tab Insights & verifikasi grafik Ritme Sirkadian 7 Hari
    await tester.tap(find.byKey(const Key('nav_report')));
    await tester.pumpAndSettle();
    expect(find.text('Ritme Sirkadian 7 Hari'), findsOneWidget);
    expect(find.text('Komposisi Skor Tidur'), findsOneWidget);

    // 6. Kembali ke Beranda & buka Pintasan Pasang Alarm
    await tester.tap(find.byKey(const Key('nav_home')));
    await tester.pumpAndSettle();
    final alarmShortcut = find.byKey(const Key('shortcut_alarm'));
    await tester.ensureVisible(alarmShortcut);
    await tester.tap(alarmShortcut);
    await tester.pumpAndSettle();

    expect(find.text('Alarm Pintar'), findsWidgets);
    expect(find.byKey(const Key('txt_alarm_time')), findsOneWidget);
  });
}
