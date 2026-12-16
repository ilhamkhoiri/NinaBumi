import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/smart_alarm_logic.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';

/// Layar mode tidur: jam besar redup, status perekaman, grafik gerak live.
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final c = AppController.instance;
  late Timer _clock;
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  Future<void> _wakeUp() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NbColors.card,
        title: const Text('Sudah bangun?'),
        content: const Text(
            'Perekaman akan dihentikan dan laporan tidurmu akan disiapkan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lanjut tidur')),
          FilledButton(
              key: const Key('btn_confirm_stop'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, bangun')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _stopping = true);
    final s = await c.stopTracking();
    if (!mounted) return;
    if (s != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => SessionDetailScreen(session: s, askJournal: true)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      body: NightSkyBackground(
        showHills: false,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final s = c.active;
              final elapsed =
                  s == null ? Duration.zero : now.difference(s.start);
              final target = c.alarm.enabled ? c.alarmState.nextTarget : null;
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          key: const Key('btn_tracking_back'),
                          icon: const Icon(Icons.keyboard_arrow_down),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const Spacer(),
                        _statusChip(),
                      ],
                    ),
                    const Spacer(),
                    Text(hhmm(now),
                        key: const Key('txt_clock'),
                        style: const TextStyle(
                            fontSize: 84,
                            fontWeight: FontWeight.w200,
                            color: NbColors.text,
                            letterSpacing: 2)),
                    Text(
                      'Tertidur ${elapsed.inHours}j ${elapsed.inMinutes % 60}m ${elapsed.inSeconds % 60}d',
                      key: const Key('txt_elapsed'),
                      style: const TextStyle(color: NbColors.textDim),
                    ),
                    const SizedBox(height: 26),
                    if (target != null) _alarmInfo(target),
                    const Spacer(),
                    _liveChart(),
                    const SizedBox(height: 10),
                    Text(
                      'Gerakan saat ini: ${c.liveActivity.toStringAsFixed(1)}',
                      style: const TextStyle(
                          color: NbColors.textDim, fontSize: 12),
                    ),
                    if ((s?.serviceRestarts ?? 0) > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Service dipulihkan ${s!.serviceRestarts}x oleh sistem',
                          key: const Key('txt_restarts'),
                          style: const TextStyle(
                              color: NbColors.clay, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('btn_stop_sleep'),
                        onPressed: _stopping ? null : _wakeUp,
                        icon: const Icon(Icons.wb_sunny_outlined),
                        label: Text(_stopping ? 'Menyimpan…' : 'Saya sudah bangun'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _statusChip() {
    final on = c.serviceRunning;
    return Container(
      key: const Key('chip_service_status'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (on ? NbColors.forestDeep : NbColors.clay).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(on ? Icons.fiber_manual_record : Icons.error_outline,
              size: 12, color: on ? Colors.greenAccent : NbColors.moon),
          const SizedBox(width: 6),
          Text(on ? 'Merekam di latar' : 'Service berhenti',
              style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _alarmInfo(DateTime target) {
    final win = c.alarmState.isSnooze ? 0 : c.alarm.smartWindowMinutes;
    final ws = SmartAlarmLogic.windowStart(target, win);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: NbColors.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.alarm, color: NbColors.moon, size: 20),
          const SizedBox(width: 10),
          Text(
            win > 0
                ? 'Bangun pintar ${hhmm(ws)} – ${hhmm(target)}'
                : 'Alarm ${hhmm(target)}',
            key: const Key('txt_tracking_alarm'),
          ),
        ],
      ),
    );
  }

  Widget _liveChart() {
    final data = c.liveMinutes;
    return Container(
      height: 80,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: NbColors.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: data.isEmpty
          ? const Center(
              child: Text('Grafik gerakan muncul setiap menit…',
                  style: TextStyle(color: NbColors.textDim, fontSize: 12)))
          : CustomPaint(painter: _BarsPainter(data), size: Size.infinite),
    );
  }
}

class _BarsPainter extends CustomPainter {
  final List<double> data;
  _BarsPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(data.length, 30);
    final w = size.width / n;
    for (var i = 0; i < data.length; i++) {
      final v = (data[i] / 15).clamp(0.03, 1.0);
      final color = data[i] >= 8
          ? NbColors.clay
          : data[i] <= 0.6
              ? const Color(0xFF3E6FB0)
              : NbColors.sky;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * w + w * 0.15, size.height * (1 - v), w * 0.7,
              size.height * v),
          const Radius.circular(2),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => true;
}
