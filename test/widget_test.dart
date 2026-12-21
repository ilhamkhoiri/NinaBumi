import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ninabumi/models/sleep_models.dart';
import 'package:ninabumi/screens/alarm_ring_screen.dart';
import 'package:ninabumi/screens/alarm_screen.dart';
import 'package:ninabumi/screens/auth_screen.dart';
import 'package:ninabumi/screens/home_shell.dart';
import 'package:ninabumi/screens/onboarding_screen.dart';
import 'package:ninabumi/services/app_controller.dart';
import 'package:ninabumi/services/storage.dart';
import 'package:ninabumi/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ===========================================================================
/// SUITE UJI 4: MOBILE UI, WIDGET & USER FLOW TESTING (NINABUMI)
/// Menguji interaksi pengguna nyata di layar ponsel: Onboarding, Navigasi 5 Tab,
/// Catat Jurnal Tidur, Konfigurasi Alarm Pintar, Misi Bangun 20 Langkah, dan
/// Laporan Analisis 7 Hari.
/// ===========================================================================
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  NbTheme.useSystemFontsForTesting = true;

  late Directory tempDir;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    // Mock MethodChannels untuk plugin native Android & Audioplayers agar non-blocking di VM test
    for (final chName in const [
      'flutter_foreground_task/methods',
      'dexterous.com/flutter/local_notifications',
      'flutter_ringtone_player',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
      'dev.fluttercommunity.plus/sensors/method',
      'dev.fluttercommunity.plus/sensors/accelerometer',
    ]) {
      final ch = MethodChannel(chName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ch, (call) async {
        switch (call.method) {
          case 'isRunningService':
            return false;
          case 'isIgnoringBatteryOptimizations':
          case 'canScheduleExactAlarms':
          case 'canScheduleExactNotifications':
            return true;
          case 'checkNotificationPermission':
            return 0;
          case 'getNotificationAppLaunchDetails':
            return {'notificationLaunchedApp': false};
          default:
            return null;
        }
      });
    }
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: NbTheme.dark(),
      home: child,
    );
  }

  Future<void> initIsolatedStorage(WidgetTester tester) async {
    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('ninabumi_ui_test_');
      Storage.overrideRootForTesting(tempDir);
      await AppController.instance.refresh();
    });
  }

  Future<void> cleanIsolatedStorage(WidgetTester tester) async {
    await tester.runAsync(() async {
      Storage.overrideRootForTesting(null);
      try {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    });
  }

  testWidgets(
      'TC-UI-01: Layar Onboarding menampilkan branding Ninabumi, disclaimer wellness & Mode Tamu berfungsi',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var finished = false;
    await tester.pumpWidget(
      wrap(OnboardingScreen(onFinished: () => finished = true)),
    );
    await tester.pump();

    expect(find.text('Ninabumi'), findsOneWidget);
    expect(find.textContaining('Tidur Lebih Nyenyak'), findsOneWidget);

    // Scroll ke bawah untuk menemukan tombol mulai & Mode Tamu
    final startBtn = find.byKey(const Key('btn_onboarding_start'));
    await tester.scrollUntilVisible(startBtn, 200);
    expect(startBtn, findsOneWidget);

    final guestBtn = find.byKey(const Key('btn_guest_mode'));
    await tester.scrollUntilVisible(guestBtn, 150);
    await tester.tap(guestBtn);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(finished, isTrue);
    expect(AppController.instance.profile.onboardingCompleted, isTrue);
    expect(AppController.instance.profile.isGuest, isTrue);
  });

  testWidgets(
      'TC-UI-02: Navigasi 5 Tab Utama (Beranda, Diary, Sounds, Insights, Profil) berjalan lancar',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await AppController.instance.updateProfile(
        const UserProfile(name: 'Amanda Clarissa', onboardingCompleted: true),
      );
    });

    await tester.pumpWidget(wrap(const HomeShell()));
    await tester.pump();

    // 1. Tab Beranda
    expect(find.textContaining('Amanda'), findsOneWidget);
    expect(find.text('Pintasan Malam'), findsOneWidget);

    // 2. Tab Diary
    await tester.tap(find.byKey(const Key('nav_diary')));
    await tester.pump();
    expect(find.text('Jurnal Tidur Harian'), findsOneWidget);
    expect(find.byKey(const Key('txt_diary_duration')), findsOneWidget);

    // 3. Tab Sounds
    await tester.tap(find.byKey(const Key('nav_sound')));
    await tester.pump();
    expect(find.text('Katalog Suara Lelap'), findsOneWidget);
    expect(find.text('Hujan Malam di Hutan Pinus'), findsWidgets);

    // 4. Tab Insights (state data belum cukup < 3 hari)
    await tester.tap(find.byKey(const Key('nav_report')));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    expect(find.text('Analisis & Tren Tidur'), findsOneWidget);
    expect(find.byKey(const Key('txt_report_empty')), findsOneWidget);

    // 5. Tab Profil
    await tester.tap(find.byKey(const Key('nav_profile')));
    await tester.pump();
    expect(find.text('Target Rutinitas Tidur'), findsOneWidget);
  });

  testWidgets(
      'TC-UI-03: Menyimpan Jurnal Tidur Harian menambah XP, menampilkan Skor Pemulihan & memperbarui Riwayat',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await AppController.instance.updateProfile(
        const UserProfile(onboardingCompleted: true, totalXp: 100),
      );
    });

    await tester.pumpWidget(wrap(const HomeShell()));
    await tester.pump();

    // Buka tab Diary
    await tester.tap(find.byKey(const Key('nav_diary')));
    await tester.pump();

    // Scroll ke catatan malam & tombol simpan di dalam ListView aktif
    final diaryScrollable = find
        .descendant(
          of: find.byKey(const Key('list_diary_form')),
          matching: find.byType(Scrollable),
        )
        .first;
    final noteInput = find.byKey(const Key('input_diary_note'));
    await tester.scrollUntilVisible(noteInput, 220, scrollable: diaryScrollable);
    await tester.enterText(
        noteInput, 'Tidur sangat tenang mendengarkan suara hujan');
    await tester.pump();

    final saveBtn = find.byKey(const Key('btn_save_diary'));
    await tester.scrollUntilVisible(saveBtn, 150, scrollable: diaryScrollable);
    await tester.tap(saveBtn);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(AppController.instance.completed.length, 1);
    expect(AppController.instance.profile.totalXp, greaterThan(100));
    expect(find.text('Jurnal Tidur Tersimpan!'), findsOneWidget);
  });

  testWidgets(
      'TC-UI-04: Konfigurasi Alarm Pintar (ubah Jendela Pintar & pilih Misi Bangun)',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(wrap(const AlarmScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    expect(find.text('Alarm Pintar'), findsWidgets);

    // Ubah jendela bangun pintar ke 30 menit
    final chip30 = find.byKey(const Key('chip_window_30'));
    await tester.scrollUntilVisible(chip30, 180);
    await tester.tap(chip30);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(AppController.instance.alarm.smartWindowMinutes, 30);

    // Pilih misi Pola Memori
    final memCard = find.byKey(const Key('mission_card_memory'));
    await tester.scrollUntilVisible(memCard, 220);
    await tester.tap(memCard);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(AppController.instance.alarm.missionType, WakeMissionType.memory);
  });

  testWidgets(
      'TC-UI-05: Misi Bangun Pagi 20 Langkah menghitung langkah hingga alarm berhasil dimatikan & memberi +25 XP',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late int xpBefore;
    await tester.runAsync(() async {
      xpBefore = AppController.instance.profile.totalXp;
      await Storage.saveAlarm(
        const AlarmSettings(
          enabled: true,
          hour: 7,
          minute: 0,
          missionType: WakeMissionType.steps,
        ),
      );
      await Storage.saveAlarmState(
        AlarmState(
          nextTarget: DateTime.now(),
          ringing: true,
          smart: true,
          firedAt: DateTime.now(),
        ),
      );
      await AppController.instance.refresh();
    });

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(builder: (_) => const AlarmRingScreen()),
                ),
                child: const Text('Buka Alarm'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka Alarm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Misi 20 Langkah'), findsOneWidget);

    final stepBtn = find.byKey(const Key('btn_simulate_step'));
    await tester.scrollUntilVisible(stepBtn, 120);
    for (var i = 0; i < 20; i++) {
      await tester.tap(stepBtn);
      await tester.pump();
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(AppController.instance.alarmState.ringing, isFalse);
    expect(AppController.instance.profile.totalXp, xpBefore + 25);
    expect(find.text('Misi 20 Langkah'), findsNothing);
  });

  testWidgets(
      'TC-UI-06: Generator 7 Malam Contoh membuka Analisis Tren Sirkadian penuh & Komposisi 4 Pilar di Insights',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await AppController.instance.updateProfile(
        const UserProfile(onboardingCompleted: true),
      );
      await AppController.instance.generateDemo();
    });

    await tester.pumpWidget(wrap(const HomeShell()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();

    // Buka tab Insights
    await tester.tap(find.byKey(const Key('nav_report')));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(find.text('Ritme Sirkadian 7 Hari'), findsOneWidget);
    expect(find.text('Komposisi Skor Tidur'), findsOneWidget);
    expect(find.byKey(const Key('avg_score')), findsOneWidget);
    expect(find.byKey(const Key('avg_tst')), findsOneWidget);
  });

  testWidgets(
      'TC-UI-07: Layar AuthScreen (Daftar/Masuk/Mode Tamu) & pembatasan fitur Smartwatch di Mode Tamu',
      (tester) async {
    await initIsolatedStorage(tester);
    addTearDown(() => cleanIsolatedStorage(tester));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var entered = false;
    await tester.pumpWidget(
      wrap(AuthScreen(onAuthenticated: () => entered = true)),
    );
    await tester.pump();

    expect(find.text('Buat Akun Ninabumi'), findsOneWidget);

    // Pindah ke tab Masuk
    await tester.tap(find.byKey(const Key('tab_auth_login')));
    await tester.pump();
    expect(find.text('Selamat Datang Kembali'), findsOneWidget);

    // Masuk lewat Mode Tamu
    final guestBtn = find.byKey(const Key('btn_guest_mode'));
    await tester.scrollUntilVisible(
      guestBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(guestBtn);
    await tester.pump();
    await tester.tap(guestBtn);
    await tester.pump();
    for (var i = 0; i < 20 && !entered; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(entered, isTrue);
    expect(AppController.instance.isGuest, isTrue);
    expect(AppController.instance.completed.length, greaterThanOrEqualTo(7));

    // Render HomeShell pada Mode Tamu & pastikan banner Mode Tamu muncul
    await tester.pumpWidget(wrap(const HomeShell()));
    await tester.pump();
    expect(find.byKey(const Key('banner_guest_mode')), findsOneWidget);

    // Tap tombol Sinkronisasi Smartwatch -> harus memunculkan dialog upgrade akun
    final syncBtn = find.byKey(const Key('btn_sync_smartwatch'));
    await tester.scrollUntilVisible(
      syncBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(syncBtn);
    await tester.pump();
    await tester.tap(syncBtn);
    await tester.pump();
    expect(find.text('Daftar / Masuk'), findsOneWidget);
  });
}
