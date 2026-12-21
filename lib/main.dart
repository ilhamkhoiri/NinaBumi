import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'screens/alarm_ring_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/app_controller.dart';
import 'services/notification_service.dart';
import 'services/sleep_tracking_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  SleepTrackingController.initService();
  await NotificationService.init(onTap: (resp) {
    if (resp.payload == NotificationService.alarmPayload) {
      AppController.instance.checkAlarm();
    }
  });
  await SupabaseService.instance.init();
  await AppController.instance.init();
  runApp(const NinabumiApp());
}

class NinabumiApp extends StatefulWidget {
  const NinabumiApp({super.key});

  @override
  State<NinabumiApp> createState() => _NinabumiAppState();
}

class _NinabumiAppState extends State<NinabumiApp> with WidgetsBindingObserver {
  bool _ringShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppController.instance.onAlarmRinging = _showRing;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.launchedFromAlarm();
      AppController.instance.checkAlarm();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppController.instance
          .refresh()
          .then((_) => AppController.instance.checkAlarm());
    }
  }

  Future<void> _showRing() async {
    if (_ringShowing) return;
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    _ringShowing = true;
    await nav.push(
      MaterialPageRoute(
        builder: (_) => const AlarmRingScreen(),
        fullscreenDialog: true,
      ),
    );
    _ringShowing = false;
  }

  Widget _buildRoot() {
    return ListenableBuilder(
      listenable: AppController.instance,
      builder: (context, _) {
        if (!AppController.instance.canAccessApp) {
          return const AuthScreen();
        }
        return const HomeShell();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ninabumi',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: NbTheme.dark(),
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute(builder: (_) => _buildRoot()),
      ],
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _buildRoot()),
    );
  }
}
