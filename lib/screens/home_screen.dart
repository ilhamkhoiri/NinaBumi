import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../services/notification_service.dart';
import '../services/sleep_tracking_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';
import 'settings_screen.dart';
import 'tracking_screen.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int) onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final c = AppController.instance;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await SleepTrackingController.requestPermissions();
      await NotificationService.requestPermissions();
    });
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 4) return 'Selamat malam';
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _startSleep() async {
    setState(() => _starting = true);
    try {
      if (c.active == null) await c.startTracking();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TrackingScreen()));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal memulai perekaman: $e')));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final last = c.completed.firstOrNull;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_greeting,
                              style: const TextStyle(
                                  color: NbColors.textDim, fontSize: 15)),
                          const SizedBox(height: 2),
                          const Text('Ninabumi',
                              style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  color: NbColors.moon,
                                  letterSpacing: 0.5)),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('btn_settings'),
                      icon: const Icon(Icons.tune),
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const SettingsScreen())),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('Biarkan bumi menyanyikan nina bobo untukmu.',
                    style: TextStyle(color: NbColors.textDim)),
                const SizedBox(height: 90),
                _sleepButton(),
                const SizedBox(height: 28),
                _alarmCard(),
                const SizedBox(height: 14),
                if (last != null) _lastNightCard(last) else _emptyCard(),
                const SizedBox(height: 14),
                _tipCard(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sleepButton() {
    final active = c.active != null;
    return Center(
      child: Column(
        children: [
          GestureDetector(
            key: const Key('btn_start_sleep'),
            onTap: _starting ? null : _startSleep,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  NbColors.moon.withValues(alpha: 0.95),
                  NbColors.moon.withValues(alpha: 0.55),
                ]),
                boxShadow: [
                  BoxShadow(
                      color: NbColors.moon.withValues(alpha: 0.35),
                      blurRadius: 60,
                      spreadRadius: 8),
                ],
              ),
              child: Center(
                child: _starting
                    ? const CircularProgressIndicator(color: NbColors.night)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(active ? Icons.graphic_eq : Icons.bedtime,
                              size: 46, color: NbColors.night),
                          const SizedBox(height: 6),
                          Text(active ? 'Sedang Tidur' : 'Mulai Tidur',
                              style: const TextStyle(
                                  color: NbColors.night,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            active
                ? 'Perekaman berjalan sejak ${hhmm(c.active!.start)} · ketuk untuk membuka'
                : 'Letakkan ponsel di kasur dekat bantal',
            key: const Key('txt_tracking_status'),
            style: const TextStyle(color: NbColors.textDim, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _alarmCard() {
    final a = c.alarm;
    final target = c.alarmState.nextTarget;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => widget.onNavigate(1),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: NbColors.forestDeep,
                    borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.wb_twilight, color: NbColors.moon),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.enabled && target != null
                          ? 'Alarm ${hhmm(target)}'
                          : 'Alarm nonaktif',
                      key: const Key('txt_home_alarm'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.enabled
                          ? (a.smartWindowMinutes > 0
                              ? 'Bangun pintar ${a.smartWindowMinutes} menit sebelumnya'
                              : 'Alarm biasa')
                          : 'Ketuk untuk mengatur alarm pintar',
                      style: const TextStyle(
                          color: NbColors.textDim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (a.enabled && target != null)
                Text(
                  'dalam\n${formatDuration(target.difference(DateTime.now()).inMinutes)}',
                  textAlign: TextAlign.end,
                  style:
                      const TextStyle(color: NbColors.forest, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lastNightCard(SleepSession session) {
    return FutureBuilder<SleepReport>(
      future: c.reportFor(session),
      builder: (context, snap) {
        final r = snap.data;
        return Card(
          child: InkWell(
            key: const Key('card_last_night'),
            borderRadius: BorderRadius.circular(22),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SessionDetailScreen(session: session))),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: r == null
                  ? const SizedBox(
                      height: 90,
                      child: Center(child: CircularProgressIndicator()))
                  : Row(
                      children: [
                        ScoreRing(score: r.score, size: 92),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tidur terakhir · ${formatShortDate(session.start)}',
                                  style: const TextStyle(
                                      color: NbColors.textDim, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(r.scoreLabel,
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: NbColors.score(r.score))),
                              const SizedBox(height: 6),
                              Text(
                                  '${formatDuration(r.totalSleepMinutes)} tidur · efisiensi ${r.efficiency.toStringAsFixed(0)}%',
                                  style: const TextStyle(fontSize: 13)),
                              Text(
                                  'Nyenyak ${formatDuration(r.deepMinutes)} · REM ${formatDuration(r.remMinutes)}',
                                  style: const TextStyle(
                                      fontSize: 13, color: NbColors.textDim)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            color: NbColors.textDim),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _emptyCard() => const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(Icons.spa_outlined, color: NbColors.forest),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                    'Belum ada catatan tidur. Mulai tidur malam ini, atau buat data contoh dari Pengaturan.',
                    style: TextStyle(color: NbColors.textDim)),
              ),
            ],
          ),
        ),
      );

  Widget _tipCard() {
    final a = c.alarm;
    final wake = SmartAlarmLogic.nextAlarmTime(DateTime.now(), a.hour, a.minute);
    final beds = SmartAlarmLogic.suggestedBedtimes(wake);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.eco, color: NbColors.forest, size: 20),
              SizedBox(width: 8),
              Text('Saran waktu tidur',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 8),
            Text(
                'Untuk bangun pukul ${hhmm(wake)} di akhir siklus tidur (±90 menit), cobalah tidur pada:',
                style: const TextStyle(color: NbColors.textDim, fontSize: 13)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < beds.length; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Text(hhmm(beds[i]),
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: NbColors.moon)),
                        Text('${6 - i} siklus',
                            style: const TextStyle(
                                fontSize: 11, color: NbColors.textDim)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
